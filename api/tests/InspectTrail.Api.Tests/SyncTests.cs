using System.Net;
using System.Text.Json;
using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class SyncTests(ApiFixture fixture)
{
    [Fact]
    public async Task Technician_downloads_only_the_own_open_assignments()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var ana = await fixture.RegisterAsync(UserRole.Technician);
        var bruno = await fixture.RegisterAsync(UserRole.Technician);
        var later = await AssignAsync(supervisor, ana.Id, CatalogDriver.Today.AddDays(3));
        var sooner = await AssignAsync(supervisor, ana.Id);
        await AssignAsync(supervisor, bruno.Id);
        var cancelled = await AssignAsync(supervisor, ana.Id);
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{cancelled}/cancel"));

        using var phone = new CatalogDriver(fixture.ClientFor(ana.FirebaseUid));
        var data = await phone.ReadAsync("/sync");

        Assert.Equal(ana.Id, data.GetProperty("technicianId").GetGuid());
        Assert.Equal([sooner, later], Ids(data, "assignments"));
    }

    [Fact]
    public async Task Download_has_everything_needed_to_inspect_any_active_equipment()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var site = await supervisor.SiteAsync("Offline site");
        var checklist = await supervisor.ChecklistAsync();
        var equipment = await supervisor.EquipmentAsync("Scanned", checklist, site);
        var inactive = await supervisor.EquipmentAsync("Retired", checklist, site);
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/equipment/{inactive}", new { active = false }));

        using var phone = await PhoneAsync();
        var data = await phone.ReadAsync("/sync");

        var downloaded = Find(data, "equipment", "id", equipment);
        Assert.Matches(@"^EQ-\d{6}$", downloaded.GetProperty("code").GetString());
        Assert.Equal(site, downloaded.GetProperty("siteId").GetGuid());
        Assert.Equal("12 Quay Street", Find(data, "sites", "id", site).GetProperty("address").GetString());
        Assert.Equal(1, Find(data, "checklists", "checklistId", checklist).GetProperty("items").GetArrayLength());
        Assert.DoesNotContain(inactive, Ids(data, "equipment"));
    }

    [Fact]
    public async Task Equipment_deactivated_after_the_assignment_is_still_downloaded_by_its_technician()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var ana = await fixture.RegisterAsync(UserRole.Technician);
        var equipment = await supervisor.EquipmentAsync();
        await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, ana.Id));
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/equipment/{equipment}", new { active = false }));

        using var own = new CatalogDriver(fixture.ClientFor(ana.FirebaseUid));
        using var other = await PhoneAsync();

        Assert.Contains(equipment, Ids(await own.ReadAsync("/sync"), "equipment"));
        Assert.DoesNotContain(equipment, Ids(await other.ReadAsync("/sync"), "equipment"));
    }

    [Fact]
    public async Task Only_the_newest_published_version_is_downloaded()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var checklist = await supervisor.ChecklistAsync();
        await supervisor.SaveDraftAsync(checklist, 2, CatalogDriver.PassFail("Second text"));
        await supervisor.PublishAsync(checklist, 2);
        await supervisor.SaveDraftAsync(checklist, 3, CatalogDriver.PassFail("Unfinished text"));
        await supervisor.EquipmentAsync(checklist: checklist);
        var unpublished = await supervisor.ChecklistAsync(published: false);
        await supervisor.EquipmentAsync(checklist: unpublished);

        using var phone = await PhoneAsync();
        var data = await phone.ReadAsync("/sync");

        var version = Find(data, "checklists", "checklistId", checklist);
        Assert.Equal(2, version.GetProperty("number").GetInt32());
        Assert.Equal("Second text", version.GetProperty("items")[0].GetProperty("prompt").GetString());
        Assert.DoesNotContain(data.GetProperty("checklists").EnumerateArray(),
            c => c.GetProperty("checklistId").GetGuid() == unpublished);
    }

    [Fact]
    public async Task Supervisor_does_not_download_phone_data()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var response = await supervisor.GetAsync("/sync");
        await ProblemAssert.IsAsync(response, HttpStatusCode.Forbidden, "role_not_allowed");
    }

    private async Task<CatalogDriver> PhoneAsync() =>
        new(fixture.ClientFor((await fixture.RegisterAsync(UserRole.Technician)).FirebaseUid));

    private static async Task<Guid> AssignAsync(CatalogDriver api, Guid technician, DateOnly? dueOn = null) =>
        await CatalogDriver.CreatedIdAsync(api.AssignAsync(await api.EquipmentAsync(), technician, dueOn));

    private static IEnumerable<Guid> Ids(JsonElement data, string list) =>
        data.GetProperty(list).EnumerateArray().Select(item => item.GetProperty("id").GetGuid());

    private static JsonElement Find(JsonElement data, string list, string key, Guid id) =>
        Assert.Single(data.GetProperty(list).EnumerateArray(), item => item.GetProperty(key).GetGuid() == id);
}
