using System.Net;
using System.Text.Json;
using System.Xml.Linq;
using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class CatalogTests(ApiFixture fixture)
{
    [Theory]
    [InlineData("/sites")]
    [InlineData("/equipment")]
    [InlineData("/checklists")]
    [InlineData("/assignments")]
    public async Task Technician_does_not_manage_the_catalog(string path)
    {
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        using var api = new CatalogDriver(fixture.ClientFor(technician.FirebaseUid));

        using var read = await api.GetAsync(path);
        using var write = await api.PostAsync(path, new { name = "Intruder" });

        await ProblemAssert.IsAsync(read, HttpStatusCode.Forbidden, "role_not_allowed");
        await ProblemAssert.IsAsync(write, HttpStatusCode.Forbidden, "role_not_allowed");
    }

    [Fact]
    public async Task Equipment_gets_a_unique_code_that_survives_changes()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var checklist = await api.ChecklistAsync();
        var ids = await Task.WhenAll(Enumerable.Range(0, 5)
            .Select(i => api.EquipmentAsync($"Extinguisher {i}", checklist)));

        var before = await FindAllAsync(api, ids);
        Assert.Equal(5, before.Select(Code).Distinct().Count());
        Assert.All(before, e => Assert.Matches("^EQ-[0-9]{6}$", Code(e)));

        var changed = await CatalogDriver.OkAsync(api.PatchAsync($"/equipment/{ids[0]}",
            new { name = "  Moved extinguisher ", active = false, code = "EQ-999999" }));
        Assert.Equal(Code(before.Single(e => Id(e) == ids[0])), Code(changed));
        Assert.Equal("Moved extinguisher", changed.GetProperty("name").GetString());
        Assert.False(changed.GetProperty("active").GetBoolean());
    }

    [Fact]
    public async Task Site_changes_only_the_fields_that_were_sent()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.SiteAsync("Old name");

        var site = await CatalogDriver.OkAsync(api.PatchAsync($"/sites/{id}", new { name = "New name" }));

        Assert.Equal("New name", site.GetProperty("name").GetString());
        Assert.Equal("12 Quay Street", site.GetProperty("address").GetString());
    }

    [Fact]
    public async Task Invalid_fields_are_named_in_the_answer()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        using var site = await api.PostAsync("/sites", new { name = " ", address = new string('x', 201) });
        using var equipment = await api.PostAsync("/equipment",
            new { name = "Line\nbreak", siteId = Guid.NewGuid() });

        Assert.Equal(["address", "name"], await FieldsAsync(site));
        Assert.Equal(["checklistId", "name", "siteId"], await FieldsAsync(equipment));
    }

    [Fact]
    public async Task Unknown_records_are_not_found()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = Guid.NewGuid();
        foreach (var request in new[]
                 {
                     api.PatchAsync($"/sites/{id}", new { name = "A" }),
                     api.PatchAsync($"/equipment/{id}", new { name = "A" }),
                     api.GetAsync($"/equipment/{id}/label"),
                     api.GetAsync($"/checklists/{id}"),
                     api.PostAsync($"/checklists/{id}/publish", new { version = 1 }),
                     api.PostAsync($"/assignments/{id}/cancel")
                 })
        {
            using var response = await request;
            await ProblemAssert.IsAsync(response, HttpStatusCode.NotFound, "not_found");
        }
    }

    [Fact]
    public async Task Label_is_valid_and_treats_names_as_text()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        const string name = "Pump <script>alert(1)</script> & \"valve\" with a very long description";
        var id = await api.EquipmentAsync(name, site: await api.SiteAsync("Nørth & Søn"));
        var code = Code((await FindAllAsync(api, [id])).Single());

        using var response = await api.GetAsync($"/equipment/{id}/label");
        var content = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);
        var label = XDocument.Parse(content).Root!;

        Assert.Equal("image/svg+xml", response.Content.Headers.ContentType?.MediaType);
        Assert.DoesNotContain(label.Descendants(), e => e.Name.LocalName == "script");
        Assert.Contains(label.Descendants(), e => e.Value == code);
        Assert.Contains(label.Descendants(), e => e.Value == "Nørth & Søn");
    }

    private static async Task<List<JsonElement>> FindAllAsync(CatalogDriver api, Guid[] ids) =>
        [.. (await api.ReadAsync("/equipment")).EnumerateArray().Where(e => ids.Contains(Id(e)))];

    private static async Task<string[]> FieldsAsync(HttpResponseMessage response)
    {
        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "validation_failed");
        var body = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);
        using var problem = JsonDocument.Parse(body);
        return [.. problem.RootElement.GetProperty("errors").EnumerateObject().Select(e => e.Name).Order()];
    }

    private static Guid Id(JsonElement element) => element.GetProperty("id").GetGuid();
    private static string Code(JsonElement element) => element.GetProperty("code").GetString()!;
}
