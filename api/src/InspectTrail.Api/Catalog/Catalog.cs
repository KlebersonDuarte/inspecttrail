namespace InspectTrail.Api.Catalog;

public sealed class Site
{
    public required Guid Id { get; init; }
    public required string Name { get; set; }
    public required string Address { get; set; }
}

public sealed class Equipment
{
    public required Guid Id { get; init; }
    public string Code { get; private init; } = null!;
    public required string Name { get; set; }
    public required Guid SiteId { get; set; }
    public required Guid ChecklistId { get; set; }
    public bool Active { get; set; } = true;
}
