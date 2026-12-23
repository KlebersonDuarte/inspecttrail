using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Evidence;

public sealed record StoreProblem(string Code, Guid InspectionId, long? Receipt);
public sealed record StoreReport(int Inspections, int Files, List<StoreProblem> Problems);

/// <summary>Goes through the whole chain of receipts and everything that they prove.</summary>
public static class StoreCheck
{
    private const int PageSize = 100;

    public static async Task<int> RunAsync(IServiceProvider services, TextWriter output)
    {
        var report = await ExamineAsync(services, CancellationToken.None);
        foreach (var problem in report.Problems)
            await output.WriteLineAsync($"{problem.Code}: inspection {problem.InspectionId}, receipt {problem.Receipt}");
        await output.WriteLineAsync(
            $"{report.Inspections} inspections and {report.Files} files checked, {report.Problems.Count} problems.");
        return report.Problems.Count == 0 ? 0 : 1;
    }

    public static async Task<StoreReport> ExamineAsync(IServiceProvider services, CancellationToken cancellation)
    {
        await using var scope = services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<InspectTrailDb>();
        var storage = scope.ServiceProvider.GetRequiredService<EvidenceStorage>();
        var seals = scope.ServiceProvider.GetRequiredService<SealCheck>();
        var report = new StoreReport(0, 0, []);
        var expectedSequence = 1L;
        var previous = ReceiptChain.Start;

        while (true)
        {
            var page = await db.Receipts.AsNoTracking().Where(r => r.Sequence >= expectedSequence)
                .OrderBy(r => r.Sequence).Take(PageSize).ToListAsync(cancellation);
            if (page.Count == 0) break;
            foreach (var receipt in page)
            {
                var found = new List<string>();
                if (!Continues(receipt, expectedSequence, previous)) found.Add("chain_broken");
                expectedSequence = receipt.Sequence + 1;
                previous = receipt.Sha256;

                if ((await seals.ReadAsync(receipt.InspectionId, cancellation)).FindProblem() is { } broken)
                    found.Add(broken);
                var inspection = await db.Inspections.AsNoTracking().AsSplitQuery()
                    .Include(i => i.Answers).Include(i => i.Flags).Include(i => i.Files)
                    .SingleAsync(i => i.Id == receipt.InspectionId, cancellation);
                if (!CopiesMatch(inspection, receipt)) found.Add("copy_changed");
                foreach (var file in inspection.Files)
                {
                    var content = await storage.ReadAsync(inspection.Id, file.Id, cancellation);
                    if (content is null || !EvidenceEndpoints.Matches(file, content)) found.Add("file_changed");
                }

                report.Problems.AddRange(found.Distinct()
                    .Select(code => new StoreProblem(code, inspection.Id, receipt.Sequence)));
                report = report with
                {
                    Inspections = report.Inspections + 1,
                    Files = report.Files + inspection.Files.Count
                };
            }
        }

        var withoutReceipt = await db.Inspections
            .Where(i => i.Status == InspectionStatus.Submitted && !db.Receipts.Any(r => r.InspectionId == i.Id))
            .Select(i => i.Id).ToListAsync(cancellation);
        report.Problems.AddRange(withoutReceipt.Select(id => new StoreProblem("receipt_missing", id, null)));
        return report;
    }

    private static bool Continues(Receipt receipt, long expectedSequence, byte[] previous) =>
        receipt.Sequence == expectedSequence &&
        Convert.ToHexStringLower(receipt.Sha256) == P256.Fingerprint(receipt.Content) &&
        receipt.PreviousSha256.AsSpan().SequenceEqual(previous) &&
        ReceiptContent.Read(receipt.Content)?.PreviousSha256 == Convert.ToHexStringLower(previous);

    /// <summary>The panel and the tickets read the tables, not the document.</summary>
    private static bool CopiesMatch(Inspection inspection, Receipt receipt)
    {
        if (SealedDocument.Read(inspection.Document) is not { } document) return false;
        var answers = document.Answers.Select(a => (a!.ItemId, a.Value, a.NotApplicable, a.Note, a.Failed));
        var files = document.Files.Select(f => (f!.Id, f.ItemId, f.Kind, f.Type, f.Size, f.Sha256));
        return inspection.Status == InspectionStatus.Submitted &&
               inspection.Result == document.Result &&
               inspection.TechnicianId == document.TechnicianId &&
               inspection.EquipmentId == document.Equipment.Id &&
               inspection.AssignmentId == document.AssignmentId &&
               inspection.ChecklistVersionId == document.Checklist.VersionId &&
               IsSame(inspection.StartedAt, document.StartedAt) &&
               IsSame(inspection.FinishedAt, document.FinishedAt) &&
               answers.ToHashSet().SetEquals(
                   inspection.Answers.Select(a => (a.ItemId, a.Value, a.NotApplicable, a.Note, a.Failed))) &&
               files.ToHashSet().SetEquals(inspection.Files.Select(f =>
                   (f.Id, f.ItemId, f.Kind, f.Type, f.Size, Convert.ToHexStringLower(f.Sha256)))) &&
               inspection.Flags.Select(f => f.Reason).Order().SequenceEqual(
                   ReceiptContent.Read(receipt.Content)?.Flags.Order() ?? Enumerable.Empty<FlagReason>());
    }

    /// <summary>PostgreSQL keeps microseconds.</summary>
    private static bool IsSame(DateTimeOffset stored, DateTimeOffset sealedAt) =>
        (stored - sealedAt).Duration() < TimeSpan.FromMilliseconds(1);
}
