using System.Text.Json;
using System.Text.Json.Serialization;

namespace InspectTrail.Api.Inspections;

public sealed record SealedDocument(
    int FormatVersion, Guid InspectionId, Guid? AssignmentId, DocumentEquipment Equipment, DocumentChecklist Checklist,
    Guid TechnicianId, DateTimeOffset StartedAt, DateTimeOffset FinishedAt, InspectionResult Result,
    IReadOnlyList<DocumentAnswer?> Answers)
{
    public const int SupportedVersion = 1;
    public const int MaximumBytes = 1024 * 1024;

    private static readonly JsonSerializerOptions Strict = new(JsonSerializerOptions.Strict)
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower, allowIntegerValues: false) }
    };

    public static SealedDocument? Read(ReadOnlySpan<byte> bytes)
    {
        try
        {
            return JsonSerializer.Deserialize<SealedDocument>(bytes, Strict);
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
