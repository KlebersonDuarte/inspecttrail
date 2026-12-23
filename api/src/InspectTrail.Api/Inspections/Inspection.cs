namespace InspectTrail.Api.Inspections;

public enum InspectionStatus
{
    Receiving,
    Submitted
}

public enum InspectionResult
{
    Passed,
    Failed
}

public enum FileKind
{
    Photo,
    SiteSignature
}

public enum FlagReason
{
    DuplicateAssignment,
    CancelledAssignment,
    Reassigned,
    OutdatedChecklist,
    InactiveEquipment,
    PhoneClockAhead,
    PhoneClockChanged
}

public sealed class Inspection
{
    public required Guid Id { get; init; }
    public required Guid? AssignmentId { get; init; }
    public required Guid? CorrectionOf { get; init; }
    public required Guid EquipmentId { get; init; }
    public required string EquipmentName { get; init; }
    public required string SiteName { get; init; }
    public required Guid ChecklistVersionId { get; init; }
    public required Guid TechnicianId { get; init; }
    public required byte[] Document { get; init; }
    public required byte[] DocumentSha256 { get; init; }
    public required Guid DeviceId { get; init; }
    public required byte[] Signature { get; init; }
    public required InspectionResult Result { get; init; }
    public required DateTimeOffset StartedAt { get; init; }
    public required DateTimeOffset FinishedAt { get; init; }
    public required DateTimeOffset ReceivedAt { get; init; }
    public InspectionStatus Status { get; set; } = InspectionStatus.Receiving;
    public DateTimeOffset? SubmittedAt { get; set; }

    /// <summary>A supervisor stopped waiting for the rest of it.</summary>
    public DateTimeOffset? AbandonedAt { get; set; }

    public List<InspectionAnswer> Answers { get; init; } = [];
    public List<InspectionFlag> Flags { get; } = [];
    public List<EvidenceFile> Files { get; init; } = [];
}

public sealed class EvidenceFile
{
    public required Guid InspectionId { get; init; }
    public required Guid Id { get; init; }
    public required Guid? ItemId { get; init; }
    public required FileKind Kind { get; init; }
    public required string Type { get; init; }
    public required int Size { get; init; }
    public required byte[] Sha256 { get; init; }
    public DateTimeOffset? StoredAt { get; set; }
}

public sealed class InspectionAnswer
{
    public required Guid InspectionId { get; init; }
    public required Guid ItemId { get; init; }
    public required string? Value { get; init; }
    public required bool NotApplicable { get; init; }
    public required string Note { get; init; }
    public required bool Failed { get; init; }
}

public sealed class InspectionFlag
{
    public required Guid InspectionId { get; init; }
    public required FlagReason Reason { get; init; }
}
