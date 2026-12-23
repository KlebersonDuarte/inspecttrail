using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Evidence;

/// <summary>Compares an inspection with its own signatures, as it is in the database now.</summary>
public sealed record StoredSeal(
    Guid InspectionId, byte[] Document, byte[] Signature, byte[] PublicKey, Receipt? Receipt, ServerKey ServerKey)
{
    public string? FindProblem()
    {
        if (Receipt is null) return "receipt_missing";
        if (Receipt.KeyId != ServerKey.Id) return "server_key_unknown";
        if (!P256.IsSignedBy(ServerKey.PublicKey, Receipt.Content, Receipt.Signature) ||
            ReceiptContent.Read(Receipt.Content) is not { } content ||
            content.InspectionId != InspectionId || content.Sequence != Receipt.Sequence)
            return "receipt_changed";
        if (content.DocumentSha256 != P256.Fingerprint(Document)) return "document_changed";
        if (content.SignatureSha256 != P256.Fingerprint(Signature) ||
            content.DeviceKeySha256 != P256.Fingerprint(PublicKey) ||
            !P256.IsSignedBy(PublicKey, Document, Signature))
            return "seal_changed";
        return null;
    }
}

public sealed class SealCheck(InspectTrailDb db, ServerKey key)
{
    public Task<StoredSeal> ReadAsync(Guid inspectionId, CancellationToken cancellation) => (
        from inspection in db.Inspections.AsNoTracking()
        join device in db.Devices.AsNoTracking() on inspection.DeviceId equals device.Id
        where inspection.Id == inspectionId
        select new StoredSeal(
            inspection.Id, inspection.Document, inspection.Signature, device.PublicKey,
            db.Receipts.AsNoTracking().SingleOrDefault(r => r.InspectionId == inspection.Id), key))
        .SingleAsync(cancellation);
}
