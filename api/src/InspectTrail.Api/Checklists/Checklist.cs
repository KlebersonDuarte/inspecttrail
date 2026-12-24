using System.Security.Cryptography;

namespace InspectTrail.Api.Checklists;

public enum ItemKind
{
    PassFail,
    Number,
    Text
}

public sealed class Checklist
{
    public required Guid Id { get; init; }
    public required string Name { get; set; }
    public List<ChecklistVersion> Versions { get; } = [];

    public ChecklistVersion? Draft => Versions.SingleOrDefault(v => v.PublishedAt is null);
    public int NextNumber => Versions.Where(v => v.PublishedAt is not null).Max(v => (int?)v.Number) + 1 ?? 1;
}

public sealed class ChecklistVersion
{
    public required Guid Id { get; init; }
    public required Guid ChecklistId { get; init; }
    public required int Number { get; init; }
    public DateTimeOffset? PublishedAt { get; set; }
    public List<ChecklistItem> Items { get; } = [];

    /// <summary>Different after each save, because the items are created again.</summary>
    public string Revision => Convert.ToHexStringLower(SHA256.HashData(
        [.. Items.OrderBy(i => i.Position).SelectMany(i => i.Id.ToByteArray())]))[..16];
}

public sealed class ChecklistItem
{
    public required Guid Id { get; init; }
    public required Guid VersionId { get; init; }
    public required Guid ItemKey { get; init; }
    public required int Position { get; init; }
    public required string Prompt { get; init; }
    public required ItemKind Kind { get; init; }
    public required bool Required { get; init; }
    public decimal? Minimum { get; init; }
    public decimal? Maximum { get; init; }
    public string? Unit { get; init; }
    public required bool PhotoOnFailure { get; init; }
    public required bool Critical { get; init; }
}
