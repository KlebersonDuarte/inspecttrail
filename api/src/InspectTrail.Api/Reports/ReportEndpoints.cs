using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;
using QuestPDF.Fluent;
using QuestPDF.Infrastructure;

namespace InspectTrail.Api.Reports;

public static class ReportEndpoints
{
    public static void AddReports(this IServiceCollection services)
    {
        QuestPDF.Settings.License = LicenseType.Community;
        QuestPDF.Settings.UseSystemFonts = false;
        QuestPDF.Settings.ThrowOnMissingTextGlyphs = false;
        QuestPDF.Settings.FontDiscoveryPath = Path.Combine(AppContext.BaseDirectory, "Reports", "Fonts");
    }

    public static void MapReports(this IEndpointRouteBuilder api) =>
        api.MapGet("/inspections/{id:guid}/report", PrintAsync).RequireAuthorization(AccessSetup.Supervisor);

    private static async Task<IResult> PrintAsync(
        Guid id, string? timeZone, HttpContext context, InspectTrailDb db, SealCheck seals, EvidenceStorage storage,
        TimeProvider time, CancellationToken cancellation)
    {
        var inspection = await db.Inspections.AsNoTracking().AsSplitQuery()
            .Include(i => i.Answers).Include(i => i.Flags).Include(i => i.Files)
            .SingleOrDefaultAsync(i => i.Id == id && i.Status == InspectionStatus.Submitted, cancellation);
        if (inspection is null) return Problems.NotFound();
        var seal = await seals.ReadAsync(id, cancellation);
        if ((seal.FindProblem() ?? CopyCheck.FindProblem(inspection, seal.Receipt)) is not null ||
            SealedDocument.Read(seal.Document) is not { } document)
            return EvidenceEndpoints.Changed();

        var files = new Dictionary<Guid, byte[]>();
        foreach (var file in inspection.Files)
        {
            if (await storage.ReadAsync(id, file.Id, cancellation) is not { } content ||
                !EvidenceEndpoints.Matches(file, content))
                return EvidenceEndpoints.Changed();
            files[file.Id] = content;
        }

        var summary = (await InspectionEndpoints.Describe(db, db.Inspections.Where(i => i.Id == id))
            .SingleAsync(cancellation)) with
        { EquipmentCode = document.Equipment.Code };
        var report = new InspectionReport(
            summary, document, await InspectionEndpoints.ReadItemsAsync(inspection.ChecklistVersionId, document, db, cancellation),
            await InspectionEndpoints.FindCorrectionAsync(id, db, cancellation), files, seal.Receipt!.Sequence,
            P256.Fingerprint(seal.Document), FindZone(timeZone), inspection.ReceivedAt, time.GetUtcNow());

        context.Response.Headers.CacheControl = "private, no-store";
        return Results.File(
            report.GeneratePdf(), "application/pdf", $"report-{summary.EquipmentCode}-{id.ToString()[..8]}.pdf");
    }

    /// <summary>The name reaches the file system on Linux, so only the shape of a real name passes.</summary>
    private static TimeZoneInfo FindZone(string? name) =>
        name is { Length: <= 64 } && name.All(c => char.IsAsciiLetterOrDigit(c) || c is '/' or '_' or '-' or '+') &&
        TimeZoneInfo.TryFindSystemTimeZoneById(name, out var zone)
            ? zone
            : TimeZoneInfo.Utc;
}
