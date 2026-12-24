using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using InspectTrail.Api.Access;
using Microsoft.AspNetCore.Mvc.Testing;

namespace InspectTrail.Api.Tests;

public sealed class CatalogDriver(HttpClient client) : IDisposable
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    public static DateOnly Today => DateOnly.FromDateTime(DateTime.UtcNow);

    public static async Task<CatalogDriver> ForSupervisorAsync(
        ApiFixture fixture, WebApplicationFactory<Program>? api = null) =>
        new(fixture.ClientFor((await fixture.RegisterAsync(UserRole.Supervisor, api: api)).FirebaseUid, api));

    public static object PassFail(string prompt, Guid? itemKey = null, bool critical = false, bool photo = false) =>
        new { itemKey, prompt, kind = "pass_fail", required = true, critical, photoOnFailure = photo };

    public Task<HttpResponseMessage> PostAsync(string path, object? body = null) =>
        client.PostAsJsonAsync($"/api/v1{path}", body ?? new { }, Cancellation);

    public Task<HttpResponseMessage> PutAsync(string path, object body) =>
        client.PutAsJsonAsync($"/api/v1{path}", body, Cancellation);

    public Task<HttpResponseMessage> PatchAsync(string path, object body) =>
        client.PatchAsJsonAsync($"/api/v1{path}", body, Cancellation);

    public Task<HttpResponseMessage> GetAsync(string path) => client.GetAsync($"/api/v1{path}", Cancellation);

    public Task<JsonElement> ReadAsync(string path) =>
        client.GetFromJsonAsync<JsonElement>($"/api/v1{path}", Cancellation);

    public async Task<Guid> SiteAsync(string name = "Harbor Warehouse") =>
        await CreatedIdAsync(PostAsync("/sites", new { name, address = "12 Quay Street" }));

    public async Task<Guid> ChecklistAsync(bool published = true)
    {
        var id = await CreatedIdAsync(PostAsync("/checklists", new { name = "Fire extinguisher" }));
        if (!published) return id;
        await SaveDraftAsync(id, 1, PassFail("Pin is in place"));
        await PublishAsync(id, 1);
        return id;
    }

    public async Task<JsonElement> SaveDraftAsync(Guid checklist, int version, params object[] items) =>
        await OkAsync(PutAsync($"/checklists/{checklist}/draft",
            new { version, revision = await RevisionAsync(checklist), items }));

    public async Task<JsonElement> PublishAsync(Guid checklist, int version) =>
        await OkAsync(PostAsync($"/checklists/{checklist}/publish",
            new { version, revision = await RevisionAsync(checklist) }));

    public async Task<string?> RevisionAsync(Guid checklist) =>
        (await ReadAsync($"/checklists/{checklist}")).GetProperty("draftRevision").GetString();

    public async Task<Guid> EquipmentAsync(string name = "Extinguisher", Guid? checklist = null, Guid? site = null) =>
        await CreatedIdAsync(PostAsync("/equipment", new
        {
            name,
            siteId = site ?? await SiteAsync(),
            checklistId = checklist ?? await ChecklistAsync()
        }));

    public Task<HttpResponseMessage> AssignAsync(Guid equipment, Guid technician, DateOnly? dueOn = null) =>
        PostAsync("/assignments", new { equipmentId = equipment, technicianId = technician, dueOn = dueOn ?? Today });

    public static async Task<Guid> CreatedIdAsync(Task<HttpResponseMessage> request)
    {
        using var response = await request;
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<JsonElement>(Cancellation)).GetProperty("id").GetGuid();
    }

    public static async Task<JsonElement> OkAsync(Task<HttpResponseMessage> request)
    {
        using var response = await request;
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        return await response.Content.ReadFromJsonAsync<JsonElement>(Cancellation);
    }

    public void Dispose() => client.Dispose();
}
