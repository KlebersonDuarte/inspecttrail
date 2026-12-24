using System.Net;
using System.Security.Cryptography;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Tickets;

/// <summary>Opens the tickets that wait, one at a time, also when the API runs more than once.</summary>
public sealed class TicketDesk(
    InspectTrailDb db, SupportFlowClient supportFlow, EvidenceStorage storage, TimeProvider time,
    ILogger<TicketDesk> logger)
{
    private const long Lock = 0x5449434B;
    private const int MaximumPhotos = 3;
    private const int MaximumPhotoBytes = 5_000_000;
    private static readonly TimeSpan StatusIsFresh = TimeSpan.FromMinutes(5);
    private static readonly TimeSpan WaitForSetup = TimeSpan.FromMinutes(5);
    private static readonly TimeSpan[] Waits =
    [
        TimeSpan.FromSeconds(15), TimeSpan.FromSeconds(30), TimeSpan.FromMinutes(1), TimeSpan.FromMinutes(2),
        TimeSpan.FromMinutes(5), TimeSpan.FromMinutes(10)
    ];

    /// <summary>Returns whether there may be more to do right now.</summary>
    public async Task<bool> WorkAsync(CancellationToken cancellation)
    {
        await db.Database.OpenConnectionAsync(cancellation);
        try
        {
            if (!await db.Database.SqlQuery<bool>($"SELECT pg_try_advisory_lock({Lock}) AS \"Value\"")
                    .SingleAsync(cancellation))
                return false;
            try
            {
                return await FindNextAsync(cancellation) is { } ticket
                    ? await ProcessAsync(ticket, cancellation)
                    : await RefreshAsync(cancellation);
            }
            finally
            {
                await db.Database.ExecuteSqlAsync($"SELECT pg_advisory_unlock({Lock})", CancellationToken.None);
            }
        }
        finally
        {
            await db.Database.CloseConnectionAsync();
        }
    }

    /// <summary>
    /// An earlier failure of the same item goes first, because its ticket may exist without an answer yet.
    /// </summary>
    private Task<FailureTicket?> FindNextAsync(CancellationToken cancellation)
    {
        var now = time.GetUtcNow();
        return db.FailureTickets
            .Where(t => t.State == TicketState.Waiting && t.NextAttemptAt <= now)
            .Where(t => !db.FailureTickets.Any(earlier =>
                earlier.EquipmentId == t.EquipmentId && earlier.ItemKey == t.ItemKey && earlier.Id != t.Id
                && (earlier.CreatedAt < t.CreatedAt
                    || earlier.CreatedAt == t.CreatedAt && earlier.Id.CompareTo(t.Id) < 0)
                && (earlier.State == TicketState.Waiting
                    || earlier.State == TicketState.Attention && earlier.Content != null)))
            .OrderBy(t => t.NextAttemptAt).ThenBy(t => t.CreatedAt)
            .FirstOrDefaultAsync(cancellation);
    }

    private async Task<bool> ProcessAsync(FailureTicket ticket, CancellationToken cancellation)
    {
        try
        {
            if (ticket.Content is null && await PrepareAsync(ticket, cancellation)) return true;
            Accept(ticket, await OpenAsync(ticket, cancellation));
            await db.SaveChangesAsync(cancellation);
            logger.LogInformation("Ticket {Protocol} opened for inspection {Inspection}",
                ticket.Protocol, ticket.InspectionId);
            return true;
        }
        catch (Exception e) when (e is SupportFlowUnavailableException or StorageUnavailableException)
        {
            var wait = Waits[Math.Min(ticket.Attempts, Waits.Length - 1)];
            await PostponeAsync(ticket, e is StorageUnavailableException ? "storage_unavailable" : "unavailable", wait,
                cancellation);
            return false;
        }
        catch (SupportFlowRefusedException e) when (IsSetup(e))
        {
            var problem = e.Code == "INVALID_CATEGORY" ? "category_missing" : "sign_in_refused";
            if (e.Code == "INVALID_CATEGORY") ticket.Content = null;
            await PostponeAsync(ticket, problem, WaitForSetup, cancellation);
            return false;
        }
        catch (SupportFlowRefusedException e)
        {
            logger.LogWarning("SupportFlow refused ticket {Ticket}: {Status} {Code}", ticket.Id, (int)e.Status, e.Code);
            ticket.Content = null;
            ticket.State = TicketState.Attention;
            ticket.Problem = "refused";
            ticket.Attempts++;
            await db.SaveChangesAsync(cancellation);
            return true;
        }
    }

    /// <summary>Wrong settings stop every ticket, so they all wait and go on alone after the correction.</summary>
    private static bool IsSetup(SupportFlowRefusedException e) =>
        e.Code is SupportFlowClient.SignInRefused or "INVALID_CATEGORY"
        || e.Status is HttpStatusCode.Unauthorized or HttpStatusCode.Forbidden or HttpStatusCode.NotFound;

    private async Task PostponeAsync(
        FailureTicket ticket, string problem, TimeSpan wait, CancellationToken cancellation)
    {
        logger.LogWarning("Ticket {Ticket} waits {Wait}: {Problem}", ticket.Id, wait, problem);
        ticket.Problem = problem;
        ticket.Attempts++;
        ticket.NextAttemptAt = time.GetUtcNow() + wait;
        await db.SaveChangesAsync(cancellation);
    }

    /// <summary>Returns whether the failure already has an active ticket. Otherwise saves what will be sent.</summary>
    private async Task<bool> PrepareAsync(FailureTicket ticket, CancellationToken cancellation)
    {
        var earlier = await db.FailureTickets.AsNoTracking()
            .Where(t => t.EquipmentId == ticket.EquipmentId && t.ItemKey == ticket.ItemKey && t.Protocol != null)
            .OrderByDescending(t => t.CreatedAt).Select(t => t.Protocol).FirstOrDefaultAsync(cancellation);
        if (earlier is not null && await FindSameAsync(earlier, ticket, cancellation) is { } known)
        {
            await KeepStatusAsync(ticket, known.Protocol, known.Status, cancellation);
            if (known.IsActive)
            {
                Accept(ticket, known);
                await db.SaveChangesAsync(cancellation);
                return true;
            }
        }

        var category = await supportFlow.FindCategoryAsync(cancellation)
                       ?? throw new SupportFlowRefusedException(HttpStatusCode.UnprocessableEntity, "INVALID_CATEGORY");
        var inspection = await db.Inspections.AsNoTracking().AsSplitQuery()
            .Include(i => i.Answers.Where(a => a.ItemId == ticket.ItemId))
            .Include(i => i.Files.Where(f => f.ItemId == ticket.ItemId && f.Kind == FileKind.Photo))
            .SingleAsync(i => i.Id == ticket.InspectionId, cancellation);
        var item = await db.Set<ChecklistItem>().AsNoTracking().SingleAsync(i => i.Id == ticket.ItemId, cancellation);
        var code = await db.Equipment.Where(e => e.Id == ticket.EquipmentId).Select(e => e.Code)
            .SingleAsync(cancellation);

        var photos = new List<Guid>();
        foreach (var file in inspection.Files.Where(f => f.Size <= MaximumPhotoBytes).OrderBy(f => f.Id))
            if (photos.Count < MaximumPhotos && await ReadAsync(file, cancellation) is not null)
                photos.Add(file.Id);

        ticket.Content = Describe([.. photos]);
        await db.SaveChangesAsync(cancellation);
        return false;

        TicketContent Describe(Guid[] attached) => new(
            category, TicketText.Title(code, item),
            TicketText.Description(inspection, code, item, inspection.Answers.Single(), earlier,
                inspection.Files.Count, attached.Length),
            attached);
    }

    private async Task<RemoteTicket> OpenAsync(FailureTicket ticket, CancellationToken cancellation)
    {
        var content = ticket.Content!;
        var files = await db.Set<EvidenceFile>().AsNoTracking()
            .Where(f => f.InspectionId == ticket.InspectionId && content.PhotoIds.Contains(f.Id))
            .ToListAsync(cancellation);
        var photos = new List<TicketPhoto>();
        foreach (var file in content.PhotoIds.Select(id => files.Single(f => f.Id == id)))
        {
            if (await ReadAsync(file, cancellation) is not { } bytes)
            {
                logger.LogWarning("A photo of ticket {Ticket} was lost before it opened", ticket.Id);
                return await OpenWithoutPhotosAsync(ticket, content, cancellation);
            }

            photos.Add(new TicketPhoto($"foto-{photos.Count + 1}.jpg", file.Type, bytes));
        }

        try
        {
            return await supportFlow.OpenAsync(ticket.Id, content, photos, cancellation);
        }
        catch (SupportFlowRefusedException e) when (photos.Count > 0 && IsAboutFiles(e))
        {
            logger.LogWarning("SupportFlow refused the photos of ticket {Ticket}: {Code}", ticket.Id, e.Code);
            return await OpenWithoutPhotosAsync(ticket, content, cancellation);
        }
    }

    private async Task<RemoteTicket> OpenWithoutPhotosAsync(
        FailureTicket ticket, TicketContent content, CancellationToken cancellation)
    {
        ticket.Content = content with
        {
            PhotoIds = [],
            Description = $"{content.Description[..Math.Min(content.Description.Length, 3900)]}\n" +
                          "As fotos não puderam ser anexadas. Elas estão no InspectTrail."
        };
        await db.SaveChangesAsync(cancellation);
        return await supportFlow.OpenAsync(ticket.Id, ticket.Content, [], cancellation);
    }

    /// <summary>
    /// SupportFlow numbers its tickets again after returning to an older database, so the title is compared too.
    /// </summary>
    private async Task<RemoteTicket?> FindSameAsync(
        string protocol, FailureTicket ticket, CancellationToken cancellation)
    {
        var sent = await SameTicket(ticket, protocol).AsNoTracking().Where(t => t.Content != null)
            .Select(t => t.Content).FirstOrDefaultAsync(cancellation);
        var remote = await supportFlow.FindAsync(protocol, cancellation);
        return sent is null || remote?.Title.Trim() == sent.Title.Trim() ? remote : null;
    }

    private IQueryable<FailureTicket> SameTicket(FailureTicket ticket, string protocol) => db.FailureTickets
        .Where(t => t.Protocol == protocol && t.EquipmentId == ticket.EquipmentId && t.ItemKey == ticket.ItemKey);

    private static bool IsAboutFiles(SupportFlowRefusedException e) =>
        e.Status is HttpStatusCode.RequestEntityTooLarge or HttpStatusCode.UnsupportedMediaType
        || e.Status == HttpStatusCode.UnprocessableEntity && e.Code != "INVALID_CATEGORY";

    private async Task<byte[]?> ReadAsync(EvidenceFile file, CancellationToken cancellation)
    {
        var bytes = await storage.ReadAsync(file.InspectionId, file.Id, cancellation);
        return bytes is not null && SHA256.HashData(bytes).AsSpan().SequenceEqual(file.Sha256) ? bytes : null;
    }

    private void Accept(FailureTicket ticket, RemoteTicket remote)
    {
        ticket.State = TicketState.Opened;
        ticket.Problem = null;
        ticket.Protocol = remote.Protocol;
        ticket.RemoteStatus = remote.Status;
        ticket.CheckedAt = time.GetUtcNow();
    }

    /// <summary>What the panel shows about a ticket that is still being solved.</summary>
    private async Task<bool> RefreshAsync(CancellationToken cancellation)
    {
        var old = time.GetUtcNow() - StatusIsFresh;
        var known = await db.FailureTickets.AsNoTracking()
            .Where(t => t.State == TicketState.Opened && t.CheckedAt < old
                        && (t.RemoteStatus == "Open" || t.RemoteStatus == "InProgress" || t.RemoteStatus == "Resolved"))
            .OrderBy(t => t.CheckedAt).FirstOrDefaultAsync(cancellation);
        if (known is null) return false;
        try
        {
            var remote = await FindSameAsync(known.Protocol!, known, cancellation);
            await KeepStatusAsync(known, known.Protocol!, remote?.Status ?? RemoteTicket.Gone, cancellation);
            return true;
        }
        catch (Exception e) when (e is SupportFlowUnavailableException or SupportFlowRefusedException)
        {
            logger.LogWarning("The status of {Protocol} was not read: {Reason}", known.Protocol, e.Message);
            await KeepStatusAsync(known, known.Protocol!, known.RemoteStatus!, cancellation);
            return false;
        }
    }

    private Task KeepStatusAsync(
        FailureTicket ticket, string protocol, string status, CancellationToken cancellation)
    {
        var now = time.GetUtcNow();
        return SameTicket(ticket, protocol).ExecuteUpdateAsync(set => set
            .SetProperty(t => t.RemoteStatus, status).SetProperty(t => t.CheckedAt, now), cancellation);
    }
}

public sealed class TicketWorker(IServiceScopeFactory scopes, ILogger<TicketWorker> logger) : BackgroundService
{
    private static readonly TimeSpan Pause = TimeSpan.FromSeconds(5);

    protected override async Task ExecuteAsync(CancellationToken stopping)
    {
        while (!stopping.IsCancellationRequested)
        {
            var more = false;
            try
            {
                await using var scope = scopes.CreateAsyncScope();
                more = await scope.ServiceProvider.GetRequiredService<TicketDesk>().WorkAsync(stopping);
            }
            catch (Exception e) when (!stopping.IsCancellationRequested)
            {
                logger.LogError(e, "The tickets could not be processed.");
            }

            if (!more) await Task.Delay(Pause, stopping).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing);
        }
    }
}
