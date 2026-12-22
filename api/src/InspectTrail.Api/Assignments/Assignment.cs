namespace InspectTrail.Api.Assignments;

public enum AssignmentStatus
{
    Open,
    Completed,
    Cancelled
}

public sealed class Assignment
{
    public required Guid Id { get; init; }
    public required Guid EquipmentId { get; init; }
    public required Guid TechnicianId { get; set; }
    public required DateOnly DueOn { get; set; }
    public AssignmentStatus Status { get; set; } = AssignmentStatus.Open;
}
