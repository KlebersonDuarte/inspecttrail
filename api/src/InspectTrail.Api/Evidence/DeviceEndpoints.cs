using System.Security.Cryptography;
using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Evidence;

public sealed record DeviceInput(byte[]? PublicKey, string? Model);
public sealed record RegisteredDevice(Guid Id, string KeySha256);
public sealed record DeviceSummary(
    Guid Id, Guid TechnicianId, string TechnicianName, string Model, DateTimeOffset RegisteredAt,
    DateTimeOffset? LastUsedAt, DateTimeOffset? RevokedAt, bool WaitsForAcceptance);

public static class DeviceEndpoints
{
    private const int NewKeysPerDay = 50;

    public static void MapDevices(this IEndpointRouteBuilder api)
    {
        var devices = api.MapGroup("/devices");
        devices.MapPost("/", RegisterAsync).RequireAuthorization(AccessSetup.Technician);
        devices.MapGet("/", (InspectTrailDb db, CancellationToken cancellation) =>
                Describe(db, db.Devices).ToListAsync(cancellation))
            .RequireAuthorization(AccessSetup.Supervisor);
        devices.MapPost("/{id:guid}/revoke", (Guid id, InspectTrailDb db, TimeProvider time, CancellationToken cancellation) =>
            ChangeAsync(id, time.GetUtcNow(), db, cancellation)).RequireAuthorization(AccessSetup.Supervisor);
        devices.MapPost("/{id:guid}/restore", (Guid id, InspectTrailDb db, CancellationToken cancellation) =>
            ChangeAsync(id, null, db, cancellation)).RequireAuthorization(AccessSetup.Supervisor);
    }

    private static async Task<IResult> RegisterAsync(
        DeviceInput input, CurrentUser current, InspectTrailDb db, TimeProvider time, CancellationToken cancellation)
    {
        var validation = new Validation()
            .Require(input.PublicKey is { } key && P256.IsPublicKey(key), "publicKey", "This key is not accepted.")
            .Text(input.Model, "model", 80);
        if (validation.Problem is { } problem) return problem;

        var sha256 = SHA256.HashData(input.PublicKey!);
        if (await FindAsync(sha256, current.User.Id, db, cancellation) is null)
        {
            var now = time.GetUtcNow();
            var known = db.Devices.Where(d => d.TechnicianId == current.User.Id);
            if (await known.CountAsync(d => d.RegisteredAt > now.AddDays(-1), cancellation) >= NewKeysPerDay)
                return Problems.Create(StatusCodes.Status429TooManyRequests, "too_many_devices",
                    "Too many new phones today. Try again tomorrow.");

            // Otherwise a blocked phone would come back just by clearing the data of the app.
            var hasBlockedPhone = await known.AnyAsync(d => d.RevokedAt != null, cancellation);
            db.Devices.Add(new Device
            {
                Id = Guid.CreateVersion7(),
                TechnicianId = current.User.Id,
                PublicKey = input.PublicKey!,
                KeySha256 = sha256,
                Model = input.Model!.Trim(),
                RegisteredAt = now,
                RevokedAt = hasBlockedPhone ? now : null
            });
            try
            {
                await db.SaveChangesAsync(cancellation);
            }
            catch (DbUpdateException e) when (e.InnerException is PostgresException
            {
                SqlState: PostgresErrorCodes.UniqueViolation
            })
            {
                // The same phone registered at the same time.
            }
        }

        var device = (await FindAsync(sha256, current.User.Id, db, cancellation))!;
        return Results.Ok(new RegisteredDevice(device.Id, Convert.ToHexStringLower(sha256)));
    }

    public static Task<Device?> FindAsync(
        byte[] keySha256, Guid technicianId, InspectTrailDb db, CancellationToken cancellation) =>
        db.Devices.AsNoTracking()
            .SingleOrDefaultAsync(d => d.TechnicianId == technicianId && d.KeySha256 == keySha256, cancellation);

    private static async Task<IResult> ChangeAsync(
        Guid id, DateTimeOffset? revokedAt, InspectTrailDb db, CancellationToken cancellation)
    {
        await db.Devices.Where(d => d.Id == id && d.RevokedAt == null == (revokedAt != null))
            .ExecuteUpdateAsync(set => set.SetProperty(d => d.RevokedAt, revokedAt), cancellation);
        return await Describe(db, db.Devices.Where(d => d.Id == id)).SingleOrDefaultAsync(cancellation) is { } device
            ? Results.Ok(device)
            : Problems.NotFound();
    }

    private static IQueryable<DeviceSummary> Describe(InspectTrailDb db, IQueryable<Device> devices) =>
        from device in devices.AsNoTracking()
        join technician in db.Users on device.TechnicianId equals technician.Id
        orderby technician.DisplayName, device.RegisteredAt descending
        select new DeviceSummary(
            device.Id, technician.Id, technician.DisplayName, device.Model, device.RegisteredAt,
            db.Inspections.Where(i => i.DeviceId == device.Id).Max(i => (DateTimeOffset?)i.ReceivedAt),
            device.RevokedAt, device.RevokedAt == device.RegisteredAt);
}
