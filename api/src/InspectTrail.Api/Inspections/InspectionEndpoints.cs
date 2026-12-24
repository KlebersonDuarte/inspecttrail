using System.Security.Cryptography;
using System.Text.Json;
using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Tickets;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Inspections;

public sealed record InspectionState(
    Guid Id, InspectionStatus Status, IEnumerable<FlagReason> Flags, IEnumerable<Guid> MissingFiles,
    SignedReceipt? Receipt);

public sealed record InspectionReview(
    ReviewDecision Decision, string? Reason, string SupervisorName, DateTimeOffset DecidedAt);

public sealed record ReceivedInspection(
    Guid Id, Guid EquipmentId, string EquipmentCode, string EquipmentName, string SiteName, Guid TechnicianId,
    string TechnicianName, InspectionResult Result, DateTimeOffset StartedAt, DateTimeOffset FinishedAt,
    DateTimeOffset SubmittedAt, IEnumerable<FlagReason> Flags, Guid? CorrectionOf, InspectionReview? Review);

public sealed record InspectionPage(List<ReceivedInspection> Items, bool HasMore, int ToReview);

/// <summary>What happened after an inspection was returned.</summary>
public sealed record InspectionCorrection(
    Guid AssignmentId, AssignmentStatus Status, string TechnicianName, bool TechnicianInactive, DateOnly DueOn,
    Guid? InspectionId);

/// <summary>The answers are on the server, but some photos did not arrive yet.</summary>
public sealed record ArrivingInspection(
    Guid Id, string EquipmentCode, string EquipmentName, string SiteName, string TechnicianName,
    InspectionResult Result, DateTimeOffset ReceivedAt, int MissingFiles, bool PhoneBlocked,
    bool TechnicianInactive);

public sealed record InspectedItem(
    Guid Id, int Position, string Prompt, ItemKind Kind, decimal? Minimum, decimal? Maximum, string? Unit);

public sealed record InspectionSeal(long Receipt, string DocumentSha256, string? Problem);

public sealed record InspectionDetails(
    ReceivedInspection Summary, JsonElement? Document, IEnumerable<InspectedItem> Items, InspectionSeal Seal,
    InspectionCorrection? Correction, IEnumerable<TicketSummary> Tickets);

public static class InspectionEndpoints
{
    private const string SignatureHeader = "X-Signature";
    private const int MaximumSignature = 200;
    private const int PageSize = 50;
    private const string ToReview = "waiting";
    private static readonly TimeSpan ClockTolerance = TimeSpan.FromMinutes(5);

    public static void MapInspections(this IEndpointRouteBuilder api)
    {
        var inspections = api.MapGroup("/inspections");
        inspections.MapPut("/{id:guid}", StoreAsync).RequireAuthorization(AccessSetup.Technician);
        inspections.MapPost("/{id:guid}/complete", CompleteAsync).RequireAuthorization(AccessSetup.Technician);
        inspections.MapGet("/", ListAsync).RequireAuthorization(AccessSetup.Supervisor);
        inspections.MapGet("/arriving", ListArrivingAsync).RequireAuthorization(AccessSetup.Supervisor);
        inspections.MapGet("/{id:guid}", ReadAsync).RequireAuthorization(AccessSetup.Supervisor);
    }

    private static async Task<IResult> StoreAsync(
        Guid id, HttpRequest request, CurrentUser current, InspectTrailDb db, EvidenceStorage storage,
        TimeProvider time, CancellationToken cancellation)
    {
        if (await request.ReadLimitedAsync(SealedDocument.MaximumBytes, cancellation) is not { } bytes)
            return Problems.Create(StatusCodes.Status413PayloadTooLarge, "document_too_large",
                "This inspection is larger than the server accepts.");

        var sha256 = SHA256.HashData(bytes);
        if (await FindStoredAsync(id, sha256, current.User.Id, db, storage, cancellation) is { } stored) return stored;

        if (SealedDocument.IsOtherVersion(bytes))
            return Refuse(new("unsupported_format", "This version of the app is not accepted by the server."));
        if (SealedDocument.Read(bytes) is not { } document || document.InspectionId != id)
            return Refuse(new("document_unreadable", "The server could not read this inspection."));
        if (document.TechnicianId != current.User.Id)
            return Problems.Create(StatusCodes.Status403Forbidden, "technician_mismatch",
                "This inspection belongs to another technician.");

        var signature = ReadSignature(request);
        var device = await FindDeviceAsync(document.DeviceKeySha256, current.User.Id, db, cancellation);
        if (device is null)
            return Problems.Create(StatusCodes.Status409Conflict, "device_unknown", "This phone is not registered.");
        if (device.RevokedAt is not null) return Revoked();
        if (!P256.IsSignedBy(device.PublicKey, bytes, signature))
            return Refuse(new("invalid_signature", "The seal does not belong to this inspection."));

        var equipment = await db.Equipment.AsNoTracking()
            .SingleOrDefaultAsync(e => e.Id == document.Equipment.Id, cancellation);
        var version = await db.Set<ChecklistVersion>().AsNoTracking().Include(v => v.Items.OrderBy(i => i.Position))
            .SingleOrDefaultAsync(v => v.Id == document.Checklist.VersionId, cancellation);
        var assignment = await db.Assignments.AsNoTracking()
            .SingleOrDefaultAsync(a => a.Id == document.AssignmentId, cancellation);
        if (DocumentCheck.Find(document, equipment, version, assignment) is { } refusal) return Refuse(refusal);

        var siteName = document.Equipment.Site?.Name ?? await db.Sites
            .Where(s => s.Id == equipment!.SiteId).Select(s => s.Name).SingleAsync(cancellation);
        db.Inspections.Add(Register(document, siteName, bytes, sha256, device.Id, signature, time.GetUtcNow()));
        try
        {
            await db.SaveChangesAsync(cancellation);
        }
        catch (DbUpdateException e) when (e.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation
        })
        {
            // The same inspection arrived at the same time.
        }

        return (await FindStoredAsync(id, sha256, current.User.Id, db, storage, cancellation))!;
    }

    public static IResult Revoked() => Problems.Create(StatusCodes.Status403Forbidden, "device_revoked",
        "This phone was blocked by a supervisor.");

    private static byte[] ReadSignature(HttpRequest request)
    {
        var text = request.Headers[SignatureHeader].ToString();
        var signature = new byte[MaximumSignature];
        return text.Length <= MaximumSignature && Convert.TryFromBase64String(text, signature, out var length)
            ? signature[..length]
            : [];
    }

    private static async Task<Device?> FindDeviceAsync(
        string keySha256, Guid technicianId, InspectTrailDb db, CancellationToken cancellation)
    {
        var hash = new byte[SHA256.HashSizeInBytes];
        return Convert.FromHexString(keySha256, hash, out _, out var length) is System.Buffers.OperationStatus.Done
               && length == hash.Length
            ? await DeviceEndpoints.FindAsync(hash, technicianId, db, cancellation)
            : null;
    }

    private static async Task<IResult?> FindStoredAsync(
        Guid id, byte[] sha256, Guid technicianId, InspectTrailDb db, EvidenceStorage storage,
        CancellationToken cancellation)
    {
        var stored = await db.Inspections.AsNoTracking().Where(i => i.Id == id)
            .Select(i => new { i.TechnicianId, i.DocumentSha256 }).SingleOrDefaultAsync(cancellation);
        if (stored is null) return await FindDeletedAsync(id, sha256, db, cancellation);
        if (stored.TechnicianId != technicianId) return Problems.NotFound();
        if (!stored.DocumentSha256.AsSpan().SequenceEqual(sha256))
            return Differs();
        var state = await ReadStateAsync(id, db, cancellation);
        return Results.Ok(state with
        {
            MissingFiles = [.. state.MissingFiles, .. await FindLostFilesAsync(id, db, storage, cancellation)]
        });
    }

    private static IResult Differs() => Problems.Create(StatusCodes.Status409Conflict, "inspection_content_differs",
        "The server already has this inspection with other answers.");

    /// <summary>A phone that never got the answer still receives its receipt, and nothing is stored again.</summary>
    private static async Task<IResult?> FindDeletedAsync(
        Guid id, byte[] sha256, InspectTrailDb db, CancellationToken cancellation)
    {
        var receipt = await db.Receipts.AsNoTracking()
            .SingleOrDefaultAsync(r => r.InspectionId == id && db.Deletions.Any(d => d.InspectionId == id), cancellation);
        if (receipt is null || ReceiptContent.Read(receipt.Content) is not { } content) return null;
        return content.DocumentSha256 == Convert.ToHexStringLower(sha256)
            ? Results.Ok(new InspectionState(
                id, InspectionStatus.Submitted, content.Flags, [], SignedReceipt.From(receipt)))
            : Differs();
    }

    /// <summary>After the receipt the phone deletes its photos, so the storage is asked and not only the table.</summary>
    private static async Task<List<Guid>> FindLostFilesAsync(
        Guid id, InspectTrailDb db, EvidenceStorage storage, CancellationToken cancellation)
    {
        var files = await db.Inspections.AsNoTracking()
            .Where(i => i.Id == id && i.Status == InspectionStatus.Receiving)
            .SelectMany(i => i.Files).Where(f => f.StoredAt != null).ToListAsync(cancellation);
        var kept = await Task.WhenAll(files.Select(file => storage.HasAsync(file, cancellation)));
        return [.. files.Zip(kept).Where(pair => !pair.Second).Select(pair => pair.First.Id)];
    }

    public static async Task<InspectionState> ReadStateAsync(
        Guid id, InspectTrailDb db, CancellationToken cancellation)
    {
        var inspection = await db.Inspections.AsNoTracking().Where(i => i.Id == id)
            .Select(i => new
            {
                i.Status,
                Flags = i.Flags.Select(f => f.Reason).ToList(),
                Missing = i.Files.Where(f => f.StoredAt == null).Select(f => f.Id).ToList()
            }).SingleAsync(cancellation);
        var receipt = await db.Receipts.AsNoTracking().SingleOrDefaultAsync(r => r.InspectionId == id, cancellation);
        return new(id, inspection.Status, inspection.Flags.Order(), inspection.Missing, SignedReceipt.From(receipt));
    }

    private static async Task<IResult> CompleteAsync(
        Guid id, CurrentUser current, InspectTrailDb db, EvidenceStorage storage, ReceiptChain receipts,
        TimeProvider time, CancellationToken cancellation)
    {
        var lost = await FindLostFilesAsync(id, db, storage, cancellation);
        await using var transaction = await db.Database.BeginTransactionAsync(cancellation);
        var inspection = await db.Inspections
            .FromSql($"SELECT * FROM inspections WHERE id = {id} FOR UPDATE")
            .SingleOrDefaultAsync(cancellation);
        if (inspection is null || inspection.TechnicianId != current.User.Id) return Problems.NotFound();
        await db.Entry(inspection).Collection(i => i.Flags).LoadAsync(cancellation);

        if (inspection.Status == InspectionStatus.Receiving)
        {
            var device = await db.Devices.AsNoTracking().SingleAsync(d => d.Id == inspection.DeviceId, cancellation);
            if (device.RevokedAt is not null) return Revoked();
            if (lost.Count > 0 || await db.Set<EvidenceFile>().AnyAsync(f => f.InspectionId == id && f.StoredAt == null,
                    cancellation))
                return Problems.Create(StatusCodes.Status409Conflict, "files_missing",
                    "Some photos of this inspection did not arrive.");

            foreach (var reason in await CloseAssignmentAsync(inspection, db, cancellation))
                inspection.Flags.Add(new InspectionFlag { InspectionId = id, Reason = reason });
            inspection.Status = InspectionStatus.Submitted;
            inspection.SubmittedAt = time.GetUtcNow();
            inspection.AbandonedAt = null;
            await receipts.AppendAsync(inspection, device, cancellation);
            await TicketEndpoints.RegisterAsync(inspection, db, time.GetUtcNow(), cancellation);
            await db.SaveChangesAsync(cancellation);
            await transaction.CommitAsync(cancellation);
        }

        return Results.Ok(await ReadStateAsync(id, db, cancellation));
    }

    /// <summary>Completes the assignment when this inspection is the first, and reports everything unusual.</summary>
    private static async Task<List<FlagReason>> CloseAssignmentAsync(
        Inspection inspection, InspectTrailDb db, CancellationToken cancellation)
    {
        var flags = new List<FlagReason>();
        if (inspection.AssignmentId is { } assignmentId)
        {
            var assignment = await db.Assignments
                .FromSql($"SELECT * FROM assignments WHERE id = {assignmentId} FOR UPDATE")
                .SingleAsync(cancellation);
            var reassigned = assignment.TechnicianId != inspection.TechnicianId;
            if (reassigned) flags.Add(FlagReason.Reassigned);
            if (assignment.Status == AssignmentStatus.Completed) flags.Add(FlagReason.DuplicateAssignment);
            if (assignment.Status == AssignmentStatus.Cancelled) flags.Add(FlagReason.CancelledAssignment);
            if (assignment.Status == AssignmentStatus.Open && !reassigned)
                assignment.Status = AssignmentStatus.Completed;
        }

        var equipment = await db.Equipment.AsNoTracking()
            .SingleAsync(e => e.Id == inspection.EquipmentId, cancellation);
        var newest = await db.Set<ChecklistVersion>()
            .Where(v => v.ChecklistId == equipment.ChecklistId && v.PublishedAt != null)
            .OrderByDescending(v => v.Number).Select(v => (Guid?)v.Id)
            .FirstOrDefaultAsync(cancellation);
        if (newest != inspection.ChecklistVersionId) flags.Add(FlagReason.OutdatedChecklist);
        if (!equipment.Active) flags.Add(FlagReason.InactiveEquipment);
        if (inspection.FinishedAt > inspection.ReceivedAt + ClockTolerance) flags.Add(FlagReason.PhoneClockAhead);
        if (inspection.FinishedAt < inspection.StartedAt) flags.Add(FlagReason.PhoneClockChanged);
        return flags;
    }

    /// <summary>Continues after a known inspection, because the queue shrinks while it is being read.</summary>
    private static async Task<IResult> ListAsync(
        Guid? after, string? review, InspectTrailDb db, CancellationToken cancellation)
    {
        ReviewDecision? decision = review switch
        {
            "approved" => ReviewDecision.Approved,
            "returned" => ReviewDecision.Returned,
            _ => null
        };
        var last = after is null
            ? null
            : await db.Inspections.Where(i => i.Id == after).Select(i => i.SubmittedAt)
                .SingleOrDefaultAsync(cancellation);
        if (new Validation()
                .Require(after is null || last is not null, "after", "Unknown inspection.")
                .Require(review is null or ToReview || decision is not null, "review", "Unknown review.")
                .Problem is { } problem)
            return problem;

        var submitted = db.Inspections.Where(i => i.Status == InspectionStatus.Submitted);
        var waiting = submitted.Where(i => !db.Reviews.Any(r => r.InspectionId == i.Id));
        var wanted = review switch
        {
            null => submitted,
            ToReview => waiting,
            _ => submitted.Where(i => db.Reviews.Any(r => r.InspectionId == i.Id && r.Decision == decision))
        };
        if (after is { } known)
            wanted = wanted.Where(i =>
                i.SubmittedAt < last || i.SubmittedAt == last && i.Id.CompareTo(known) > 0);
        var items = await Describe(db, wanted
                .OrderByDescending(i => i.SubmittedAt).ThenBy(i => i.Id).Take(PageSize + 1))
            .ToListAsync(cancellation);
        return Results.Ok(new InspectionPage(
            [.. items.Take(PageSize)], items.Count > PageSize, await waiting.CountAsync(cancellation)));
    }

    private static Task<List<ArrivingInspection>> ListArrivingAsync(
        InspectTrailDb db, CancellationToken cancellation) => (
        from inspection in db.Inspections.AsNoTracking()
        join equipment in db.Equipment on inspection.EquipmentId equals equipment.Id
        join technician in db.Users on inspection.TechnicianId equals technician.Id
        join device in db.Devices on inspection.DeviceId equals device.Id
        where inspection.Status == InspectionStatus.Receiving && inspection.AbandonedAt == null
        orderby inspection.ReceivedAt descending, inspection.Id
        select new ArrivingInspection(
            inspection.Id, equipment.Code, inspection.EquipmentName, inspection.SiteName, technician.DisplayName,
            inspection.Result, inspection.ReceivedAt, inspection.Files.Count(f => f.StoredAt == null),
            device.RevokedAt != null, !technician.Active)).Take(PageSize).ToListAsync(cancellation);

    private static async Task<IResult> ReadAsync(
        Guid id, InspectTrailDb db, SealCheck seals, CancellationToken cancellation)
    {
        var summary = await Describe(db, db.Inspections
            .Where(i => i.Id == id && i.Status == InspectionStatus.Submitted)).SingleOrDefaultAsync(cancellation);
        if (summary is null) return Problems.NotFound();
        var stored = await db.Inspections.AsNoTracking().AsSplitQuery()
            .Include(i => i.Answers).Include(i => i.Flags).Include(i => i.Files)
            .SingleAsync(i => i.Id == id, cancellation);
        var seal = await seals.ReadAsync(id, cancellation);
        var document = SealedDocument.Read(stored.Document);
        if (document is not null) summary = summary with { EquipmentCode = document.Equipment.Code };
        var items = await ReadItemsAsync(stored.ChecklistVersionId, document, db, cancellation);
        return Results.Ok(new InspectionDetails(
            summary, document is not null ? JsonSerializer.Deserialize<JsonElement>(stored.Document) : null, items,
            new InspectionSeal(
                seal.Receipt?.Sequence ?? 0, P256.Fingerprint(stored.Document),
                seal.FindProblem() ?? CopyCheck.FindProblem(stored, seal.Receipt)),
            await FindCorrectionAsync(id, db, cancellation),
            await TicketEndpoints.Describe(db, db.FailureTickets.Where(t => t.InspectionId == id))
                .ToListAsync(cancellation)));
    }

    /// <summary>The question is the one that was sealed, even if the checklist was changed in the database.</summary>
    public static async Task<List<InspectedItem>> ReadItemsAsync(
        Guid versionId, SealedDocument? document, InspectTrailDb db, CancellationToken cancellation)
    {
        var items = await db.Set<ChecklistItem>().Where(item => item.VersionId == versionId).OrderBy(item => item.Position)
            .Select(item => new InspectedItem(
                item.Id, item.Position, item.Prompt, item.Kind, item.Minimum, item.Maximum, item.Unit))
            .ToListAsync(cancellation);
        return [.. items.Select(item => item with
        {
            Prompt = document?.Answers.SingleOrDefault(a => a?.ItemId == item.Id)?.Prompt ?? item.Prompt
        })];
    }

    /// <summary>One that came late from an earlier technician counts only while there is no other.</summary>
    public static Task<InspectionCorrection?> FindCorrectionAsync(
        Guid id, InspectTrailDb db, CancellationToken cancellation) => (
        from assignment in db.Assignments
        join technician in db.Users on assignment.TechnicianId equals technician.Id
        where assignment.CorrectionOf == id
        select new InspectionCorrection(
            assignment.Id, assignment.Status, technician.DisplayName, !technician.Active, assignment.DueOn,
            db.Inspections.Where(i => i.CorrectionOf == id && i.Status == InspectionStatus.Submitted)
                .OrderBy(i => i.Flags.Any(f => f.Reason == FlagReason.Reassigned)).ThenBy(i => i.SubmittedAt)
                .Select(i => (Guid?)i.Id).FirstOrDefault()))
        .SingleOrDefaultAsync(cancellation);

    public static IQueryable<ReceivedInspection> Describe(InspectTrailDb db, IQueryable<Inspection> inspections) =>
        from inspection in inspections.AsNoTracking()
        join equipment in db.Equipment on inspection.EquipmentId equals equipment.Id
        join technician in db.Users on inspection.TechnicianId equals technician.Id
        select new ReceivedInspection(
            inspection.Id, equipment.Id, equipment.Code, inspection.EquipmentName, inspection.SiteName,
            technician.Id, technician.DisplayName,
            inspection.Result, inspection.StartedAt, inspection.FinishedAt, inspection.SubmittedAt!.Value,
            inspection.Flags.Select(f => f.Reason).ToList(), inspection.CorrectionOf, (
                from review in db.Reviews
                join supervisor in db.Users on review.SupervisorId equals supervisor.Id
                where review.InspectionId == inspection.Id
                select new InspectionReview(
                    review.Decision, review.Reason, supervisor.DisplayName, review.DecidedAt)).SingleOrDefault());

    private static Inspection Register(
        SealedDocument document, string siteName, byte[] bytes, byte[] sha256, Guid deviceId, byte[] signature,
        DateTimeOffset receivedAt) => new()
        {
            Id = document.InspectionId,
            AssignmentId = document.AssignmentId,
            CorrectionOf = document.CorrectionOf,
            EquipmentId = document.Equipment.Id,
            EquipmentName = document.Equipment.Name,
            SiteName = siteName,
            ChecklistVersionId = document.Checklist.VersionId,
            TechnicianId = document.TechnicianId,
            Document = bytes,
            DocumentSha256 = sha256,
            DeviceId = deviceId,
            Signature = signature,
            Result = document.Result,
            StartedAt = document.StartedAt.ToUniversalTime(),
            FinishedAt = document.FinishedAt.ToUniversalTime(),
            ReceivedAt = receivedAt,
            Answers =
            [
                .. document.Answers.Select(answer => new InspectionAnswer
                {
                    InspectionId = document.InspectionId,
                    ItemId = answer!.ItemId,
                    Value = answer.Value,
                    NotApplicable = answer.NotApplicable,
                    Note = answer.Note,
                    Failed = answer.Failed
                })
            ],
            Files =
            [
                .. document.Files.Select(file => new EvidenceFile
                {
                    InspectionId = document.InspectionId,
                    Id = file!.Id,
                    ItemId = file.ItemId,
                    Kind = file.Kind,
                    Type = file.Type,
                    Size = file.Size,
                    Sha256 = Convert.FromHexString(file.Sha256)
                })
            ]
        };

    public static IResult Refuse(Refusal refusal) =>
        Problems.Create(StatusCodes.Status422UnprocessableEntity, refusal.Code, refusal.Detail);
}
