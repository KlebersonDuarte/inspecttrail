using System.Net;
using System.Text.Json.Nodes;
using UglyToad.PdfPig;

namespace InspectTrail.Api.Tests;

public sealed class ReportTests(ApiFixture fixture)
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Fact]
    public async Task Report_tells_the_whole_story_in_the_time_of_the_reader()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await carla.EquipmentAsync("Caldeira nº 3, saída norte"), failed: true);
        ana.AddPhoto(document);
        ana.SignAs(document, "Rui Ложкин 👷");
        document["answers"]![0]!["note"] = "Vedação gasta, água no piso";
        await ana.SendAsync(document);
        var id = Id(document);

        var waiting = await TextAsync(carla, id, "?timeZone=America/Sao_Paulo");
        Assert.Contains("Not reviewed yet", waiting);
        Assert.Contains("America/Sao_Paulo, UTC-03:00", waiting);
        var finished = document["finishedAt"]!.GetValue<DateTimeOffset>().ToOffset(TimeSpan.FromHours(-3));
        Assert.Contains($"{finished:HH:mm}", waiting);

        await CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{id}/approve"));

        var approved = await TextAsync(carla, id);
        foreach (var expected in new[]
                 {
                     "Caldeira nº 3, saída norte", "Failed", "Approved", "The equipment failed", ana.Technician.DisplayName,
                     "Vedação gasta, água no piso", "Rui Ложкин", "UTC", "cannot detect a phone clock", id.ToString()
                 })
            Assert.Contains(expected, approved);
        Assert.DoesNotContain("could not be drawn", approved);
    }

    [Fact]
    public async Task Report_links_the_returned_inspection_and_its_correction()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await ana.InspectAsync(equipment);
        await ana.SendAsync(first);
        await CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{Id(first)}/return",
            new { reason = "Photo is blurred", technicianId = ana.Technician.Id, dueOn = CatalogDriver.Today }));

        var returned = await TextAsync(carla, Id(first));
        Assert.Contains("Returned for correction", returned);
        Assert.Contains("Photo is blurred", returned);
        Assert.Contains("still has to send the correction", returned);

        var correction = await ana.InspectAsync(equipment, correctionOf: Id(first));
        await ana.SendAsync(correction);
        Assert.Contains($"Corrected by inspection {Id(correction)}", await TextAsync(carla, Id(first)));
        Assert.Contains($"corrects inspection {Id(first)}", await TextAsync(carla, Id(correction)));
    }

    [Fact]
    public async Task Report_fits_forty_photos_long_texts_and_no_spaces()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var checklist = await carla.ChecklistAsync(published: false);
        await carla.SaveDraftAsync(checklist, 1,
            [.. Enumerable.Range(1, 9).Select(i => CatalogDriver.PassFail($"{i} {new string('W', 190)}"))]);
        await carla.PublishAsync(checklist, 1);
        var document = await ana.InspectAsync(await carla.EquipmentAsync(new string('W', 100), checklist), failed: true);
        for (var i = 0; i < 40; i++) ana.AddPhoto(document, item: i / 5);
        ana.SignAs(document, new string('M', 100));
        document["answers"]![0]!["note"] = new string('x', 499) + "Ω";
        await ana.SendAsync(document);

        using var response = await carla.GetAsync($"/inspections/{Id(document)}/report");
        var content = await response.Content.ReadAsByteArrayAsync(Cancellation);
        using var pdf = PdfDocument.Open(content);

        Assert.Equal(41, pdf.GetPages().Sum(page => page.NumberOfImages));
        Assert.Contains(new string('x', 499) + "Ω", Text(pdf));
        Assert.InRange(content.Length, 10_000, 40 * 1024 * 1024);
        Assert.Contains("no-store", response.Headers.CacheControl?.ToString());
        Assert.Matches("^report-EQ-[0-9]{6}-[0-9a-f]{8}\\.pdf$", response.Content.Headers.ContentDisposition?.FileName);
    }

    [Fact]
    public async Task Damaged_pictures_do_not_stop_the_report()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        var photo = PhoneDriver.Sample("photo.jpg");
        photo.AsSpan(photo.Length / 2, photo.Length / 3).Clear();
        ana.AddPhoto(document, photo);
        ana.SignAs(document, "Rui Example", BrokenDrawing());
        await ana.SendAsync(document);

        Assert.Contains("Rui Example", await TextAsync(carla, Id(document)));
    }

    [Theory]
    [InlineData("")]
    [InlineData("?timeZone=")]
    [InlineData("?timeZone=Mars/Olympus")]
    [InlineData("?timeZone=../../etc/passwd")]
    [InlineData("?timeZone=/etc/localtime")]
    public async Task Unknown_time_zone_becomes_utc(string query)
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        await ana.SendAsync(document);

        Assert.Contains("UTC, UTC+00:00", await TextAsync(carla, Id(document), query));
    }

    [Fact]
    public async Task Changed_evidence_has_no_report_and_a_technician_neither()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var technician = new CatalogDriver(fixture.ClientFor(ana.Technician.FirebaseUid));
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        var photo = ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using (var arriving = await carla.GetAsync($"/inspections/{Id(document)}/report"))
            await ProblemAssert.IsAsync(arriving, HttpStatusCode.NotFound, "not_found");
        await ana.SendAsync(document);
        using (var forbidden = await technician.GetAsync($"/inspections/{Id(document)}/report"))
            await ProblemAssert.IsAsync(forbidden, HttpStatusCode.Forbidden, "role_not_allowed");
        await fixture.DeleteStoredFileAsync(Id(document), photo);
        using var changed = await carla.GetAsync($"/inspections/{Id(document)}/report");
        await ProblemAssert.IsAsync(changed, HttpStatusCode.Conflict, "evidence_changed");
    }

    /// <summary>Right size and structure, with pixels that cannot be decompressed.</summary>
    [Fact]
    public async Task Longest_reason_for_no_signature_continues_on_the_next_page()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        document["siteSignatureAbsence"] = $"a{new string('\n', 495)}last";
        await ana.SendAsync(document);

        Assert.Contains("last", await TextAsync(supervisor, Id(document)), StringComparison.Ordinal);
    }

    [Fact]
    public async Task Report_shows_what_was_sealed_even_if_the_catalog_was_changed_in_the_database()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var document = await ana.InspectAsync(equipment);
        await ana.SendAsync(document);
        var item = Guid.Parse((string)document["answers"]![0]!["itemId"]!);
        await fixture.TamperAsync("UPDATE checklist_items SET prompt = 'Forged question' WHERE id = @p0", item);
        await fixture.TamperAsync("UPDATE equipment SET code = @p1 WHERE id = @p0", equipment, $"F{Guid.NewGuid():N}"[..20]);

        var text = await TextAsync(supervisor, Id(document));
        var details = await supervisor.ReadAsync($"/inspections/{Id(document)}");

        Assert.Contains("Pin is in place", text, StringComparison.Ordinal);
        Assert.DoesNotContain("Forged question", text, StringComparison.Ordinal);
        Assert.Contains((string)document["equipment"]!["code"]!, text, StringComparison.Ordinal);
        Assert.Equal("Pin is in place", details.GetProperty("items")[0].GetProperty("prompt").GetString());
    }

    [Fact]
    public async Task Report_tells_apart_the_arrival_and_the_last_photo()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await ana.SendAsync(document);

        var text = await TextAsync(supervisor, Id(document));

        Assert.Contains("Received by the server", text, StringComparison.Ordinal);
        Assert.Contains("Complete, with every photo", text, StringComparison.Ordinal);
    }

    private static byte[] BrokenDrawing()
    {
        var drawing = PhoneDriver.Sample("site-signature.png");
        var pixels = drawing.AsSpan().IndexOf("IDAT"u8) + 4;
        drawing.AsSpan(pixels, 40).Fill(0xFF);
        return drawing;
    }

    private static async Task<string> TextAsync(CatalogDriver supervisor, Guid id, string query = "")
    {
        using var response = await supervisor.GetAsync($"/inspections/{id}/report{query}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("application/pdf", response.Content.Headers.ContentType?.MediaType);
        using var pdf = PdfDocument.Open(await response.Content.ReadAsByteArrayAsync(Cancellation));
        return Text(pdf);
    }

    private static string Text(PdfDocument pdf) => string.Concat(pdf.GetPages().Select(page => page.Text));

    private static Guid Id(JsonObject document) => document["inspectionId"]!.GetValue<Guid>();
}
