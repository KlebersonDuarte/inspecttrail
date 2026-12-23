using System.IO.Compression;
using System.Security.Cryptography;
using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Evidence;

public static class EvidenceEndpoints
{
    public static void AddEvidence(this IServiceCollection services)
    {
        services.AddSingleton(provider =>
            ServerKey.Load(provider.GetRequiredService<IConfiguration>()["Evidence:KeyFile"]));
        services.AddSingleton(provider =>
            EvidenceStorage.Connect(provider.GetRequiredService<IConfiguration>().GetConnectionString("Storage")));
        services.AddScoped<ReceiptChain>();
        services.AddScoped<SealCheck>();
    }

    public static void MapServerKey(this IEndpointRouteBuilder app) =>
        app.MapGet("/.well-known/inspecttrail-key.pem", (ServerKey key) =>
            Results.Text(key.PublicPem, "application/x-pem-file")).AllowAnonymous();

    public static void MapEvidence(this IEndpointRouteBuilder api)
    {
        var inspection = api.MapGroup("/inspections/{id:guid}");
        inspection.MapPut("/files/{fileId:guid}", StoreFileAsync).RequireAuthorization(AccessSetup.Technician);
        inspection.MapGet("/files/{fileId:guid}", ReadFileAsync).RequireAuthorization(AccessSetup.Supervisor);
        inspection.MapGet("/package", PackAsync).RequireAuthorization(AccessSetup.Supervisor);
    }

    private static async Task<IResult> StoreFileAsync(
        Guid id, Guid fileId, HttpRequest request, CurrentUser current, InspectTrailDb db, EvidenceStorage storage,
        TimeProvider time, CancellationToken cancellation)
    {
        var expected = await (
            from inspection in db.Inspections.AsNoTracking()
            join device in db.Devices on inspection.DeviceId equals device.Id
            from file in inspection.Files
            where inspection.Id == id && inspection.TechnicianId == current.User.Id && file.Id == fileId
            select new { File = file, inspection.Status, device.RevokedAt }).SingleOrDefaultAsync(cancellation);
        if (expected is null) return Problems.NotFound();

        var isStored = expected.File.StoredAt is not null &&
                       (expected.Status == InspectionStatus.Submitted ||
                        await storage.HasAsync(expected.File, cancellation));
        if (!isStored)
        {
            if (expected.RevokedAt is not null) return InspectionEndpoints.Revoked();
            if (await request.ReadLimitedAsync(DocumentCheck.MaximumFileBytes, cancellation) is not { } content)
                return Problems.Create(StatusCodes.Status413PayloadTooLarge, "file_too_large",
                    "This photo is larger than the server accepts.");
            if (!Matches(expected.File, content))
                return InspectionEndpoints.Refuse(new("hash_mismatch", "A photo arrived different from the sealed one."));
            if (ImageCheck.Find(content, expected.File.Type) is { } problem)
                return InspectionEndpoints.Refuse(problem == ImageProblem.HasMetadata
                    ? new("metadata_present", "A photo still has hidden data, such as the location.")
                    : new("unsupported_file", "A photo is not a valid image."));

            await storage.SaveAsync(id, fileId, content, cancellation);
            await db.Set<EvidenceFile>().Where(f => f.InspectionId == id && f.Id == fileId && f.StoredAt == null)
                .ExecuteUpdateAsync(set => set.SetProperty(f => f.StoredAt, time.GetUtcNow()), cancellation);
            await db.Inspections
                .Where(i => i.Id == id && i.Status == InspectionStatus.Receiving && i.AbandonedAt != null)
                .ExecuteUpdateAsync(set => set.SetProperty(i => i.AbandonedAt, (DateTimeOffset?)null), cancellation);
        }

        return Results.Ok(await InspectionEndpoints.ReadStateAsync(id, db, cancellation));
    }

    private static async Task<IResult> ReadFileAsync(
        Guid id, Guid fileId, HttpContext context, InspectTrailDb db, EvidenceStorage storage,
        CancellationToken cancellation)
    {
        var inspection = await db.Inspections.AsNoTracking().Include(i => i.Files)
            .SingleOrDefaultAsync(i => i.Id == id, cancellation);
        if (inspection?.Files.Find(f => f.Id == fileId && f.StoredAt is not null) is not { } file)
            return Problems.NotFound();
        if (SealedDocument.Read(inspection.Document) is not { } document ||
            !CopyCheck.FilesMatch(inspection, document) ||
            await storage.ReadAsync(id, fileId, cancellation) is not { } content || !Matches(file, content))
            return Changed();
        context.Response.Headers.CacheControl = "private, no-store";
        return Results.Bytes(content, file.Type);
    }

    /// <summary>A package that would not pass the verifier is not delivered.</summary>
    private static async Task<IResult> PackAsync(
        Guid id, HttpContext context, InspectTrailDb db, SealCheck seals, EvidenceStorage storage,
        CancellationToken cancellation)
    {
        var inspection = await db.Inspections.AsNoTracking().Include(i => i.Files)
            .SingleOrDefaultAsync(i => i.Id == id && i.Status == InspectionStatus.Submitted, cancellation);
        if (inspection is null) return Problems.NotFound();
        var seal = await seals.ReadAsync(id, cancellation);
        if (seal.FindProblem() is not null || SealedDocument.Read(seal.Document) is not { } document ||
            !CopyCheck.FilesMatch(inspection, document))
            return Changed();

        var code = await db.Equipment.Where(e => e.Id == inspection.EquipmentId).Select(e => e.Code)
            .SingleAsync(cancellation);
        using var package = new MemoryStream();
        using (var archive = new ZipArchive(package, ZipArchiveMode.Create, leaveOpen: true))
        {
            void Add(string name, byte[] content)
            {
                var entry = archive.CreateEntry(name, CompressionLevel.NoCompression);
                entry.LastWriteTime = inspection.SubmittedAt!.Value;
                using var target = entry.Open();
                target.Write(content);
            }

            Add("inspection.json", seal.Document);
            Add("inspection.sig", seal.Signature);
            Add("device-key.pem", System.Text.Encoding.ASCII.GetBytes(
                PemEncoding.WriteString("PUBLIC KEY", seal.PublicKey) + "\n"));
            Add("receipt.json", seal.Receipt!.Content);
            Add("receipt.sig", seal.Receipt.Signature);
            foreach (var file in inspection.Files.OrderBy(f => f.Id))
            {
                if (await storage.ReadAsync(id, file.Id, cancellation) is not { } content || !Matches(file, content))
                    return Changed();
                Add($"files/{file.Id}", content);
            }
        }

        context.Response.Headers.CacheControl = "private, no-store";
        return Results.File(package.ToArray(), "application/zip", $"evidence-{code}-{id.ToString()[..8]}.zip");
    }

    public static bool Matches(EvidenceFile file, byte[] content) =>
        content.Length == file.Size && SHA256.HashData(content).AsSpan().SequenceEqual(file.Sha256);

    public static IResult Changed() => Problems.Create(StatusCodes.Status409Conflict, "evidence_changed",
        "This evidence is missing or was changed after it was received.");
}
