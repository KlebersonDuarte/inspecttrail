namespace InspectTrail.Api.Tickets;

public enum TicketState
{
    Waiting,
    Opened,
    Attention
}

/// <summary>One critical failure of one inspection. Its identifier is the key that keeps SupportFlow from opening it twice.</summary>
public sealed class FailureTicket
{
    public required Guid Id { get; init; }
    public required Guid InspectionId { get; init; }
    public required Guid ItemId { get; init; }
    public required Guid EquipmentId { get; init; }
    public required Guid ItemKey { get; init; }
    public required DateTimeOffset CreatedAt { get; init; }
    public required DateTimeOffset NextAttemptAt { get; set; }
    public TicketState State { get; set; } = TicketState.Waiting;
    public int Attempts { get; set; }
    public string? Problem { get; set; }

    public TicketContent? Content { get; set; }

    public string? Protocol { get; set; }
    public string? RemoteStatus { get; set; }
    public DateTimeOffset? CheckedAt { get; set; }
}

/// <summary>Saved before the first attempt, because a repeated key is only accepted with the same content.</summary>
public sealed record TicketContent(int CategoryId, string Title, string Description, Guid[] PhotoIds);
