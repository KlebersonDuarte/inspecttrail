using InspectTrail.Api.Access;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Data;

public sealed class InspectTrailDb(DbContextOptions<InspectTrailDb> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<User>(user =>
        {
            user.HasIndex(u => u.FirebaseUid).IsUnique();
            user.Property(u => u.FirebaseUid).HasMaxLength(128);
            user.Property(u => u.DisplayName).HasMaxLength(100);
            user.Property(u => u.Role).HasMaxLength(20).HasConversion(
                role => role.ToString().ToLowerInvariant(),
                text => Enum.Parse<UserRole>(text, ignoreCase: true));
            user.ToTable(table => table.HasCheckConstraint("ck_users_role", "role IN ('technician', 'supervisor')"));
        });
    }
}
