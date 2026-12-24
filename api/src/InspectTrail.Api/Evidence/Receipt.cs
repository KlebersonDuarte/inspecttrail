using System.Text.Json;
using System.Text.Json.Serialization;
using InspectTrail.Api.Data;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Evidence;

public sealed class Receipt
{
    public required long Sequence { get; init; }
    public required Guid InspectionId { get; init; }
    public required byte[] Content { get; init; }
    public required byte[] Sha256 { get; init; }
    public required byte[] PreviousSha256 { get; init; }
    public required byte[] Signature { get; init; }
    public required string KeyId { get; init; }

    public string? FindProblem(ServerKey key, Guid inspectionId, out ReceiptContent? content)
    {
        content = ReceiptContent.Read(Content);
        if (KeyId != key.Id) return "server_key_unknown";
        return P256.IsSignedBy(key.PublicKey, Content, Signature) &&
               content?.InspectionId == inspectionId && content.Sequence == Sequence
            ? null
            : "receipt_changed";
    }
}

public sealed record SignedReceipt(long Sequence, byte[] Content, byte[] Signature, string KeyId)
{
    public static SignedReceipt? From(Receipt? receipt) =>
        receipt is null ? null : new(receipt.Sequence, receipt.Content, receipt.Signature, receipt.KeyId);
}

/// <summary>What the server signs. It names nobody, so it can outlive the inspection.</summary>
public sealed record ReceiptContent(
    int FormatVersion, long Sequence, Guid InspectionId, string DocumentSha256, string SignatureSha256,
    string DeviceKeySha256, DateTimeOffset ReceivedAt, DateTimeOffset SubmittedAt, IReadOnlyList<FlagReason> Flags,
    string PreviousSha256)
{
    private static readonly JsonSerializerOptions Format = new(JsonSerializerOptions.Strict)
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower, allowIntegerValues: false) }
    };

    public byte[] Write() => JsonSerializer.SerializeToUtf8Bytes(this, Format);

    public static ReceiptContent? Read(byte[] content)
    {
        try
        {
            return JsonSerializer.Deserialize<ReceiptContent>(content, Format);
        }
        catch (JsonException)
        {
            return null;
        }
    }
}

public sealed class ReceiptChain(InspectTrailDb db, ServerKey key)
{
    private const int FormatVersion = 1;
    private const long Lock = 0x494E5350;
    public static readonly byte[] Start = new byte[32];

    /// <summary>One receipt at a time until the transaction ends, so that the chain never branches.</summary>
    public async Task<Receipt> AppendAsync(Inspection inspection, Device device, CancellationToken cancellation)
    {
        await db.Database.ExecuteSqlAsync($"SELECT pg_advisory_xact_lock({Lock})", cancellation);
        var last = await db.Receipts.AsNoTracking().OrderByDescending(r => r.Sequence)
            .Select(r => new { r.Sequence, r.Sha256 }).FirstOrDefaultAsync(cancellation);
        var sequence = (last?.Sequence ?? 0) + 1;
        var previous = last?.Sha256 ?? Start;
        var content = new ReceiptContent(
            FormatVersion, sequence, inspection.Id,
            Convert.ToHexStringLower(inspection.DocumentSha256),
            P256.Fingerprint(inspection.Signature),
            Convert.ToHexStringLower(device.KeySha256),
            inspection.ReceivedAt, inspection.SubmittedAt!.Value,
            [.. inspection.Flags.Select(f => f.Reason).Order()],
            Convert.ToHexStringLower(previous)).Write();
        var receipt = new Receipt
        {
            Sequence = sequence,
            InspectionId = inspection.Id,
            Content = content,
            Sha256 = System.Security.Cryptography.SHA256.HashData(content),
            PreviousSha256 = previous,
            Signature = key.Sign(content),
            KeyId = key.Id
        };
        db.Receipts.Add(receipt);
        return receipt;
    }
}
