using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Notifications;

public sealed record NotifiedPhoneInput(string? InstallationId);

public static class NotificationEndpoints
{
    public const int MaximumId = 200;

    public static IServiceCollection AddNotifications(this IServiceCollection services, string? credentialFile)
    {
        var enabled = !string.IsNullOrWhiteSpace(credentialFile);
        services.AddSingleton(new AssignmentNotifier(enabled));
        if (!enabled) return services;
        services.AddSingleton(FirebasePushSender.Connect(credentialFile!));
        services.AddSingleton<IPushSender, FirebasePushSender>();
        services.AddHostedService<NotificationWorker>();
        return services;
    }

    public static void MapNotifications(this IEndpointRouteBuilder api)
    {
        var phone = api.MapGroup("/notifications/phone").RequireAuthorization(AccessSetup.Technician);
        phone.MapPut("/", KeepAsync);
        phone.MapPost("/forget", ForgetAsync);
    }

    /// <summary>The phone changes owner when another person signs in on it.</summary>
    private static async Task<IResult> KeepAsync(
        NotifiedPhoneInput input, CurrentUser current, InspectTrailDb db, TimeProvider time, CancellationToken cancellation)
    {
        if (new Validation().Text(input.InstallationId, "installationId", MaximumId).Problem is { } problem) return problem;
        var installation = input.InstallationId!.Trim();
        var technician = current.User.Id;
        var now = time.GetUtcNow();
        await db.Database.ExecuteSqlAsync($"""
            INSERT INTO notified_phones (installation_id, technician_id, seen_at)
            VALUES ({installation}, {technician}, {now}) ON CONFLICT (installation_id)
            DO UPDATE SET technician_id = excluded.technician_id, seen_at = excluded.seen_at
            """, cancellation);
        return Results.Ok(new { registered = true });
    }

    private static async Task<IResult> ForgetAsync(
        NotifiedPhoneInput input, CurrentUser current, InspectTrailDb db, CancellationToken cancellation)
    {
        if (new Validation().Text(input.InstallationId, "installationId", MaximumId).Problem is { } problem) return problem;
        var installation = input.InstallationId!.Trim();
        await db.NotifiedPhones
            .Where(p => p.InstallationId == installation && p.TechnicianId == current.User.Id)
            .ExecuteDeleteAsync(cancellation);
        return Results.Ok(new { registered = false });
    }
}
