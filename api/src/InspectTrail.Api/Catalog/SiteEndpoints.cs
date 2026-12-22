using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Catalog;

public sealed record SiteInput(string? Name, string? Address);

public static class SiteEndpoints
{
    public static void MapSites(this IEndpointRouteBuilder api)
    {
        var sites = api.MapGroup("/sites").RequireAuthorization(AccessSetup.Supervisor);
        sites.MapGet("/", ListAsync);
        sites.MapPost("/", CreateAsync);
        sites.MapPatch("/{id:guid}", UpdateAsync);
    }

    private static Task<List<Site>> ListAsync(InspectTrailDb db, CancellationToken cancellation) =>
        db.Sites.AsNoTracking().OrderBy(s => s.Id).ToListAsync(cancellation);

    private static async Task<IResult> CreateAsync(
        SiteInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        if (new Validation().Text(input.Name, "name", 100).Text(input.Address, "address", 200).Problem is { } problem)
            return problem;

        var site = new Site
        {
            Id = Guid.CreateVersion7(),
            Name = input.Name!.Trim(),
            Address = input.Address!.Trim()
        };
        db.Sites.Add(site);
        await db.SaveChangesAsync(cancellation);
        return Results.Created((string?)null, site);
    }

    private static async Task<IResult> UpdateAsync(
        Guid id, SiteInput input, InspectTrailDb db, CancellationToken cancellation)
    {
        if (new Validation().OptionalText(input.Name, "name", 100).OptionalText(input.Address, "address", 200)
                .Problem is { } problem)
            return problem;
        if (await db.Sites.FindAsync([id], cancellation) is not { } site) return Problems.NotFound();

        site.Name = input.Name?.Trim() ?? site.Name;
        site.Address = input.Address?.Trim() ?? site.Address;
        await db.SaveChangesAsync(cancellation);
        return Results.Ok(site);
    }
}
