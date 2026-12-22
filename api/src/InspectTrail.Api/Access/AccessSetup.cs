using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authorization;

namespace InspectTrail.Api.Access;

public static class AccessSetup
{
    public const string Supervisor = nameof(UserRole.Supervisor);
    public const string Technician = nameof(UserRole.Technician);

    public static IServiceCollection AddAccess(this IServiceCollection services, FirebaseSettings firebase)
    {
        services.AddSingleton(firebase);
        services.AddSingleton(_ => FirebaseTokenVerifier.Connect(firebase));
        services.AddSingleton<ITokenVerifier, FirebaseTokenVerifier>();
        services.AddScoped<CurrentUser>();
        services.AddScoped<IAuthorizationHandler, RegisteredUserHandler>();
        services.AddSingleton<IAuthorizationMiddlewareResultHandler, AccessResultHandler>();

        services.AddAuthentication(FirebaseAuthenticationHandler.SchemeName)
            .AddScheme<AuthenticationSchemeOptions, FirebaseAuthenticationHandler>(
                FirebaseAuthenticationHandler.SchemeName, null);

        var anyRole = Policy(new RegisteredUserRequirement());
        services.AddAuthorizationBuilder()
            .SetDefaultPolicy(anyRole)
            .SetFallbackPolicy(anyRole)
            .AddPolicy(Supervisor, Policy(new RegisteredUserRequirement(UserRole.Supervisor)))
            .AddPolicy(Technician, Policy(new RegisteredUserRequirement(UserRole.Technician)));
        return services;
    }

    private static AuthorizationPolicy Policy(RegisteredUserRequirement requirement) =>
        new AuthorizationPolicyBuilder().RequireAuthenticatedUser().AddRequirements(requirement).Build();
}
