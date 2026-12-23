using InspectTrail.Api.Inspections;

namespace InspectTrail.Api.Evidence;

/// <summary>The panel and the tickets read the tables, so they must still say what was sealed.</summary>
public static class CopyCheck
{
    public static string? FindProblem(Inspection inspection, Receipt? receipt)
    {
        if (SealedDocument.Read(inspection.Document) is not { } document ||
            receipt is null || ReceiptContent.Read(receipt.Content) is not { } content)
            return "copy_changed";
        if (!FilesMatch(inspection, document)) return "file_changed";
        return AnswersMatch(inspection, document) && ArrivalMatches(inspection, content) ? null : "copy_changed";
    }

    public static bool FilesMatch(Inspection inspection, SealedDocument document) =>
        document.Files.Select(f => (f!.Id, f.ItemId, f.Kind, f.Type, f.Size, f.Sha256)).ToHashSet().SetEquals(
            inspection.Files.Select(f => (f.Id, f.ItemId, f.Kind, f.Type, f.Size, Convert.ToHexStringLower(f.Sha256))));

    private static bool AnswersMatch(Inspection inspection, SealedDocument document) =>
        inspection.Result == document.Result &&
        inspection.TechnicianId == document.TechnicianId &&
        inspection.EquipmentId == document.Equipment.Id &&
        inspection.EquipmentName == document.Equipment.Name &&
        inspection.SiteName == (document.Equipment.Site?.Name ?? inspection.SiteName) &&
        inspection.AssignmentId == document.AssignmentId &&
        inspection.CorrectionOf == document.CorrectionOf &&
        inspection.ChecklistVersionId == document.Checklist.VersionId &&
        IsSame(inspection.StartedAt, document.StartedAt) &&
        IsSame(inspection.FinishedAt, document.FinishedAt) &&
        document.Answers.Select(a => (a!.ItemId, a.Value, a.NotApplicable, a.Note, a.Failed)).ToHashSet().SetEquals(
            inspection.Answers.Select(a => (a.ItemId, a.Value, a.NotApplicable, a.Note, a.Failed)));

    private static bool ArrivalMatches(Inspection inspection, ReceiptContent content) =>
        inspection.Status == InspectionStatus.Submitted &&
        IsSame(inspection.ReceivedAt, content.ReceivedAt) &&
        inspection.SubmittedAt is { } submittedAt && IsSame(submittedAt, content.SubmittedAt) &&
        inspection.Flags.Select(f => f.Reason).Order().SequenceEqual(content.Flags.Order());

    /// <summary>PostgreSQL keeps microseconds.</summary>
    private static bool IsSame(DateTimeOffset stored, DateTimeOffset sealedAt) =>
        (stored - sealedAt).Duration() < TimeSpan.FromMilliseconds(1);
}
