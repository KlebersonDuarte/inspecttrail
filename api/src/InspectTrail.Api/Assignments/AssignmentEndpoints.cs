using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using InspectTrail.Api.Notifications;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Assignments;

public sealed record AssignmentInput(Guid? EquipmentId, Guid? TechnicianId, DateOnly? DueOn);
public sealed record AssignmentChange(Guid? TechnicianId, DateOnly? DueOn);

public static class AssignmentEndpoints
{
    public static void MapAssignments(this IEndpointRouteBuilder api)
    {
        var assignments = api.MapGroup("/assignments").RequireAuthorization(AccessSetup.Supervisor);
        assignments.MapGet("/", ListAsync);
        assignments.MapPost("/", CreateAsync);
        assignments.MapPatch("/{id:guid}", UpdateAsync);
        assignments.MapPost("/{id:guid}/cancel", CancelAsync);
        assignments.MapPost("/{id:guid}/reopen", ReopenAsync);
    }

    private static async Task<IResult> ListAsync(
        string? status, InspectTrailDb db, CancellationToken cancellation)
    {
        AssignmentStatus? wanted = Enum.TryParse<AssignmentStatus>(status, ignoreCase: true, out var parsed)
            ? parsed
            : null;
        if (new Validation().Require(status is null || wanted is not null, "status", "Unknown status.")
                .Problem is { } problem)
            return problem;

        return Results.Ok(await db.Assignments.AsNoTracking()
            .Where(a => wanted == null || a.Status == wanted)
            .OrderBy(a => a.DueOn).ThenBy(a => a.Id)
            .ToListAsync(cancellation));
    }

    private static async Task<IResult> CreateAsync(
        AssignmentInput input, InspectTrailDb db, TimeProvider time, AssignmentNotifier notifier,
        CancellationToken cancellation)
    {
        var validation = new Validation()
            .Require(input.EquipmentId is not null, "equipmentId", "Choose the equipment.")
            .Require(input.TechnicianId is not null, "technicianId", "Choose a technician.")
            .Require(input.DueOn is not null, "dueOn", "Choose a date.");
        await CheckAsync(validation, input.TechnicianId, input.DueOn, db, time, cancellation);
        if (validation.Problem is { } problem) return problem;

        var equipment = await db.Equipment.AsNoTracking()
            .SingleOrDefaultAsync(e => e.Id == input.EquipmentId, cancellation);
        if (equipment is null) return Problems.NotFound();
        if (!equipment.Active)
            return Conflict("equipment_inactive", "This equipment is inactive. Activate it before assigning.");
        if (!await db.Set<Checklists.ChecklistVersion>()
                .AnyAsync(v => v.ChecklistId == equipment.ChecklistId && v.PublishedAt != null, cancellation))
            return Conflict("checklist_not_published", "Publish the checklist of this equipment before assigning.");

        var assignment = new Assignment
        {
            Id = Guid.CreateVersion7(),
            EquipmentId = equipment.Id,
            TechnicianId = input.TechnicianId!.Value,
            DueOn = input.DueOn!.Value
        };
        db.Assignments.Add(assignment);
        try
        {
            await db.SaveChangesAsync(cancellation);
        }
        catch (DbUpdateException e) when (IsRepeated(e))
        {
            return AlreadyAssigned();
        }

        notifier.Tell(assignment.Id);
        return Results.Created((string?)null, assignment);
    }

    private static async Task<IResult> UpdateAsync(
        Guid id, AssignmentChange change, InspectTrailDb db, TimeProvider time, AssignmentNotifier notifier,
        CancellationToken cancellation)
    {
        var validation = new Validation();
        await CheckAsync(validation, change.TechnicianId, change.DueOn, db, time, cancellation);
        if (validation.Problem is { } problem) return problem;

        var hasNewTechnician = false;
        var answer = await ChangeOpenAsync(id, db, async assignment =>
        {
            hasNewTechnician = change.TechnicianId is { } chosen && chosen != assignment.TechnicianId;
            assignment.TechnicianId = change.TechnicianId ?? assignment.TechnicianId;
            assignment.DueOn = change.DueOn ?? assignment.DueOn;
            if (hasNewTechnician && await HasArrivedAsync(assignment, db, cancellation))
                assignment.Status = AssignmentStatus.Completed;
        }, cancellation);
        if (hasNewTechnician) notifier.Tell(id);
        return answer;
    }

    private static Task<IResult> CancelAsync(Guid id, InspectTrailDb db, CancellationToken cancellation) =>
        ChangeOpenAsync(id, db, assignment =>
        {
            assignment.Status = AssignmentStatus.Cancelled;
            return Task.CompletedTask;
        }, cancellation);

    /// <summary>Undoes a cancellation, so that work already sealed for this assignment still closes it.</summary>
    private static async Task<IResult> ReopenAsync(
        Guid id, InspectTrailDb db, AssignmentNotifier notifier, CancellationToken cancellation)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellation);
        var assignment = await LockAsync(id, db, cancellation);
        if (assignment is null) return Problems.NotFound();
        if (assignment.Status == AssignmentStatus.Open) return Results.Ok(assignment);
        if (assignment.Status == AssignmentStatus.Completed) return Closed();
        if (assignment.CorrectionOf is null &&
            !await db.Equipment.AnyAsync(e => e.Id == assignment.EquipmentId && e.Active, cancellation))
            return Conflict("equipment_inactive", "This equipment is inactive. Activate it before assigning.");
        // Only the open correction of an inspection can be given to someone else.
        if (assignment.CorrectionOf is null &&
            !await db.Users.AnyAsync(u => u.Id == assignment.TechnicianId && u.Active, cancellation))
            return Conflict("technician_inactive", "This technician no longer has access. Choose another one.");

        assignment.Status = await HasArrivedAsync(assignment, db, cancellation)
            ? AssignmentStatus.Completed
            : AssignmentStatus.Open;
        try
        {
            await db.SaveChangesAsync(cancellation);
        }
        catch (DbUpdateException e) when (IsRepeated(e))
        {
            return AlreadyAssigned();
        }

        await transaction.CommitAsync(cancellation);
        notifier.Tell(id);
        return Results.Ok(assignment);
    }

    /// <summary>The technician may have finished it before losing the assignment for a while.</summary>
    private static Task<bool> HasArrivedAsync(
        Assignment assignment, InspectTrailDb db, CancellationToken cancellation) =>
        db.Inspections.AnyAsync(
            i => i.AssignmentId == assignment.Id && i.TechnicianId == assignment.TechnicianId &&
                 i.Status == InspectionStatus.Submitted, cancellation);

    private static async Task<IResult> ChangeOpenAsync(
        Guid id, InspectTrailDb db, Func<Assignment, Task> change, CancellationToken cancellation)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellation);
        var assignment = await LockAsync(id, db, cancellation);
        if (assignment is null) return Problems.NotFound();
        if (assignment.Status != AssignmentStatus.Open) return Closed();

        await change(assignment);
        await db.SaveChangesAsync(cancellation);
        await transaction.CommitAsync(cancellation);
        return Results.Ok(assignment);
    }

    public static async Task CheckAsync(
        Validation validation, Guid? technicianId, DateOnly? dueOn, InspectTrailDb db, TimeProvider time,
        CancellationToken cancellation)
    {
        if (technicianId is not null)
            validation.Require(
                await db.Users.AnyAsync(
                    u => u.Id == technicianId && u.Active && u.Role == UserRole.Technician, cancellation),
                "technicianId", "Choose an active technician.");

        // "Today" can still be yesterday in UTC terms for a supervisor in the Americas.
        var earliest = DateOnly.FromDateTime(time.GetUtcNow().UtcDateTime).AddDays(-1);
        validation.Require(dueOn is null || dueOn >= earliest, "dueOn", "Choose today or a later date.");
    }

    private static Task<Assignment?> LockAsync(Guid id, InspectTrailDb db, CancellationToken cancellation) =>
        db.Assignments.FromSql($"SELECT * FROM assignments WHERE id = {id} FOR UPDATE")
            .SingleOrDefaultAsync(cancellation);

    private static bool IsRepeated(DbUpdateException e) =>
        e.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation };

    private static IResult AlreadyAssigned() =>
        Conflict("already_assigned", "This equipment already has an open assignment.");

    private static IResult Closed() =>
        Conflict("assignment_closed", "This assignment was already completed or cancelled.");

    private static IResult Conflict(string code, string detail) =>
        Problems.Create(StatusCodes.Status409Conflict, code, detail);
}
