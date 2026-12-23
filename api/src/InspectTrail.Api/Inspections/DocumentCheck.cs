using System.Globalization;
using System.Text.RegularExpressions;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Evidence;

namespace InspectTrail.Api.Inspections;

public sealed record Refusal(string Code, string Detail);

public static partial class DocumentCheck
{
    public const int MaximumFileBytes = 5 * 1024 * 1024;
    private const int MaximumText = 500;
    private const int MaximumName = 100;
    public const int MaximumPhotos = 40;
    private const int MaximumFiles = MaximumPhotos + 1;
    private const int MaximumPhotosOfItem = 5;
    private const int MaximumTotalBytes = 40 * 1024 * 1024;

    public static Refusal? Find(
        SealedDocument document, Equipment? equipment, ChecklistVersion? version, Assignment? assignment)
    {
        if (equipment is null || equipment.Code != document.Equipment.Code)
            return new("equipment_unknown", "This equipment is not registered on the server.");
        if (version?.PublishedAt is null || version.Number != document.Checklist.Number)
            return new("checklist_mismatch", "This checklist is not published on the server.");
        if (!IsFilled(document.Equipment.Name, MaximumName) ||
            document.Equipment.Site is { } site && !IsFilled(site.Name, MaximumName))
            return new("validation_failed", "The name of the equipment or of the site is not valid.");
        if (document.AssignmentId is not null && assignment is null)
            return new("assignment_unknown", "This assignment is not registered on the server.");
        if (assignment is not null && assignment.EquipmentId != equipment.Id)
            return new("assignment_mismatch", "The assignment does not belong to this equipment.");
        if (document.CorrectionOf != assignment?.CorrectionOf)
            return new("correction_mismatch", "This inspection does not answer the one that was returned.");

        var items = version.Items.ToDictionary(item => item.Id);
        var answered = new HashSet<Guid>();
        foreach (var answer in document.Answers)
        {
            if (answer is null || !items.TryGetValue(answer.ItemId, out var item) || item.Prompt != answer.Prompt)
                return new("checklist_mismatch", "An answer does not belong to the published checklist.");
            if (!answered.Add(item.Id) || Fails(item, answer) is not { } failed)
                return new("validation_failed", $"The answer to \"{item.Prompt}\" is not valid.");
            if (failed != answer.Failed)
                return new("result_mismatch", $"The result of \"{item.Prompt}\" does not match its answer.");
        }

        if (version.Items.Find(item => item.Required && !answered.Contains(item.Id)) is { } missing)
            return new("required_answer_missing", $"\"{missing.Prompt}\" has no answer.");
        if (InFiles(document, items, answered) is { } refusal) return refusal;

        var result = document.Answers.Any(answer => answer!.Failed) ? InspectionResult.Failed : InspectionResult.Passed;
        return result == document.Result
            ? null
            : new("result_mismatch", "The result does not match the answers.");
    }

    private static Refusal? InFiles(
        SealedDocument document, Dictionary<Guid, ChecklistItem> items, HashSet<Guid> answered)
    {
        if (document.Files.Count > MaximumFiles ||
            document.Files.Any(file => file is null || !IsAcceptable(file, answered)) ||
            document.Files.DistinctBy(file => file!.Id).Count() != document.Files.Count ||
            document.Files.Sum(file => (long)file!.Size) > MaximumTotalBytes)
            return new("validation_failed", "The list of photos is not valid.");

        var photos = document.Files.Where(file => file!.Kind == FileKind.Photo)
            .CountBy(file => file!.ItemId!.Value).ToDictionary();
        if (photos.Values.Any(amount => amount > MaximumPhotosOfItem))
            return new("validation_failed", $"An item has more than {MaximumPhotosOfItem} photos.");
        if (document.Answers.FirstOrDefault(answer =>
                answer!.Failed && items[answer.ItemId].PhotoOnFailure && !photos.ContainsKey(answer.ItemId))
            is { } withoutPhoto)
            return new("required_photo_missing", $"\"{withoutPhoto.Prompt}\" failed and has no photo.");

        var signatures = document.Files.Where(file => file!.Kind == FileKind.SiteSignature).Select(file => file!.Id);
        return (document.SiteSignature, document.SiteSignatureAbsence) switch
        {
            ({ } signature, null) when IsFilled(signature.Name, MaximumName) &&
                                       signatures.SequenceEqual([signature.FileId]) => null,
            (null, { } reason) when IsFilled(reason, MaximumText) && !signatures.Any() => null,
            _ => new("site_signature_missing", "The signature of the site, or the reason for its absence, is missing.")
        };
    }

    private static bool IsAcceptable(DocumentFile file, HashSet<Guid> answered) =>
        file.Size is > 0 and <= MaximumFileBytes && P256.IsFingerprint(file.Sha256) && file.Kind switch
        {
            FileKind.Photo => file.Type == ImageCheck.Jpeg && file.ItemId is { } item && answered.Contains(item),
            _ => file.Type == ImageCheck.Png && file.ItemId is null
        };

    private static bool IsFilled(string text, int maximum) =>
        !string.IsNullOrWhiteSpace(text) && text.Length <= maximum && IsText(text);

    private static bool? Fails(ChecklistItem item, DocumentAnswer answer)
    {
        if (!IsText(answer.Note) || (answer.Value is { } text && !IsText(text))) return null;
        if (answer.NotApplicable)
            return answer.Value is null && !string.IsNullOrWhiteSpace(answer.Note) ? false : null;

        return (item.Kind, answer.Value) switch
        {
            (ItemKind.PassFail, "pass") => false,
            (ItemKind.PassFail, "fail") => true,
            (ItemKind.Number, { } value) when Reading().IsMatch(value) => IsOutside(item, value),
            (ItemKind.Text, { } value) when !string.IsNullOrWhiteSpace(value) => false,
            _ => null
        };
    }

    private static bool IsOutside(ChecklistItem item, string value)
    {
        var reading = decimal.Parse(value, CultureInfo.InvariantCulture);
        return reading < item.Minimum || reading > item.Maximum;
    }

    private static bool IsText(string value) =>
        value.Length <= MaximumText && !value.Any(c => char.IsControl(c) && c is not ('\n' or '\r' or '\t'));

    [GeneratedRegex(@"\A-?[0-9]{1,9}(\.[0-9]{1,3})?\z")]
    private static partial Regex Reading();
}
