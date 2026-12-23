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
    private const int WithoutSite = 2;
    private const int WithSite = 3;
    public const int MaximumBytes = 1024 * 1024;

    private static readonly JsonSerializerOptions Strict = new(JsonSerializerOptions.Strict)
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new ExactGuid(), new ExactName<InspectionResult>(), new ExactName<FileKind>() }
    };

    private sealed record Heading(int FormatVersion);

    public static SealedDocument? Read(ReadOnlySpan<byte> bytes) =>
        Read<SealedDocument>(bytes, Strict) is { } document && P256.IsFingerprint(document.DeviceKeySha256) &&
        document.FormatVersion == (document.Equipment.Site is null ? WithoutSite : WithSite)
            ? document
            : null;

    /// <summary>Tells an old application from a broken document.</summary>
    public static bool IsOtherVersion(ReadOnlySpan<byte> bytes) =>
        Read<Heading>(bytes, JsonSerializerOptions.Web) is { FormatVersion: not (0 or WithoutSite or WithSite) };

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

    /// <summary>The verifier compares the text, so only the text that the server itself writes is accepted.</summary>
    private sealed class ExactGuid : JsonConverter<Guid>
    {
        public override Guid Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options)
        {
            var text = reader.GetString();
            return Guid.TryParse(text, out var id) && id.ToString() == text ? id : throw new JsonException();
        }

        public override void Write(Utf8JsonWriter writer, Guid value, JsonSerializerOptions options) =>
            writer.WriteStringValue(value);
    }

    private sealed class ExactName<T> : JsonConverter<T> where T : struct, Enum
    {
        private static readonly Dictionary<string, T> Names = Enum.GetValues<T>()
            .ToDictionary(value => JsonNamingPolicy.SnakeCaseLower.ConvertName(value.ToString()));

        public override T Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options) =>
            reader.GetString() is { } text && Names.TryGetValue(text, out var value)
                ? value
                : throw new JsonException();

        public override void Write(Utf8JsonWriter writer, T value, JsonSerializerOptions options) =>
            writer.WriteStringValue(JsonNamingPolicy.SnakeCaseLower.ConvertName(value.ToString()));
    }
}

public sealed record DocumentEquipment(Guid Id, string Code, string Name, DocumentSite? Site = null);
public sealed record DocumentSite(Guid Id, string Name);
public sealed record DocumentChecklist(Guid VersionId, int Number);
public sealed record DocumentAnswer(
    Guid ItemId, string Prompt, string? Value, bool NotApplicable, string Note, bool Failed);
public sealed record DocumentSignature(string Name, Guid FileId);
public sealed record DocumentFile(Guid Id, Guid? ItemId, FileKind Kind, string Type, int Size, string Sha256);
