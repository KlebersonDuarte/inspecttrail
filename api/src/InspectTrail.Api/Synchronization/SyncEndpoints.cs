using System.Data;
using System.Security.Cryptography;
using System.Text.Json;
using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.AspNetCore.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Microsoft.Net.Http.Headers;

namespace InspectTrail.Api.Synchronization;

public sealed record PhoneData(
    Guid TechnicianId, List<Site> Sites, List<PhoneEquipment> Equipment, List<PhoneChecklist> Checklists,
    List<PhoneAssignment> Assignments, List<PhoneCorrection> Corrections, List<PhoneReview> Reviews);

public sealed record PhoneEquipment(Guid Id, string Code, string Name, Guid SiteId, Guid ChecklistId);
public sealed record PhoneAssignment(Guid Id, Guid EquipmentId, DateOnly DueOn);

/// <summary>Apart from the assignments, so that an older application ignores it.</summary>
public sealed record PhoneCorrection(Guid Id, Guid EquipmentId, DateOnly DueOn, Guid CorrectionOf, string Reason);

public sealed record PhoneReview(Guid InspectionId, ReviewDecision Decision, string? Reason, DateTimeOffset DecidedAt);

public sealed record PhoneChecklist(
    Guid VersionId, Guid ChecklistId, string Name, int Number, IEnumerable<PhoneItem> Items);

public sealed record PhoneItem(
    Guid Id, string Prompt, ItemKind Kind, bool Required, decimal? Minimum, decimal? Maximum, string? Unit,
    bool PhotoOnFailure, bool Critical);

public static class SyncEndpoints
{
    /// <summary>The phone forgets a sent inspection after seven days.</summary>
    private static readonly TimeSpan ReviewsStay = TimeSpan.FromDays(8);

    public static void MapSync(this IEndpointRouteBuilder api) =>
        api.MapGet("/sync", DownloadAsync).RequireAuthorization(AccessSetup.Technician);

    private static async Task<IResult> DownloadAsync(
        CurrentUser current, HttpContext context, InspectTrailDb db, IOptions<JsonOptions> json, TimeProvider time,
        CancellationToken cancellation)
    {
        var data = await CollectAsync(current, db, time, cancellation);
        var content = JsonSerializer.SerializeToUtf8Bytes(data, json.Value.SerializerOptions);
        var version = new EntityTagHeaderValue($"\"{Convert.ToHexStringLower(SHA256.HashData(content))}\"");
        context.Response.Headers.CacheControl = "private, no-cache";
        return Results.Bytes(content, "application/json", entityTag: version);
    }

    private static async Task<PhoneData> CollectAsync(
        CurrentUser current, InspectTrailDb db, TimeProvider time, CancellationToken cancellation)
    {
        await using var snapshot = await db.Database.BeginTransactionAsync(
            IsolationLevel.RepeatableRead, cancellation);

        var assignments = await db.Assignments
            .Where(a => a.TechnicianId == current.User.Id && a.Status == AssignmentStatus.Open &&
                        a.CorrectionOf == null)
            .OrderBy(a => a.DueOn).ThenBy(a => a.Id)
            .Select(a => new PhoneAssignment(a.Id, a.EquipmentId, a.DueOn))
            .ToListAsync(cancellation);
        var corrections = await (
            from assignment in db.Assignments
            join review in db.Reviews on assignment.CorrectionOf equals review.InspectionId
            where assignment.TechnicianId == current.User.Id && assignment.Status == AssignmentStatus.Open
            orderby assignment.DueOn, assignment.Id
            select new PhoneCorrection(
                assignment.Id, assignment.EquipmentId, assignment.DueOn, review.InspectionId, review.Reason!))
            .ToListAsync(cancellation);
        var assigned = assignments.Select(a => a.EquipmentId).Concat(corrections.Select(c => c.EquipmentId)).ToList();
        var equipment = await db.Equipment
            .Where(e => e.Active || assigned.Contains(e.Id))
            .OrderBy(e => e.Code)
            .Select(e => new PhoneEquipment(e.Id, e.Code, e.Name, e.SiteId, e.ChecklistId))
            .ToListAsync(cancellation);

        var siteIds = equipment.Select(e => e.SiteId).Distinct().ToList();
        var sites = await db.Sites.AsNoTracking()
            .Where(s => siteIds.Contains(s.Id)).OrderBy(s => s.Name).ThenBy(s => s.Id)
            .ToListAsync(cancellation);
        var checklistIds = equipment.Select(e => e.ChecklistId).Distinct().ToList();
        var checklists = await db.Checklists.AsNoTracking()
            .Where(c => checklistIds.Contains(c.Id)).OrderBy(c => c.Name).ThenBy(c => c.Id)
            .Include(c => c.Versions.Where(v => v.PublishedAt != null).OrderByDescending(v => v.Number).Take(1))
            .ThenInclude(v => v.Items)
            .ToListAsync(cancellation);

        var since = time.GetUtcNow() - ReviewsStay;
        var reviews = await (
            from review in db.Reviews
            join inspection in db.Inspections on review.InspectionId equals inspection.Id
            where inspection.TechnicianId == current.User.Id && inspection.SubmittedAt > since
            orderby inspection.Id
            select new PhoneReview(review.InspectionId, review.Decision, review.Reason, review.DecidedAt))
            .ToListAsync(cancellation);

        return new PhoneData(
            current.User.Id, sites, equipment, [.. checklists.SelectMany(Describe)], assignments, corrections, reviews);
    }

    private static IEnumerable<PhoneChecklist> Describe(Checklist checklist) =>
        checklist.Versions.Select(version => new PhoneChecklist(
            version.Id, checklist.Id, checklist.Name, version.Number,
            version.Items.OrderBy(i => i.Position).Select(i => new PhoneItem(
                i.Id, i.Prompt, i.Kind, i.Required, i.Minimum, i.Maximum, i.Unit, i.PhotoOnFailure, i.Critical))));
}
