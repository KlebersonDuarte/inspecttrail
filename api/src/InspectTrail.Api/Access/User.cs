namespace InspectTrail.Api.Access;

public enum UserRole
{
    Technician,
    Supervisor
}

public sealed class User
{
    public required Guid Id { get; init; }
    public required string FirebaseUid { get; init; }
    public required string DisplayName { get; set; }
    public required UserRole Role { get; init; }
    public bool Active { get; set; } = true;
}
