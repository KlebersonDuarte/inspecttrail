using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Access;

public sealed record Profile(Guid Id, string DisplayName, UserRole Role);
public sealed record UserSummary(Guid Id, string DisplayName, UserRole Role, bool Active);

public static class UserEndpoints
{
    public static void MapUsers(this IEndpointRouteBuilder api)
    {
        api.MapGet("/me", (CurrentUser current) =>
            new Profile(current.User.Id, current.User.DisplayName, current.User.Role));

        api.MapGet("/users", (InspectTrailDb db, CancellationToken cancellation) =>
                db.Users.OrderBy(u => u.DisplayName).ThenBy(u => u.Id)
                    .Select(u => new UserSummary(u.Id, u.DisplayName, u.Role, u.Active))
                    .ToListAsync(cancellation))
            .RequireAuthorization(AccessSetup.Supervisor);
    }
}
