using System.Security.Cryptography;
using System.Text;
using FirebaseAdmin.Auth;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Access;

public static class DemoUsers
{
    private sealed record DemoUser(string Name, UserRole? Role)
    {
        public string Uid => $"demo-{Name.ToLowerInvariant()}";

        // The same in every new database, so that a phone still finds the work it kept.
        public Guid Id => new(SHA256.HashData(Encoding.UTF8.GetBytes(Uid)).AsSpan(0, 16));

        public string Email => $"{Name.ToLowerInvariant()}@demo.test";
    }

    private static readonly DemoUser[] All =
    [
        new("Ana", UserRole.Technician),
        new("Bruno", UserRole.Technician),
        new("Davi", UserRole.Technician),
        new("Carla", UserRole.Supervisor),
        new("Guest", null)
    ];

    public static async Task CreateAsync(IServiceProvider services, string password)
    {
        await using var scope = services.CreateAsyncScope();
        var firebase = scope.ServiceProvider.GetRequiredService<FirebaseAuth>();
        var db = scope.ServiceProvider.GetRequiredService<InspectTrailDb>();

        foreach (var demo in All)
        {
            await CreateAccountAsync(firebase, demo, password);
            if (demo.Role is not { } role || await db.Users.AnyAsync(u => u.FirebaseUid == demo.Uid)) continue;
            db.Users.Add(new User
            {
                Id = demo.Id,
                FirebaseUid = demo.Uid,
                DisplayName = $"{demo.Name} Demo",
                Role = role
            });
        }

        await db.SaveChangesAsync();
    }

    private static async Task CreateAccountAsync(FirebaseAuth firebase, DemoUser demo, string password)
    {
        var account = new UserRecordArgs { Uid = demo.Uid, Email = demo.Email, Password = password };
        try
        {
            await firebase.CreateUserAsync(account);
        }
        catch (FirebaseAuthException e) when (e.AuthErrorCode is AuthErrorCode.UidAlreadyExists
                                                  or AuthErrorCode.EmailAlreadyExists)
        {
            await firebase.UpdateUserAsync(account);
        }
    }
}
