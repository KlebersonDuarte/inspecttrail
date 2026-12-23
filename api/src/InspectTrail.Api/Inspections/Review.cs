namespace InspectTrail.Api.Inspections;

public enum ReviewDecision
{
    Approved,
    Returned
}

/// <summary>Apart from the inspection, which never changes after it arrives.</summary>
public sealed class Review
{
    public required Guid InspectionId { get; init; }
    public required Guid SupervisorId { get; init; }
    public required ReviewDecision Decision { get; init; }
    public string? Reason { get; init; }
    public required DateTimeOffset DecidedAt { get; init; }

    public bool Repeats(Review other) =>
        SupervisorId == other.SupervisorId && Decision == other.Decision && Reason == other.Reason;
}
