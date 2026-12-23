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

    /// <summary>The returned inspection that this one answers.</summary>
    public Guid? CorrectionOf { get; init; }

    public AssignmentStatus Status { get; set; } = AssignmentStatus.Open;
}
