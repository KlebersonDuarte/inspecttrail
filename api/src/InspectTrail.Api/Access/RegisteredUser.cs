using System.Security.Claims;
using InspectTrail.Api.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Authorization.Policy;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Access;

public sealed class CurrentUser
{
    private User? user;

    public User User
    {
        get => user ?? throw new InvalidOperationException("The endpoint does not require a registered user.");
        internal set => user = value;
    }
}

public sealed record RegisteredUserRequirement(UserRole? Role = null) : IAuthorizationRequirement;

public sealed class RegisteredUserHandler(InspectTrailDb db, CurrentUser currentUser)
    : AuthorizationHandler<RegisteredUserRequirement>
{
    protected override async Task HandleRequirementAsync(
        AuthorizationHandlerContext context, RegisteredUserRequirement requirement)
    {
        if (context.User.FindFirstValue(ClaimTypes.NameIdentifier) is not { } uid) return;

        var user = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.FirebaseUid == uid);
        var refusal = user switch
        {
            null => "user_not_registered",
            { Active: false } => "user_inactive",
            _ when requirement.Role is { } role && role != user.Role => "role_not_allowed",
            _ => null
        };

        if (refusal is not null)
        {
            context.Fail(new AuthorizationFailureReason(this, refusal));
            return;
        }

        currentUser.User = user!;
        context.Succeed(requirement);
    }
}

public sealed class AccessResultHandler : IAuthorizationMiddlewareResultHandler
{
    private static readonly Dictionary<string, string> Details = new()
    {
        ["user_not_registered"] = "This account is not registered in InspectTrail.",
        ["user_inactive"] = "This account was deactivated.",
        ["role_not_allowed"] = "Your role does not allow this action."
    };

    private readonly AuthorizationMiddlewareResultHandler standard = new();

    public Task HandleAsync(RequestDelegate next, HttpContext context, AuthorizationPolicy policy,
        PolicyAuthorizationResult authorizeResult)
    {
        var code = authorizeResult.AuthorizationFailure?.FailureReasons.FirstOrDefault()?.Message;
        return authorizeResult.Forbidden && code is not null
            ? Problems.WriteAsync(context, StatusCodes.Status403Forbidden, code, Details[code])
            : standard.HandleAsync(next, context, policy, authorizeResult);
    }
}
