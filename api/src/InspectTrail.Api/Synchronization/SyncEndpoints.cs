using System.Data;
using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Synchronization;

public sealed record PhoneData(
    Guid TechnicianId, List<Site> Sites, List<PhoneEquipment> Equipment, List<PhoneChecklist> Checklists,
    List<PhoneAssignment> Assignments);

public sealed record PhoneEquipment(Guid Id, string Code, string Name, Guid SiteId, Guid ChecklistId);
public sealed record PhoneAssignment(Guid Id, Guid EquipmentId, DateOnly DueOn);
public sealed record PhoneChecklist(
    Guid VersionId, Guid ChecklistId, string Name, int Number, IEnumerable<PhoneItem> Items);

public sealed record PhoneItem(
    Guid Id, string Prompt, ItemKind Kind, bool Required, decimal? Minimum, decimal? Maximum, string? Unit,
    bool PhotoOnFailure, bool Critical);

public static class SyncEndpoints
{
    public static void MapSync(this IEndpointRouteBuilder api) =>
        api.MapGet("/sync", DownloadAsync).RequireAuthorization(AccessSetup.Technician);

    private static async Task<PhoneData> DownloadAsync(
        CurrentUser current, InspectTrailDb db, CancellationToken cancellation)
    {
        await using var snapshot = await db.Database.BeginTransactionAsync(
            IsolationLevel.RepeatableRead, cancellation);

        var assignments = await db.Assignments
            .Where(a => a.TechnicianId == current.User.Id && a.Status == AssignmentStatus.Open)
            .OrderBy(a => a.DueOn).ThenBy(a => a.Id)
            .Select(a => new PhoneAssignment(a.Id, a.EquipmentId, a.DueOn))
            .ToListAsync(cancellation);
        var assigned = assignments.ConvertAll(a => a.EquipmentId);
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

        return new PhoneData(current.User.Id, sites, equipment, [.. checklists.SelectMany(Describe)], assignments);
    }

    private static IEnumerable<PhoneChecklist> Describe(Checklist checklist) =>
        checklist.Versions.Select(version => new PhoneChecklist(
            version.Id, checklist.Id, checklist.Name, version.Number,
            version.Items.OrderBy(i => i.Position).Select(i => new PhoneItem(
                i.Id, i.Prompt, i.Kind, i.Required, i.Minimum, i.Maximum, i.Unit, i.PhotoOnFailure, i.Critical))));
}
