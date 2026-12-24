using InspectTrail.Api.Access;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Tickets;

public sealed record TicketSummary(
    Guid Id, Guid InspectionId, Guid ItemId, string Prompt, string EquipmentCode, string EquipmentName,
    string SiteName, DateTimeOffset CreatedAt, TicketState State, string? Problem, DateTimeOffset? NextAttemptAt,
    string? Protocol, string? RemoteStatus);

public sealed record TicketList(bool Connected, List<TicketSummary> Items, int Unopened, bool HasMore);

public static class TicketEndpoints
{
    private const int MaximumItems = 200;

    public static IServiceCollection AddTickets(this IServiceCollection services, SupportFlowSettings? settings)
    {
        services.AddSingleton(new TicketConnection(settings is not null));
        if (settings is null) return services;
        services.AddSingleton(settings);
        services.AddSingleton<SupportFlowSession>();
        services.AddHttpClient<SupportFlowClient>(http =>
        {
            http.BaseAddress = new Uri(settings.Url.AbsoluteUri.TrimEnd('/') + "/");
            http.Timeout = TimeSpan.FromSeconds(20);
        });
        services.AddScoped<TicketDesk>();
        services.AddHostedService<TicketWorker>();
        return services;
    }

    public static void MapTickets(this IEndpointRouteBuilder api)
    {
        var tickets = api.MapGroup("/tickets").RequireAuthorization(AccessSetup.Supervisor);
        tickets.MapGet("/", ListAsync);
        tickets.MapPost("/{id:guid}/retry", RetryAsync);
    }

    /// <summary>Saved together with the inspection, whether SupportFlow answers or not.</summary>
    public static async Task RegisterAsync(
        Inspection inspection, InspectTrailDb db, DateTimeOffset now, CancellationToken cancellation)
    {
        var failures = await (
            from answer in db.Set<InspectionAnswer>()
            join item in db.Set<ChecklistItem>() on answer.ItemId equals item.Id
            where answer.InspectionId == inspection.Id && answer.Failed && item.Critical
            select new { item.Id, item.ItemKey }).ToListAsync(cancellation);
        db.FailureTickets.AddRange(failures.Select(failure => new FailureTicket
        {
            Id = Guid.CreateVersion7(),
            InspectionId = inspection.Id,
            ItemId = failure.Id,
            EquipmentId = inspection.EquipmentId,
            ItemKey = failure.ItemKey,
            CreatedAt = now,
            NextAttemptAt = now
        }));
    }

    public static IQueryable<TicketSummary> Describe(InspectTrailDb db, IQueryable<FailureTicket> tickets) =>
        from ticket in tickets.AsNoTracking()
        join inspection in db.Inspections on ticket.InspectionId equals inspection.Id
        join equipment in db.Equipment on ticket.EquipmentId equals equipment.Id
        join item in db.Set<ChecklistItem>() on ticket.ItemId equals item.Id
        orderby ticket.State == TicketState.Attention descending, ticket.State == TicketState.Waiting descending,
            ticket.CreatedAt descending, item.Position
        select new TicketSummary(
            ticket.Id, inspection.Id, item.Id, item.Prompt, equipment.Code, inspection.EquipmentName,
            inspection.SiteName, ticket.CreatedAt, ticket.State, ticket.Problem,
            ticket.State == TicketState.Waiting ? ticket.NextAttemptAt : null, ticket.Protocol, ticket.RemoteStatus);

    private static async Task<IResult> ListAsync(
        InspectTrailDb db, TicketConnection connection, CancellationToken cancellation)
    {
        var items = await Describe(db, db.FailureTickets).Take(MaximumItems + 1).ToListAsync(cancellation);
        var unopened = await db.FailureTickets.CountAsync(t => t.State != TicketState.Opened, cancellation);
        return Results.Ok(new TicketList(
            connection.Exists, [.. items.Take(MaximumItems)], unopened, items.Count > MaximumItems));
    }

    private static async Task<IResult> RetryAsync(
        Guid id, InspectTrailDb db, TimeProvider time, CancellationToken cancellation)
    {
        var now = time.GetUtcNow();
        await db.FailureTickets
            .Where(t => t.Id == id && (t.State != TicketState.Opened || t.RemoteStatus == RemoteTicket.Gone))
            .ExecuteUpdateAsync(set => set
                .SetProperty(t => t.State, TicketState.Waiting).SetProperty(t => t.NextAttemptAt, now)
                .SetProperty(t => t.Protocol, (string?)null).SetProperty(t => t.RemoteStatus, (string?)null)
                .SetProperty(t => t.CheckedAt, (DateTimeOffset?)null), cancellation);
        return await Describe(db, db.FailureTickets.Where(t => t.Id == id)).SingleOrDefaultAsync(cancellation)
            is { } ticket
            ? Results.Ok(ticket)
            : Problems.NotFound();
    }
}

public sealed record TicketConnection(bool Exists);
