namespace InspectTrail.Api.Retention;

/// <summary>Explains why a receipt no longer has its inspection. Only the owner of the database can write it.</summary>
public sealed class Deletion
{
    public required Guid InspectionId { get; init; }
    public required DateTimeOffset DeletedAt { get; init; }
    public DateTimeOffset? FilesDeletedAt { get; set; }
}
