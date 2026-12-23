using System.Text.Json;
using System.Text.Json.Serialization;
using InspectTrail.Api.Evidence;

namespace InspectTrail.Api.Inspections;

public sealed record SealedDocument(
    int FormatVersion, Guid InspectionId, Guid? AssignmentId, Guid? CorrectionOf, DocumentEquipment Equipment,
    DocumentChecklist Checklist, Guid TechnicianId, string DeviceKeySha256, DateTimeOffset StartedAt,
    DateTimeOffset FinishedAt, InspectionResult Result, IReadOnlyList<DocumentAnswer?> Answers,
    DocumentSignature? SiteSignature, string? SiteSignatureAbsence, IReadOnlyList<DocumentFile?> Files)
{
    public const int SupportedVersion = 2;
    public const int MaximumBytes = 1024 * 1024;

    private static readonly JsonSerializerOptions Strict = new(JsonSerializerOptions.Strict)
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower, allowIntegerValues: false) }
    };

    private sealed record Heading(int FormatVersion);

    public static SealedDocument? Read(ReadOnlySpan<byte> bytes) => Read<SealedDocument>(bytes, Strict);

    /// <summary>Tells an old application from a broken document.</summary>
    public static bool IsOtherVersion(ReadOnlySpan<byte> bytes) =>
        Read<Heading>(bytes, JsonSerializerOptions.Web) is { FormatVersion: not (0 or SupportedVersion) };

    private static T? Read<T>(ReadOnlySpan<byte> bytes, JsonSerializerOptions options) where T : class
    {
        try
        {
            return JsonSerializer.Deserialize<T>(bytes, options);
        }
        catch (Exception e) when (e is JsonException or InvalidOperationException)
        {
            return null;
        }
    }
}

public sealed record DocumentEquipment(Guid Id, string Code, string Name);
public sealed record DocumentChecklist(Guid VersionId, int Number);
public sealed record DocumentAnswer(
    Guid ItemId, string Prompt, string? Value, bool NotApplicable, string Note, bool Failed);
public sealed record DocumentSignature(string Name, Guid FileId);
public sealed record DocumentFile(Guid Id, Guid? ItemId, FileKind Kind, string Type, int Size, string Sha256);
