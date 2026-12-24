using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Notifications;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Inspections;

public sealed record ReturnInput(string? Reason, Guid? TechnicianId, DateOnly? DueOn);

public static class ReviewEndpoints
{
    private const int MaximumReason = 500;

    public static void MapReviews(this IEndpointRouteBuilder api)
    {
        var inspection = api.MapGroup("/inspections/{id:guid}").RequireAuthorization(AccessSetup.Supervisor);
        inspection.MapPost("/approve", ApproveAsync);
        inspection.MapPost("/return", ReturnAsync);
        inspection.MapPost("/stop-waiting", StopWaitingAsync);
        inspection.MapPost("/wait-again", WaitAgainAsync);
    }

    private static async Task<IResult> ApproveAsync(
        Guid id, CurrentUser current, InspectTrailDb db, SealCheck seals, EvidenceStorage storage, TimeProvider time,
        CancellationToken cancellation)
    {
        var inspection = await db.Inspections.AsNoTracking().AsSplitQuery()
            .Include(i => i.Answers).Include(i => i.Flags).Include(i => i.Files)
            .SingleOrDefaultAsync(i => i.Id == id && i.Status == InspectionStatus.Submitted, cancellation);
        if (inspection is null) return Problems.NotFound();

        var review = new Review
        {
            InspectionId = id,
            SupervisorId = current.User.Id,
            Decision = ReviewDecision.Approved,
            DecidedAt = time.GetUtcNow()
        };
        if (await FindDecidedAsync(review, null, db, cancellation) is { } decided) return decided;

        var seal = await seals.ReadAsync(id, cancellation);
        if ((seal.FindProblem() ?? CopyCheck.FindProblem(inspection, seal.Receipt)) is not null)
            return EvidenceEndpoints.Changed();
        foreach (var file in inspection.Files)
            if (await storage.ReadAsync(id, file.Id, cancellation) is not { } content ||
                !EvidenceEndpoints.Matches(file, content))
                return EvidenceEndpoints.Changed();

        return await DecideAsync(review, null, null, db, cancellation);
    }

    private static async Task<IResult> ReturnAsync(
        Guid id, ReturnInput input, CurrentUser current, InspectTrailDb db, TimeProvider time,
        AssignmentNotifier notifier, CancellationToken cancellation)
    {
        var equipmentId = await db.Inspections.Where(i => i.Id == id && i.Status == InspectionStatus.Submitted)
            .Select(i => (Guid?)i.EquipmentId).SingleOrDefaultAsync(cancellation);
        if (equipmentId is null) return Problems.NotFound();

        var review = new Review
        {
            InspectionId = id,
            SupervisorId = current.User.Id,
            Decision = ReviewDecision.Returned,
            Reason = input.Reason?.Trim(),
            DecidedAt = time.GetUtcNow()
        };
        if (await FindDecidedAsync(review, input, db, cancellation) is { } decided) return decided;

        var validation = new Validation()
            .Text(input.Reason, "reason", MaximumReason)
            .Require(input.TechnicianId is not null, "technicianId", "Choose a technician.")
            .Require(input.DueOn is not null, "dueOn", "Choose a date.");
        await AssignmentEndpoints.CheckAsync(
            validation, input.TechnicianId, input.DueOn, db, time, cancellation);
        if (validation.Problem is { } problem) return problem;

        var correction = new Assignment
        {
            Id = Guid.CreateVersion7(),
            EquipmentId = equipmentId.Value,
            TechnicianId = input.TechnicianId!.Value,
            DueOn = input.DueOn!.Value,
            CorrectionOf = id
        };
        var answer = await DecideAsync(review, correction, input, db, cancellation);
        // Without the row, somebody else decided first and nothing is sent.
        notifier.Tell(correction.Id);
        return answer;
    }

    private static async Task<IResult> DecideAsync(
        Review review, Assignment? correction, ReturnInput? input, InspectTrailDb db, CancellationToken cancellation)
    {
        db.Reviews.Add(review);
        if (correction is not null) db.Assignments.Add(correction);
        try
        {
            await db.SaveChangesAsync(cancellation);
        }
        catch (DbUpdateException e) when (e.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation
        })
        {
            // Somebody decided at the same time.
        }

        return (await FindDecidedAsync(review, input, db, cancellation))!;
    }

    /// <summary>A repeated decision gets the same answer, because the first answer can be lost on the way.</summary>
    private static async Task<IResult?> FindDecidedAsync(
        Review review, ReturnInput? input, InspectTrailDb db, CancellationToken cancellation)
    {
        var decided = await db.Reviews.AsNoTracking()
            .SingleOrDefaultAsync(r => r.InspectionId == review.InspectionId, cancellation);
        if (decided is null) return null;
        var isSame = decided.Repeats(review) && (input is null || await db.Assignments.AnyAsync(a =>
            a.CorrectionOf == review.InspectionId && a.TechnicianId == input.TechnicianId && a.DueOn == input.DueOn,
            cancellation));
        return isSame
            ? Results.Ok(new { decided.InspectionId, decided.Decision, decided.Reason, decided.DecidedAt })
            : Problems.Create(StatusCodes.Status409Conflict, "already_reviewed",
                "This inspection was already reviewed. The decision is final.");
    }

    private static Task<IResult> StopWaitingAsync(
        Guid id, InspectTrailDb db, TimeProvider time, CancellationToken cancellation) =>
        ChangeWaitingAsync(id, time.GetUtcNow(), db, cancellation);

    private static Task<IResult> WaitAgainAsync(Guid id, InspectTrailDb db, CancellationToken cancellation) =>
        ChangeWaitingAsync(id, null, db, cancellation);

    /// <summary>Only takes it off the wall. Whatever arrived stays, and the phone can still send the rest.</summary>
    private static async Task<IResult> ChangeWaitingAsync(
        Guid id, DateTimeOffset? abandonedAt, InspectTrailDb db, CancellationToken cancellation)
    {
        var changed = await db.Inspections.Where(i => i.Id == id && i.Status == InspectionStatus.Receiving)
            .ExecuteUpdateAsync(set => set.SetProperty(i => i.AbandonedAt, abandonedAt), cancellation);
        if (changed > 0) return Results.Ok(new { id, abandonedAt });
        return await db.Inspections.AnyAsync(i => i.Id == id, cancellation)
            ? Problems.Create(StatusCodes.Status409Conflict, "already_arrived", "This inspection has just arrived.")
            : Problems.NotFound();
    }
}
