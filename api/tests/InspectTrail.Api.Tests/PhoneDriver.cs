using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class PhoneDriver(User technician, HttpClient client) : IDisposable
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    public User Technician => technician;

    public static async Task<PhoneDriver> CreateAsync(ApiFixture fixture)
    {
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        return new PhoneDriver(technician, fixture.ClientFor(technician.FirebaseUid));
    }

    /// <summary>Answers every question with success, from what the server sent to the phone.</summary>
    public async Task<JsonObject> InspectAsync(Guid equipmentId, bool failed = false)
    {
        var data = JsonNode.Parse(await client.GetStringAsync("/api/v1/sync", Cancellation))!;
        var equipment = data["equipment"]!.AsArray().Single(e => e!["id"]!.GetValue<Guid>() == equipmentId)!;
        var checklist = data["checklists"]!.AsArray()
            .Single(c => (string)c!["checklistId"]! == (string)equipment["checklistId"]!)!;
        var assignment = data["assignments"]!.AsArray()
            .SingleOrDefault(a => a!["equipmentId"]!.GetValue<Guid>() == equipmentId);
        var now = DateTimeOffset.UtcNow;
        var answers = checklist["items"]!.AsArray().Select(item => (JsonNode)new JsonObject
        {
            ["itemId"] = (string)item!["id"]!,
            ["prompt"] = (string)item["prompt"]!,
            ["value"] = (string)item["kind"]! switch
            {
                "pass_fail" => failed ? "fail" : "pass",
                "number" => "12.5",
                _ => "SN-4471"
            },
            ["notApplicable"] = false,
            ["note"] = "",
            ["failed"] = failed && (string)item["kind"]! == "pass_fail"
        });
        return new JsonObject
        {
            ["formatVersion"] = 1,
            ["inspectionId"] = Guid.NewGuid(),
            ["assignmentId"] = (string?)assignment?["id"],
            ["equipment"] = new JsonObject
            {
                ["id"] = equipmentId,
                ["code"] = (string)equipment["code"]!,
                ["name"] = (string)equipment["name"]!
            },
            ["checklist"] = new JsonObject
            {
                ["versionId"] = (string)checklist["versionId"]!,
                ["number"] = (int)checklist["number"]!
            },
            ["technicianId"] = technician.Id,
            ["startedAt"] = now.AddMinutes(-9),
            ["finishedAt"] = now,
            ["result"] = failed ? "failed" : "passed",
            ["answers"] = new JsonArray([.. answers])
        };
    }

    public Task<HttpResponseMessage> StoreAsync(JsonObject document) =>
        StoreAsync(document["inspectionId"]!.GetValue<Guid>(), JsonSerializer.SerializeToUtf8Bytes(document));

    public Task<HttpResponseMessage> StoreAsync(Guid id, byte[] bytes)
    {
        var content = new ByteArrayContent(bytes);
        content.Headers.ContentType = new MediaTypeHeaderValue("application/octet-stream");
        return client.PutAsync($"/api/v1/inspections/{id}", content, Cancellation);
    }

    public Task<HttpResponseMessage> CompleteAsync(JsonObject document) =>
        client.PostAsync($"/api/v1/inspections/{document["inspectionId"]!.GetValue<Guid>()}/complete", null, Cancellation);

    public async Task<string[]> SendAsync(JsonObject document)
    {
        await CatalogDriver.OkAsync(StoreAsync(document));
        var state = await CatalogDriver.OkAsync(CompleteAsync(document));
        Assert.Equal("submitted", state.GetProperty("status").GetString());
        return [.. state.GetProperty("flags").EnumerateArray().Select(flag => flag.GetString()!)];
    }

    public Task<HttpResponseMessage> DownloadAsync(string? knownVersion = null)
    {
        var request = new HttpRequestMessage(HttpMethod.Get, "/api/v1/sync");
        if (knownVersion is not null) request.Headers.TryAddWithoutValidation("If-None-Match", knownVersion);
        return client.SendAsync(request, Cancellation);
    }

    public void Dispose() => client.Dispose();
}
