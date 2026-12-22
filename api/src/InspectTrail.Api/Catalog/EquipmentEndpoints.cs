using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Catalog;

public sealed record EquipmentInput(string? Name, Guid? SiteId, Guid? ChecklistId, bool? Active);

public static class EquipmentEndpoints
{
    public static void MapEquipment(this IEndpointRouteBuilder api)
    {
        var equipment = api.MapGroup("/equipment").RequireAuthorization(AccessSetup.Supervisor);
        equipment.MapGet("/", ListAsync);
        equipment.MapPost("/", CreateAsync);
        equipment.MapPatch("/{id:guid}", UpdateAsync);
        equipment.MapGet("/{id:guid}/label", LabelAsync);
    }

    private static Task<List<Equipment>> ListAsync(InspectTrailDb db, CancellationToken cancellation) =>
        db.Equipment.AsNoTracking().OrderBy(e => e.Code).ToListAsync(cancellation);

    private static async Task<IResult> CreateAsync(
        EquipmentInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        var validation = new Validation()
            .Text(input.Name, "name", 100)
            .Require(input.SiteId is not null, "siteId", "Choose a site.")
            .Require(input.ChecklistId is not null, "checklistId", "Choose a checklist.");
        await CheckReferencesAsync(validation, input, db, cancellation);
        if (validation.Problem is { } problem) return problem;

        var equipment = new Equipment
        {
            Id = Guid.CreateVersion7(),
            Name = input.Name!.Trim(),
            SiteId = input.SiteId!.Value,
            ChecklistId = input.ChecklistId!.Value,
            Active = input.Active ?? true
        };
        db.Equipment.Add(equipment);
        await db.SaveChangesAsync(cancellation);
        return Results.Created((string?)null, equipment);
    }

    private static async Task<IResult> UpdateAsync(
        Guid id, EquipmentInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        var validation = new Validation().OptionalText(input.Name, "name", 100);
        await CheckReferencesAsync(validation, input, db, cancellation);
        if (validation.Problem is { } problem) return problem;
        if (await db.Equipment.FindAsync([id], cancellation) is not { } equipment) return Problems.NotFound();

        equipment.Name = input.Name?.Trim() ?? equipment.Name;
        equipment.SiteId = input.SiteId ?? equipment.SiteId;
        equipment.ChecklistId = input.ChecklistId ?? equipment.ChecklistId;
        equipment.Active = input.Active ?? equipment.Active;
        await db.SaveChangesAsync(cancellation);
        return Results.Ok(equipment);
    }

    private static async Task<IResult> LabelAsync(Guid id, InspectTrailDb db, CancellationToken cancellation)
    {
        var label = await db.Equipment.Where(e => e.Id == id)
            .Join(db.Sites, e => e.SiteId, s => s.Id, (e, s) => new { e.Code, e.Name, Site = s.Name })
            .SingleOrDefaultAsync(cancellation);
        return label is null
            ? Problems.NotFound()
            : Results.Text(EquipmentLabel.Draw(label.Code, label.Name, label.Site), "image/svg+xml");
    }

    private static async Task CheckReferencesAsync(
        Validation validation, EquipmentInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        if (input.SiteId is { } siteId)
            validation.Require(await db.Sites.AnyAsync(s => s.Id == siteId, cancellation), "siteId",
                "This site does not exist.");
        if (input.ChecklistId is { } checklistId)
            validation.Require(await db.Checklists.AnyAsync(c => c.Id == checklistId, cancellation), "checklistId",
                "This checklist does not exist.");
    }
}
