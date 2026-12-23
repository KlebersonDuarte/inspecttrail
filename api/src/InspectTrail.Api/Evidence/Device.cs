namespace InspectTrail.Api.Evidence;

/// <summary>The key of one technician on one phone.</summary>
public sealed class Device
{
    public required Guid Id { get; init; }
    public required Guid TechnicianId { get; init; }
    public required byte[] PublicKey { get; init; }
    public required byte[] KeySha256 { get; init; }
    public required string Model { get; init; }
    public required DateTimeOffset RegisteredAt { get; init; }
    public DateTimeOffset? RevokedAt { get; set; }
}
