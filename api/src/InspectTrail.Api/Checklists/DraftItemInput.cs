using InspectTrail.Api.Inspections;

namespace InspectTrail.Api.Checklists;

public sealed record DraftItemInput(
    Guid? ItemKey, string? Prompt, ItemKind Kind, bool Required, decimal? Minimum, decimal? Maximum, string? Unit,
    bool PhotoOnFailure, bool Critical)
{
    private const int MaximumItems = 100;
    private const decimal MaximumLimit = 1_000_000_000;

    public static Validation LimitPhotos(int amount) => new Validation()
        .Require(amount <= DocumentCheck.MaximumPhotos, "items",
            $"At most {DocumentCheck.MaximumPhotos} items can ask for a photo when they fail.");

    public static IResult? Validate(IReadOnlyList<DraftItemInput> items, IReadOnlySet<Guid> knownKeys)
    {
        var validation = LimitPhotos(items.Count(item => item.PhotoOnFailure))
            .Require(items.Count <= MaximumItems, "items", $"Use at most {MaximumItems} items.");
        var usedKeys = new HashSet<Guid>();

        for (var i = 0; i < items.Count; i++)
        {
            var item = items[i];
            var field = $"items[{i}]";
            validation.Text(item.Prompt, $"{field}.prompt", 200)
                .Require(item.ItemKey is not { } key || (knownKeys.Contains(key) && usedKeys.Add(key)),
                    $"{field}.itemKey", "This item does not belong to the checklist.")
                .Require(item.Kind != ItemKind.Text || item is { Critical: false, PhotoOnFailure: false },
                    $"{field}.kind", "A text item cannot fail.");

            if (item.Kind == ItemKind.Number)
                validation.OptionalText(item.Unit, $"{field}.unit", 20)
                    .Require(IsLimit(item.Minimum) && IsLimit(item.Maximum), $"{field}.minimum",
                        "Use at most three decimal places and nine digits.")
                    .Require(!(item.Minimum > item.Maximum), $"{field}.minimum",
                        "The minimum is higher than the maximum.");
            else
                validation.Require(item is { Minimum: null, Maximum: null, Unit: null }, $"{field}.kind",
                    "Only a number item has limits and a unit.");
        }

        return validation.Problem;
    }

    public static bool AreIn(IReadOnlyList<DraftItemInput> items, ChecklistVersion draft)
    {
        var saved = draft.Items.OrderBy(i => i.Position).ToList();
        return items.Count == saved.Count && items.Zip(saved).All(pair => pair.First.IsIn(pair.Second));
    }

    private bool IsIn(ChecklistItem saved) =>
        (ItemKey is null || ItemKey == saved.ItemKey) && Prompt!.Trim() == saved.Prompt && Kind == saved.Kind &&
        Required == saved.Required && Minimum == saved.Minimum && Maximum == saved.Maximum &&
        Unit?.Trim() == saved.Unit && PhotoOnFailure == saved.PhotoOnFailure && Critical == saved.Critical;

    public ChecklistItem ToItem(Guid versionId, int position) => new()
    {
        Id = Guid.CreateVersion7(),
        VersionId = versionId,
        ItemKey = ItemKey ?? Guid.CreateVersion7(),
        Position = position,
        Prompt = Prompt!.Trim(),
        Kind = Kind,
        Required = Required,
        Minimum = Minimum,
        Maximum = Maximum,
        Unit = Unit?.Trim(),
        PhotoOnFailure = PhotoOnFailure,
        Critical = Critical
    };

    private static bool IsLimit(decimal? value) =>
        value is not { } number || (Math.Abs(number) < MaximumLimit && decimal.Round(number, 3) == number);
}
