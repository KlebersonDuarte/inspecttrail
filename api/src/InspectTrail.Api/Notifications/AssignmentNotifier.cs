using System.Globalization;
using System.Threading.Channels;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Notifications;

/// <summary>
/// A lost notification is only a delay, because the phone updates its list anyway. So the line stays in memory.
/// </summary>
public sealed class AssignmentNotifier(bool enabled)
{
    private readonly Channel<Guid> waiting = Channel.CreateBounded<Guid>(
        new BoundedChannelOptions(1000) { FullMode = BoundedChannelFullMode.DropOldest });

    public void Tell(Guid assignmentId)
    {
        if (enabled) waiting.Writer.TryWrite(assignmentId);
    }

    public IAsyncEnumerable<Guid> ReadAsync(CancellationToken cancellation) =>
        waiting.Reader.ReadAllAsync(cancellation);
}

public sealed class NotificationWorker(
    AssignmentNotifier notifier, IPushSender sender, IServiceScopeFactory scopes, ILogger<NotificationWorker> logger)
    : BackgroundService
{
    private const int MaximumPhones = 10;
    private static readonly TimeSpan UsefulFor = TimeSpan.FromDays(2);
    private static readonly TimeSpan MaximumWait = TimeSpan.FromSeconds(30);

    protected override async Task ExecuteAsync(CancellationToken stopping)
    {
        await foreach (var assignmentId in notifier.ReadAsync(stopping))
        {
            using var limit = CancellationTokenSource.CreateLinkedTokenSource(stopping);
            limit.CancelAfter(MaximumWait);
            try
            {
                await NotifyAsync(assignmentId, limit.Token);
            }
            catch (Exception e) when (!stopping.IsCancellationRequested)
            {
                logger.LogWarning("The notification of assignment {Assignment} was given up: {Reason}",
                    assignmentId, e.GetType().Name);
            }
        }
    }

    private async Task NotifyAsync(Guid assignmentId, CancellationToken cancellation)
    {
        await using var scope = scopes.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<InspectTrailDb>();
        var work = await (
            from assignment in db.Assignments
            join equipment in db.Equipment on assignment.EquipmentId equals equipment.Id
            join technician in db.Users on assignment.TechnicianId equals technician.Id
            where assignment.Id == assignmentId && assignment.Status == AssignmentStatus.Open && technician.Active
            select new { assignment.TechnicianId, assignment.DueOn, assignment.CorrectionOf, equipment.Id, equipment.Code })
            .SingleOrDefaultAsync(cancellation);
        if (work is null) return;

        var phones = await db.NotifiedPhones.Where(p => p.TechnicianId == work.TechnicianId)
            .OrderByDescending(p => p.SeenAt).Take(MaximumPhones).Select(p => p.InstallationId)
            .ToListAsync(cancellation);
        if (phones.Count == 0) return;

        // Google keeps only the last notification for a phone without network, so each one tells the total.
        var open = await db.Assignments.CountAsync(
            a => a.TechnicianId == work.TechnicianId && a.Status == AssignmentStatus.Open, cancellation);
        var total = open > 1 ? $". You have {open} open inspections." : "";
        var due = work.DueOn.ToString("MMM d", CultureInfo.InvariantCulture);
        var gone = await sender.SendAsync(phones, new PushMessage(
            work.CorrectionOf is null ? "New inspection for you" : "An inspection needs correction",
            $"{work.Code}, due {due}{total}", assignmentId.ToString(), UsefulFor,
            new Dictionary<string, string>
            {
                ["assignmentId"] = assignmentId.ToString(),
                ["equipmentId"] = work.Id.ToString()
            }), cancellation);
        if (gone.Count > 0)
            await db.NotifiedPhones.Where(p => gone.Contains(p.InstallationId)).ExecuteDeleteAsync(cancellation);
    }
}
