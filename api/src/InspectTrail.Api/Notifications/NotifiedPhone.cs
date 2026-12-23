namespace InspectTrail.Api.Notifications;

/// <summary>The address of one phone at Google, which belongs to whoever is signed in on it.</summary>
public sealed class NotifiedPhone
{
    public required string InstallationId { get; init; }
    public required Guid TechnicianId { get; init; }
    public required DateTimeOffset SeenAt { get; init; }
}
