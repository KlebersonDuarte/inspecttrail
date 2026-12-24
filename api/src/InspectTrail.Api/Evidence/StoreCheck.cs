using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Evidence;

public sealed record StoreProblem(string Code, Guid InspectionId, long? Receipt);
public sealed record StoreReport(int Inspections, int Files, int Deleted, List<StoreProblem> Problems);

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
            $"{report.Inspections} inspections and {report.Files} files checked, {report.Deleted} deleted by the retention period, " +
            $"{report.Problems.Count} problems.");
        return report.Problems.Count == 0 ? 0 : 1;
    }

    public static async Task<StoreReport> ExamineAsync(IServiceProvider services, CancellationToken cancellation)
    {
        await using var scope = services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<InspectTrailDb>();
        var storage = scope.ServiceProvider.GetRequiredService<EvidenceStorage>();
        var seals = scope.ServiceProvider.GetRequiredService<SealCheck>();
        var key = scope.ServiceProvider.GetRequiredService<ServerKey>();
        var report = new StoreReport(0, 0, 0, []);

        // The chain starts at 1, so these would never be reached by following it.
        var outside = await db.Receipts.AsNoTracking().Where(r => r.Sequence < 1).ToListAsync(cancellation);
        foreach (var receipt in outside) await ExamineAsync(receipt, isLinked: false);

        var expectedSequence = 1L;
        var previous = ReceiptChain.Start;
        while (true)
        {
            var page = await db.Receipts.AsNoTracking().Where(r => r.Sequence >= expectedSequence)
                .OrderBy(r => r.Sequence).Take(PageSize).ToListAsync(cancellation);
            if (page.Count == 0) break;
            foreach (var receipt in page)
            {
                await ExamineAsync(receipt, Continues(receipt, expectedSequence, previous));
                expectedSequence = receipt.Sequence + 1;
                previous = receipt.Sha256;
            }
        }

        var withoutReceipt = await db.Inspections
            .Where(i => i.Status == InspectionStatus.Submitted && !db.Receipts.Any(r => r.InspectionId == i.Id))
            .Select(i => i.Id).ToListAsync(cancellation);
        report.Problems.AddRange(withoutReceipt.Select(id => new StoreProblem("receipt_missing", id, null)));
        return report;

        async Task ExamineAsync(Receipt receipt, bool isLinked)
        {
            var found = new List<string>();
            if (!isLinked) found.Add("chain_broken");
            var inspection = await db.Inspections.AsNoTracking().AsSplitQuery()
                .Include(i => i.Answers).Include(i => i.Flags).Include(i => i.Files)
                .SingleOrDefaultAsync(i => i.Id == receipt.InspectionId, cancellation);
            if (inspection is null)
            {
                if (receipt.FindProblem(key, receipt.InspectionId, out _) is { } forged) found.Add(forged);
                if (await db.Deletions.AnyAsync(d => d.InspectionId == receipt.InspectionId, cancellation))
                    report = report with { Deleted = report.Deleted + 1 };
                else
                    found.Add("inspection_missing");
                Report();
                return;
            }

            if ((await seals.ReadAsync(receipt.InspectionId, cancellation)).FindProblem() is { } broken)
                found.Add(broken);
            if (CopyCheck.FindProblem(inspection, receipt) is { } changed) found.Add(changed);
            foreach (var file in inspection.Files)
            {
                var content = await storage.ReadAsync(inspection.Id, file.Id, cancellation);
                if (content is null || !EvidenceEndpoints.Matches(file, content)) found.Add("file_changed");
            }

            Report();
            report = report with
            {
                Inspections = report.Inspections + 1,
                Files = report.Files + inspection.Files.Count
            };

            void Report() => report.Problems.AddRange(found.Distinct()
                .Select(code => new StoreProblem(code, receipt.InspectionId, receipt.Sequence)));
        }
    }

    private static bool Continues(Receipt receipt, long expectedSequence, byte[] previous) =>
        receipt.Sequence == expectedSequence &&
        Convert.ToHexStringLower(receipt.Sha256) == P256.Fingerprint(receipt.Content) &&
        receipt.PreviousSha256.AsSpan().SequenceEqual(previous) &&
        ReceiptContent.Read(receipt.Content)?.PreviousSha256 == Convert.ToHexStringLower(previous);
}
