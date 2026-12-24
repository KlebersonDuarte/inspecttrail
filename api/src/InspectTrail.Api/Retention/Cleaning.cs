using InspectTrail.Api.Assignments;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Retention;

/// <summary>An inspection with all of its corrections.</summary>
public sealed record ExpiredGroup(Guid Root, Guid[] Inspections, bool Unreviewed, bool Correcting, bool TicketUnsent)
{
    public bool IsBusy => Unreviewed || Correcting || TicketUnsent;
}

public sealed class Cleaning(InspectTrailDb db, EvidenceStorage storage, TimeProvider time, DateTimeOffset cutoff)
{
    public async Task<int> RunAsync(bool confirmed, TextWriter output)
    {
        var groups = await FindAsync();
        var free = groups.Where(group => !group.IsBusy).ToList();
        await output.WriteLineAsync(
            $"{groups.Sum(g => g.Inspections.Length)} inspections arrived before {cutoff:yyyy-MM-dd HH:mm} UTC.");
        await ReportAsync("wait for a review", group => group.Unreviewed);
        await ReportAsync("have an open correction", group => group.Correcting);
        await ReportAsync("have a ticket that did not reach SupportFlow", group => group.TicketUnsent);
        if (!confirmed)
        {
            await output.WriteLineAsync(
                $"{free.Sum(g => g.Inspections.Length)} would be deleted. Nothing was deleted: add --confirm.");
            return 0;
        }

        var deleted = 0;
        foreach (var group in free) deleted += await DeleteAsync(group.Root);
        await DeleteOldAssignmentsAsync();
        var accounts = await DeleteUnusedAccountsAsync();
        await output.WriteLineAsync($"{deleted} inspections deleted.");
        foreach (var uid in accounts)
            await output.WriteLineAsync($"Account {uid} deleted here. Delete it in Firebase too.");

        var pending = await DeleteFilesAsync();
        if (pending == 0) return 0;
        await output.WriteLineAsync($"The files of {pending} inspections could not be deleted. Run the command again.");
        return 1;

        async Task ReportAsync(string reason, Func<ExpiredGroup, bool> matches)
        {
            foreach (var group in groups.Where(matches))
                await output.WriteLineAsync($"Kept {string.Join(", ", group.Inspections)}: they {reason}.");
        }
    }

    private Task<List<ExpiredGroup>> FindAsync(Guid? root = null) => db.Database.SqlQuery<ExpiredGroup>($"""
        WITH RECURSIVE family AS (
          SELECT id, id AS root FROM inspections WHERE correction_of IS NULL
          UNION ALL
          SELECT i.id, f.root FROM inspections i JOIN family f ON i.correction_of = f.id)
        SELECT f.root, array_agg(i.id ORDER BY i.received_at) AS inspections,
          bool_or(i.status = 'submitted' AND NOT EXISTS (
            SELECT FROM reviews r WHERE r.inspection_id = i.id)) AS unreviewed,
          bool_or(EXISTS (
            SELECT FROM assignments a WHERE a.correction_of = i.id AND a.status = 'open')) AS correcting,
          bool_or(EXISTS (
            SELECT FROM failure_tickets t WHERE t.inspection_id = i.id AND t.state <> 'opened')) AS ticket_unsent
        FROM family f JOIN inspections i ON i.id = f.id
        WHERE {root}::uuid IS NULL OR f.root = {root}
        GROUP BY f.root HAVING max(i.received_at) < {cutoff}
        ORDER BY min(i.received_at)
        """).ToListAsync();

    private async Task<int> DeleteAsync(Guid root)
    {
        await using var transaction = await db.Database.BeginTransactionAsync();
        await db.Database.ExecuteSqlAsync($"""
            WITH RECURSIVE family AS (
              SELECT id FROM inspections WHERE id = {root}
              UNION ALL
              SELECT i.id FROM inspections i JOIN family f ON i.correction_of = f.id)
            SELECT FROM inspections WHERE id IN (SELECT id FROM family) ORDER BY id FOR UPDATE
            """);
        // Something can have arrived or changed since the list was made.
        if ((await FindAsync(root)).SingleOrDefault() is not { IsBusy: false } group) return 0;

        var ids = group.Inspections;
        var assignments = await db.Assignments
            .Where(a => ids.Contains(a.CorrectionOf!.Value) ||
                        db.Inspections.Any(i => ids.Contains(i.Id) && i.AssignmentId == a.Id))
            .Select(a => a.Id).ToListAsync();
        await db.Database.ExecuteSqlAsync($"""
            SET LOCAL inspecttrail.retention = 'on';
            INSERT INTO deletions (inspection_id, deleted_at) SELECT unnest({ids}), {time.GetUtcNow()}
              ON CONFLICT (inspection_id) DO UPDATE SET deleted_at = excluded.deleted_at, files_deleted_at = NULL;
            DELETE FROM inspection_answers WHERE inspection_id = ANY ({ids});
            DELETE FROM inspection_flags WHERE inspection_id = ANY ({ids});
            DELETE FROM evidence_files WHERE inspection_id = ANY ({ids});
            DELETE FROM reviews WHERE inspection_id = ANY ({ids});
            DELETE FROM failure_tickets WHERE inspection_id = ANY ({ids});
            UPDATE assignments SET correction_of = NULL WHERE correction_of = ANY ({ids});
            DELETE FROM inspections WHERE id = ANY ({ids});
            """);
        await db.Assignments
            .Where(a => assignments.Contains(a.Id) && a.Status != AssignmentStatus.Open &&
                        !db.Inspections.Any(i => i.AssignmentId == a.Id))
            .ExecuteDeleteAsync();
        await transaction.CommitAsync();
        return ids.Length;
    }

    private Task DeleteOldAssignmentsAsync()
    {
        var day = DateOnly.FromDateTime(cutoff.UtcDateTime);
        return db.Assignments
            .Where(a => a.Status != AssignmentStatus.Open && a.CorrectionOf == null && a.DueOn < day &&
                        !db.Inspections.Any(i => i.AssignmentId == a.Id))
            .ExecuteDeleteAsync();
    }

    /// <summary>A blocked phone of an active technician stays, or it could register again as a new one.</summary>
    private async Task<List<string>> DeleteUnusedAccountsAsync()
    {
        await using var transaction = await db.Database.BeginTransactionAsync();
        var unused = db.Users.Where(u => !u.Active &&
            !db.Inspections.Any(i => i.TechnicianId == u.Id) &&
            !db.Assignments.Any(a => a.TechnicianId == u.Id) &&
            !db.Reviews.Any(r => r.SupervisorId == u.Id));
        var accounts = await unused.Select(u => new { u.Id, u.FirebaseUid }).ToListAsync();
        var ids = accounts.Select(a => a.Id).ToArray();
        await db.Database.ExecuteSqlAsync($"""
            SET LOCAL inspecttrail.retention = 'on';
            DELETE FROM notified_phones WHERE technician_id = ANY ({ids});
            DELETE FROM devices WHERE technician_id = ANY ({ids});
            DELETE FROM users WHERE id = ANY ({ids});
            """);
        await transaction.CommitAsync();
        return [.. accounts.Select(a => a.FirebaseUid)];
    }

    private async Task<int> DeleteFilesAsync()
    {
        var pending = await db.Deletions.Where(d => d.FilesDeletedAt == null).ToListAsync();
        var failed = 0;
        foreach (var deletion in pending)
        {
            try
            {
                // One that never finished arriving can come back from the phone, with the same files.
                if (!await db.Inspections.AnyAsync(i => i.Id == deletion.InspectionId))
                    await storage.DeleteAllAsync(deletion.InspectionId, CancellationToken.None);
                deletion.FilesDeletedAt = time.GetUtcNow();
                await db.SaveChangesAsync();
            }
            catch (StorageUnavailableException)
            {
                failed++;
            }
        }

        return failed;
    }
}
