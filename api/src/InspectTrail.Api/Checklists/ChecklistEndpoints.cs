using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Checklists;

public sealed record ChecklistInput(string? Name);
public sealed record PublishInput(int Version, string? Revision);
public sealed record DraftInput(int Version, string? Revision, List<DraftItemInput>? Items);

public sealed record ChecklistSummary(Guid Id, string Name, int? PublishedVersion, bool HasDraft, int EquipmentCount);
public sealed record ChecklistDetails(
    Guid Id, string Name, int NextVersion, string? DraftRevision, IEnumerable<VersionDetails> Versions);
public sealed record VersionDetails(int Number, DateTimeOffset? PublishedAt, IEnumerable<ItemDetails> Items);

public sealed record ItemDetails(
    Guid ItemKey, string Prompt, ItemKind Kind, bool Required, decimal? Minimum, decimal? Maximum, string? Unit,
    bool PhotoOnFailure, bool Critical);

public static class ChecklistEndpoints
{
    public static void MapChecklists(this IEndpointRouteBuilder api)
    {
        var checklists = api.MapGroup("/checklists").RequireAuthorization(AccessSetup.Supervisor);
        checklists.MapGet("/", ListAsync);
        checklists.MapGet("/{id:guid}", GetAsync);
        checklists.MapPost("/", CreateAsync);
        checklists.MapPut("/{id:guid}/draft", SaveDraftAsync);
        checklists.MapPost("/{id:guid}/publish", PublishAsync);
    }

    private static Task<List<ChecklistSummary>> ListAsync(InspectTrailDb db, CancellationToken cancellation) =>
        db.Checklists.OrderBy(c => c.Name).ThenBy(c => c.Id)
            .Select(c => new ChecklistSummary(
                c.Id, c.Name,
                c.Versions.Where(v => v.PublishedAt != null).Max(v => (int?)v.Number),
                c.Versions.Any(v => v.PublishedAt == null),
                db.Equipment.Count(e => e.ChecklistId == c.Id)))
            .ToListAsync(cancellation);

    private static async Task<IResult> GetAsync(Guid id, InspectTrailDb db, CancellationToken cancellation) =>
        await FindAsync(id, db, cancellation) is { } checklist ? Results.Ok(Describe(checklist)) : Problems.NotFound();

    private static async Task<IResult> CreateAsync(
        ChecklistInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        if (new Validation().Text(input.Name, "name", 100).Problem is { } problem) return problem;

        var checklist = new Checklist { Id = Guid.CreateVersion7(), Name = input.Name!.Trim() };
        db.Checklists.Add(checklist);
        await db.SaveChangesAsync(cancellation);
        return Results.Created((string?)null, Describe(checklist));
    }

    private static async Task<IResult> SaveDraftAsync(
        Guid id, DraftInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellation);
        if (await LockAsync(id, db, cancellation) is not { } checklist) return Problems.NotFound();
        if (input.Version != checklist.NextNumber) return VersionAlreadyPublished();

        var knownKeys = checklist.Versions.SelectMany(v => v.Items).Select(i => i.ItemKey).ToHashSet();
        var items = input.Items ?? [];
        if (DraftItemInput.Validate(items, knownKeys) is { } problem) return problem;

        var draft = checklist.Draft;
        // The answer to the same save can have been lost on the way.
        if (input.Revision != draft?.Revision)
            return draft is not null && DraftItemInput.AreIn(items, draft)
                ? Results.Ok(Describe(checklist))
                : DraftChanged();
        if (draft is null)
        {
            draft = new ChecklistVersion
            {
                Id = Guid.CreateVersion7(),
                ChecklistId = id,
                Number = checklist.NextNumber
            };
            db.Add(draft);
        }
        else
        {
            await db.Set<ChecklistItem>().Where(i => i.VersionId == draft.Id).ExecuteDeleteAsync(cancellation);
            foreach (var item in draft.Items.ToList()) db.Entry(item).State = EntityState.Detached;
            draft.Items.Clear();
        }

        db.AddRange(items.Select((item, index) => item.ToItem(draft.Id, index + 1)));
        await db.SaveChangesAsync(cancellation);
        await transaction.CommitAsync(cancellation);
        return Results.Ok(Describe(checklist));
    }

    private static async Task<IResult> PublishAsync(
        Guid id, PublishInput input, InspectTrailDb db, TimeProvider time, CancellationToken cancellation)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellation);
        if (await LockAsync(id, db, cancellation) is not { } checklist) return Problems.NotFound();
        if (input.Version != checklist.NextNumber) return VersionAlreadyPublished();
        if (input.Revision != checklist.Draft?.Revision) return DraftChanged();
        if (checklist.Draft is not { Items.Count: > 0 } draft)
            return Problems.Create(StatusCodes.Status409Conflict, "draft_empty", "Add at least one item before publishing.");
        if (DraftItemInput.LimitPhotos(draft.Items.Count(item => item.PhotoOnFailure)).Problem is { } problem) return problem;

        var now = time.GetUtcNow();
        draft.PublishedAt = now.AddTicks(-(now.Ticks % TimeSpan.TicksPerMicrosecond));
        await db.SaveChangesAsync(cancellation);
        await transaction.CommitAsync(cancellation);
        return Results.Ok(Describe(checklist));
    }

    private static async Task<Checklist?> LockAsync(Guid id, InspectTrailDb db, CancellationToken cancellation)
    {
        await db.Database.ExecuteSqlAsync($"SELECT 1 FROM checklists WHERE id = {id} FOR UPDATE", cancellation);
        return await FindAsync(id, db, cancellation);
    }

    private static Task<Checklist?> FindAsync(Guid id, InspectTrailDb db, CancellationToken cancellation) =>
        db.Checklists.Include(c => c.Versions).ThenInclude(v => v.Items)
            .SingleOrDefaultAsync(c => c.Id == id, cancellation);

    private static IResult VersionAlreadyPublished() =>
        Problems.Create(StatusCodes.Status409Conflict, "version_already_published",
            "This version was already published. Open the checklist again to edit the next one.");

    private static IResult DraftChanged() => Problems.Create(StatusCodes.Status409Conflict, "draft_changed",
        "Someone else changed this draft after you opened it.");

    private static ChecklistDetails Describe(Checklist checklist) => new(
        checklist.Id, checklist.Name, checklist.NextNumber, checklist.Draft?.Revision,
        checklist.Versions.OrderByDescending(v => v.Number).Select(v => new VersionDetails(
            v.Number, v.PublishedAt,
            v.Items.OrderBy(i => i.Position).Select(i => new ItemDetails(
                i.ItemKey, i.Prompt, i.Kind, i.Required, i.Minimum, i.Maximum, i.Unit, i.PhotoOnFailure,
                i.Critical)))));
}
