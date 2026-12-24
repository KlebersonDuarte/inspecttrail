using System.Globalization;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Inspections;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;
using Image = QuestPDF.Infrastructure.Image;

namespace InspectTrail.Api.Reports;

/// <summary>A reading copy of a sealed inspection. The proof is the evidence package.</summary>
public sealed class InspectionReport(
    ReceivedInspection summary, SealedDocument document, IReadOnlyList<InspectedItem> items,
    InspectionCorrection? correction, IReadOnlyDictionary<Guid, byte[]> files, long receipt, string documentSha256,
    TimeZoneInfo zone, DateTimeOffset receivedAt, DateTimeOffset createdAt) : IDocument
{
    private const string Ink = "#0A2328";
    private const string SoftInk = "#44605F";
    private const string Line = "#AFC1BF";
    private const string Steel = "#0C3B42";
    private const string Tag = "#FFC93C";
    private const string Pass = "#0A4F3C";
    private const string Fail = "#A32414";
    private const string Sheet = "#EEF3F2";
    private const string Condensed = "Archivo Condensed";
    private const int PhotosPerRow = 3;

    public DocumentMetadata GetMetadata() => new()
    {
        Title = $"Inspection of {summary.EquipmentCode}",
        Creator = "InspectTrail",
        Language = "en",
        CreationDate = createdAt,
        ModifiedDate = createdAt
    };

    public void Compose(IDocumentContainer container) => container.Page(page =>
    {
        page.Size(PageSizes.A4);
        page.MarginHorizontal(42);
        page.MarginVertical(30);
        page.DefaultTextStyle(style => style
            .FontFamily("Archivo", "Noto Sans", "Noto Emoji").FontSize(10).LineHeight(1.35f).FontColor(Ink));
        page.Content().Column(column =>
        {
            column.Spacing(14);
            column.Item().Element(Heading);
            column.Item().Element(Facts);
            column.Item().Element(Review);
            if (summary.Flags.Any()) column.Item().Element(Warnings);
            column.Item().Element(Answers);
            column.Item().Element(Signature);
            column.Item().ShowEntire().Element(Proof);
        });
        page.Footer().PaddingTop(14).Element(Footer);
    });

    private void Heading(IContainer container) => container.Row(row =>
    {
        row.Spacing(26);
        row.RelativeItem().Layers(layers =>
        {
            layers.Layer().Svg(size => TagShape(size.Width, size.Height));
            layers.PrimaryLayer().MinHeight(92).PaddingVertical(14).PaddingLeft(56).PaddingRight(20).Column(column =>
            {
                column.Item().SemanticHeading1().Text(summary.EquipmentCode)
                    .FontFamily(Condensed).FontSize(36).LineHeight(1);
                column.Item().PaddingTop(5).Text(document.Equipment.Name).Bold().FontSize(13).LineHeight(1.2f);
                column.Item().Text(summary.SiteName).FontSize(10.5f);
            });
        });
        row.ConstantItem(140).AlignMiddle().AlignCenter().Element(cell =>
            Stamp(cell, Failed ? "Failed" : "Passed", Failed ? Fail : Pass));
    });

    private bool Failed => document.Result == InspectionResult.Failed;

    private static string TagShape(float width, float height)
    {
        var (w, h) = (Number(width), Number(height));
        return $"""
                <svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
                  <path fill="{Tag}" d="M22 0H{Number(width - 6)}Q{w} 0 {w} 6V{Number(height - 6)}Q{w} {h} {Number(width - 6)} {h}H22L0 {Number(height - 22)}V22Z"/>
                  <circle cx="28" cy="{Number(height / 2)}" r="9" fill="{Steel}"/>
                  <circle cx="28" cy="{Number(height / 2)}" r="5" fill="#FFFFFF"/>
                </svg>
                """;
    }

    private static void Stamp(IContainer container, string label, string color) => container
        .Rotate(-7).Border(3).BorderColor(color).CornerRadius(6).Padding(3)
        .Border(0.8f).BorderColor(color).CornerRadius(4).PaddingHorizontal(12).PaddingVertical(4)
        .Text(label).FontFamily(Condensed).FontSize(27).LineHeight(1.1f).FontColor(color);

    private void Facts(IContainer container) => container.Table(table =>
    {
        table.ColumnsDefinition(columns =>
        {
            columns.RelativeColumn();
            columns.RelativeColumn();
        });
        void Fact(string label, string value) => table.Cell().BorderBottom(0.6f).BorderColor(Line)
            .PaddingVertical(5).PaddingRight(12).Column(column =>
            {
                column.Item().Text(label).FontSize(8.5f).FontColor(SoftInk);
                column.Item().Text(value);
            });

        Fact("Technician", summary.TechnicianName);
        Fact("Checklist", $"Version {document.Checklist.Number}");
        Fact("Started", Moment(document.StartedAt));
        Fact("Finished", Moment(document.FinishedAt));
        Fact("Received by the server", Moment(receivedAt));
        Fact("Complete, with every photo", Moment(summary.SubmittedAt));
        Fact("Time zone of this report", $"{zone.Id}, {Offset(document.FinishedAt)} when it was finished");
    });

    private void Review(IContainer container)
    {
        var (color, title) = summary.Review?.Decision switch
        {
            ReviewDecision.Approved => (Pass, "Approved"),
            ReviewDecision.Returned => (Fail, "Returned for correction"),
            _ => (SoftInk, "Not reviewed yet")
        };
        container.BorderLeft(4).BorderColor(color).Background(Sheet).PaddingVertical(9).PaddingHorizontal(14)
            .Column(column =>
            {
                column.Item().SemanticHeading2().Text(title).Bold().FontSize(13).FontColor(color);
                if (summary.Review is { } review)
                    column.Item().Text($"By {review.SupervisorName}, {Moment(review.DecidedAt)}.");
                if (summary.Review?.Reason is { } reason) column.Item().PaddingTop(4).Text(reason);
                if (summary.Review?.Decision == ReviewDecision.Approved && Failed)
                    column.Item().PaddingTop(4).Text("The approval accepts this record. The equipment failed.");
                if (correction is not null)
                    column.Item().PaddingTop(4).Text(correction switch
                    {
                        { InspectionId: { } late, Status: AssignmentStatus.Open } =>
                            $"Inspection {late} arrived from an earlier technician. " +
                            $"{correction.TechnicianName} still has to send the correction.",
                        { InspectionId: { } id } => $"Corrected by inspection {id}.",
                        { Status: AssignmentStatus.Cancelled } => "The correction was cancelled.",
                        _ => $"{correction.TechnicianName} still has to send the correction."
                    });
                if (summary.CorrectionOf is { } corrected)
                    column.Item().PaddingTop(4).Text($"This inspection corrects inspection {corrected}.");
            });
    }

    private void Warnings(IContainer container) => container.Column(column =>
    {
        column.Spacing(4);
        column.Item().Element(Title).Text("Needs attention");
        foreach (var flag in summary.Flags) column.Item().Text(Explain(flag));
    });

    private void Answers(IContainer container) => container.Column(column =>
    {
        column.Item().Element(Title).Text("Answers");
        foreach (var (index, item) in items.Index())
        {
            var answer = document.Answers.SingleOrDefault(a => a?.ItemId == item.Id);
            var photos = document.Files.OfType<DocumentFile>().Where(f => f.ItemId == item.Id).ToList();
            column.Item().BorderTop(index == 0 ? 0 : 0.6f).BorderColor(Line).PaddingVertical(9)
                .Element(cell => Answer(cell, index + 1, item, answer, photos));
        }
    });

    private void Answer(
        IContainer container, int number, InspectedItem item, DocumentAnswer? answer, List<DocumentFile> photos) =>
        container.Row(row =>
        {
            var (result, color) = Describe(item, answer);
            row.ConstantItem(32).Text(number.ToString(CultureInfo.InvariantCulture))
                .FontFamily(Condensed).FontSize(19).LineHeight(1);
            row.RelativeItem().Column(column =>
            {
                column.Item().EnsureSpace(44).Column(text =>
                {
                    text.Item().Text(item.Prompt);
                    text.Item().Text(result).Bold().FontSize(11.5f).FontColor(color);
                    if (Limits(item) is { } limits) text.Item().Text(limits).FontSize(9).FontColor(SoftInk);
                });
                if (answer?.Note is { Length: > 0 } note) column.Item().PaddingTop(3).Text(note).FontColor(SoftInk);
                foreach (var line in photos.Chunk(PhotosPerRow))
                    column.Item().PaddingTop(8).ShowEntire().Row(images =>
                    {
                        images.Spacing(8);
                        foreach (var photo in line)
                            images.RelativeItem().Height(124).Background(Sheet)
                                .Element(cell => Picture(cell, photo.Id, $"Photo of {item.Prompt}"));
                        for (var empty = line.Length; empty < PhotosPerRow; empty++) images.RelativeItem();
                    });
            });
        });

    private static (string Text, string Color) Describe(InspectedItem item, DocumentAnswer? answer) => answer switch
    {
        { NotApplicable: true } => ("Not applicable", Ink),
        null or { Value: null or "" } => ("Left empty", SoftInk),
        _ => item.Kind switch
        {
            ItemKind.PassFail => answer.Failed ? ("Fail", Fail) : ("Pass", Pass),
            ItemKind.Number when answer.Failed => ($"{answer.Value} {item.Unit}".Trim() + ", outside the limits", Fail),
            ItemKind.Number => ($"{answer.Value} {item.Unit}".Trim(), Pass),
            _ => (answer.Value, Ink)
        }
    };

    private static string? Limits(InspectedItem item) => (item.Minimum, item.Maximum) switch
    {
        ({ } minimum, { } maximum) => $"Accepted from {Number(minimum)} to {Number(maximum)} {item.Unit}".Trim(),
        ({ } minimum, null) => $"Accepted from {Number(minimum)} {item.Unit}".Trim(),
        (null, { } maximum) => $"Accepted up to {Number(maximum)} {item.Unit}".Trim(),
        _ => null
    };

    private void Signature(IContainer container) => container.Column(column =>
    {
        column.Spacing(6);
        column.Item().Element(Title).Text("Signature of the site");
        if (document.SiteSignature is { } signature)
        {
            column.Item().EnsureSpace(100).Width(190).Height(66).BorderBottom(1).BorderColor(Ink)
                .Element(cell => Picture(cell, signature.FileId, $"Signature of {signature.Name}"));
            column.Item().Text(signature.Name).Bold();
        }
        else
        {
            column.Item().Text($"Nobody signed. {document.SiteSignatureAbsence}");
        }
    });

    private void Picture(IContainer container, Guid id, string description)
    {
        try
        {
            var image = Image.FromBinaryData(files[id]);
            container.AlignCenter().AlignMiddle().SemanticImage(description).Image(image).FitArea();
        }
        catch (Exception e) when (e is not OutOfMemoryException)
        {
            container.AlignCenter().AlignMiddle().Padding(8)
                .Text("This picture could not be drawn. The original is in the evidence package.")
                .FontSize(8.5f).FontColor(SoftInk);
        }
    }

    private void Proof(IContainer container) => container.Column(column =>
    {
        column.Spacing(5);
        column.Item().Element(Title).Text("About this copy");
        column.Item().Text(
            "This report is for reading. The proof is the evidence package of this inspection, which the " +
            "InspectTrail verifier checks without depending on the server.");
        column.Item().Text(
            "The seal shows that nothing changed after the inspection was finished. It cannot detect a phone clock " +
            "that was already set to the past, nor prove that a photo shows this equipment.");
        column.Item().Text($"Receipt {receipt}. SHA-256 of the sealed document:\n{documentSha256}")
            .FontSize(9).FontColor(SoftInk);
    });

    private static IContainer Title(IContainer container) => container
        .BorderBottom(2).BorderColor(Steel).PaddingBottom(3).EnsureSpace(60).SemanticHeading2()
        .DefaultTextStyle(style => style.Bold().FontSize(14));

    private void Footer(IContainer container) => container.BorderTop(0.6f).BorderColor(Line).PaddingTop(6)
        .DefaultTextStyle(style => style.FontSize(8.5f).FontColor(SoftInk)).Row(row =>
        {
            row.RelativeItem().Text($"{summary.EquipmentCode}, inspection {summary.Id}");
            row.AutoItem().Text(text =>
            {
                text.Span("Page ");
                text.CurrentPageNumber();
                text.Span(" of ");
                text.TotalPages();
            });
        });

    private string Moment(DateTimeOffset moment) =>
        TimeZoneInfo.ConvertTime(moment, zone).ToString("d MMM yyyy, HH:mm", CultureInfo.InvariantCulture);

    private string Offset(DateTimeOffset moment) =>
        TimeZoneInfo.ConvertTime(moment, zone).ToString("'UTC'zzz", CultureInfo.InvariantCulture);

    private static string Number(IFormattable value) => value.ToString("0.######", CultureInfo.InvariantCulture);

    private static string Explain(FlagReason flag) => flag switch
    {
        FlagReason.DuplicateAssignment => "Another inspection had already completed this assignment. Both are kept.",
        FlagReason.CancelledAssignment => "The assignment was cancelled before this inspection arrived.",
        FlagReason.Reassigned => "The assignment had been moved to another technician.",
        FlagReason.OutdatedChecklist => "It was answered on a checklist that was no longer the current one.",
        FlagReason.InactiveEquipment => "The equipment was deactivated before this inspection arrived.",
        FlagReason.PhoneClockAhead => "The clock of the phone was ahead, so its times are not reliable.",
        FlagReason.PhoneClockChanged =>
            "The clock of the phone changed during the inspection, so its times are not reliable.",
        _ => "Something unusual happened."
    };
}
