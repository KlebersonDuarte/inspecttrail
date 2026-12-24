using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Access;

/// <summary>The account itself, with its password, is created in Firebase. This gives it a role here.</summary>
public static class AccountCommand
{
    private const int MaximumUid = 128;
    private const int MaximumName = 100;

    public static bool Matches(string[] args) => args is ["add-user" or "deactivate-user" or "activate-user", ..];

    public static async Task<int> RunAsync(string connection, string[] args, TextWriter output)
    {
        var options = new DbContextOptionsBuilder<InspectTrailDb>();
        options.UseInspectTrail(connection);
        await using var db = new InspectTrailDb(options.Options);
        var problem = args switch
        {
            ["add-user", var uid, var role, var name] => await AddAsync(db, uid.Trim(), role, name.Trim()),
            ["deactivate-user", var uid] => await ChangeAsync(db, uid.Trim(), active: false),
            ["activate-user", var uid] => await ChangeAsync(db, uid.Trim(), active: true),
            _ => "Use: add-user <firebase uid> <technician|supervisor> <name>, " +
                 "deactivate-user <firebase uid> or activate-user <firebase uid>."
        };
        await output.WriteLineAsync(problem ?? "Done.");
        return problem is null ? 0 : 1;
    }

    private static async Task<string?> AddAsync(InspectTrailDb db, string uid, string roleName, string name)
    {
        if (uid.Length is 0 or > MaximumUid) return "The Firebase identifier is not valid.";
        if (name.Length is 0 or > MaximumName) return $"Write a name with at most {MaximumName} characters.";
        UserRole? role = roleName switch
        {
            "technician" => UserRole.Technician,
            "supervisor" => UserRole.Supervisor,
            _ => null
        };
        if (role is null) return "The role is technician or supervisor.";
        if (await db.Users.AnyAsync(u => u.FirebaseUid == uid)) return "This account is already registered.";

        db.Users.Add(new User { Id = Guid.CreateVersion7(), FirebaseUid = uid, DisplayName = name, Role = role.Value });
        await db.SaveChangesAsync();
        return null;
    }

    private static async Task<string?> ChangeAsync(InspectTrailDb db, string uid, bool active) =>
        await db.Users.Where(u => u.FirebaseUid == uid)
            .ExecuteUpdateAsync(set => set.SetProperty(u => u.Active, active)) == 0
            ? "This account is not registered."
            : null;
}
