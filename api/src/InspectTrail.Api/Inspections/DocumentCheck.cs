using System.Globalization;
using System.Text.RegularExpressions;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;

namespace InspectTrail.Api.Inspections;

public sealed record Refusal(string Code, string Detail);

public static partial class DocumentCheck
{
    private const int MaximumText = 500;

    public static Refusal? Find(
        SealedDocument document, Equipment? equipment, ChecklistVersion? version, Assignment? assignment)
    {
        if (equipment is null || equipment.Code != document.Equipment.Code)
            return new("equipment_unknown", "This equipment is not registered on the server.");
        if (version?.PublishedAt is null || version.Number != document.Checklist.Number)
            return new("checklist_mismatch", "This checklist is not published on the server.");
        if (document.AssignmentId is not null && assignment?.EquipmentId != equipment.Id)
            return new("assignment_mismatch", "The assignment does not belong to this equipment.");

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

        var result = document.Answers.Any(answer => answer!.Failed) ? InspectionResult.Failed : InspectionResult.Passed;
        return result == document.Result
            ? null
            : new("result_mismatch", "The result does not match the answers.");
    }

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
