using System.Globalization;
using System.Text;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Inspections;

namespace InspectTrail.Api.Tickets;

/// <summary>In Portuguese, the language of SupportFlow. Whoever signed at the site is never mentioned.</summary>
public static class TicketText
{
    private const int MaximumTitle = 150;
    private const int MaximumDescription = 4000;

    public static string Title(string equipmentCode, ChecklistItem item) =>
        Cut($"{equipmentCode}: {item.Prompt}", MaximumTitle);

    public static string Description(
        Inspection inspection, string equipmentCode, ChecklistItem item, InspectionAnswer answer,
        string? earlierProtocol, int photos, int attached)
    {
        var text = new StringBuilder("Falha crítica encontrada em uma vistoria do InspectTrail.\n\n")
            .Append($"Equipamento: {equipmentCode}, {inspection.EquipmentName}\n")
            .Append($"Local: {inspection.SiteName}\n")
            .Append($"Item: {item.Prompt}\n")
            .Append($"Resposta: {Answer(item, answer)}\n");
        if (answer.Note.Length > 0) text.Append($"Observação do técnico: {answer.Note}\n");
        text.Append(CultureInfo.InvariantCulture, $"Concluída em: {inspection.FinishedAt.UtcDateTime:dd/MM/yyyy HH:mm} (UTC)\n")
            .Append($"Vistoria: {inspection.Id}\n");
        if (earlierProtocol is not null) text.Append($"Chamado anterior da mesma falha: {earlierProtocol}\n");
        if (photos > attached)
            text.Append($"Fotos: {attached} de {photos} anexadas. As outras estão no InspectTrail.\n");
        return Cut(text.ToString().TrimEnd(), MaximumDescription);
    }

    private static string Answer(ChecklistItem item, InspectionAnswer answer)
    {
        if (item.Kind == ItemKind.PassFail) return "Reprovado";
        var unit = item.Unit is null ? "" : $" {item.Unit}";
        var limits = (item.Minimum, item.Maximum) switch
        {
            ({ } minimum, { } maximum) => $" (esperado de {Number(minimum)} a {Number(maximum)}{unit})",
            ({ } minimum, null) => $" (mínimo {Number(minimum)}{unit})",
            (null, { } maximum) => $" (máximo {Number(maximum)}{unit})",
            _ => ""
        };
        return $"{answer.Value}{unit}{limits}";
    }

    private static string Number(decimal value) => value.ToString("0.###", CultureInfo.InvariantCulture);

    private static string Cut(string text, int maximum)
    {
        if (text.Length <= maximum) return text;
        var end = maximum - 1;
        if (char.IsHighSurrogate(text[end - 1])) end--;
        return $"{text[..end]}…";
    }
}
