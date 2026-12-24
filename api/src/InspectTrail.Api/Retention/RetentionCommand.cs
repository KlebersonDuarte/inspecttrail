using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Retention;

public static class RetentionCommand
{
    public const string Name = "delete-expired";

    /// <summary>Longer than anything that a phone still shows or that a correction still needs.</summary>
    public const int MinimumDays = 30;

    public static async Task<int> RunAsync(
        IConfiguration configuration, bool confirmed, TextWriter output, TimeProvider time)
    {
        if (!int.TryParse(configuration["Retention:Days"], out var days) || days < MinimumDays)
        {
            await output.WriteLineAsync($"Set Retention__Days to {MinimumDays} days or more. Nothing was deleted.");
            return 1;
        }

        var options = new DbContextOptionsBuilder<InspectTrailDb>();
        options.UseInspectTrail(configuration.RequireConnection());
        await using var db = new InspectTrailDb(options.Options);
        var storage = EvidenceStorage.Connect(configuration.GetConnectionString("Storage"));
        var cleaning = new Cleaning(db, storage, time, time.GetUtcNow().AddDays(-days));
        return await cleaning.RunAsync(confirmed, output);
    }
}
