using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace InspectTrail.Api.Data;

public static class DatabaseSetup
{
    public static DbContextOptionsBuilder UseInspectTrail(this DbContextOptionsBuilder options, string? connection) =>
        options.UseNpgsql(connection).UseSnakeCaseNamingConvention();

    public static string RequireConnection(this IConfiguration configuration) =>
        configuration.GetConnectionString("InspectTrail") is { Length: > 0 } connection
            ? connection
            : throw new InvalidOperationException("Set ConnectionStrings__InspectTrail.");

    public static async Task MigrateAsync(string connection)
    {
        var options = new DbContextOptionsBuilder<InspectTrailDb>();
        options.UseInspectTrail(connection);
        await using var db = new InspectTrailDb(options.Options);
        await db.Database.MigrateAsync();
    }
}

public sealed class DesignTimeDbFactory : IDesignTimeDbContextFactory<InspectTrailDb>
{
    public InspectTrailDb CreateDbContext(string[] args)
    {
        var options = new DbContextOptionsBuilder<InspectTrailDb>();
        options.UseInspectTrail(null);
        return new InspectTrailDb(options.Options);
    }
}
