using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Access;
using InspectTrail.Api.Evidence;
using Microsoft.AspNetCore.Mvc.Testing;

namespace InspectTrail.Api.Tests;

public sealed class PhoneDriver(User technician, HttpClient client) : IDisposable
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    private readonly ECDsa key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
    private readonly Dictionary<Guid, byte[]> files = [];

    public byte[] PublicKey => key.ExportSubjectPublicKeyInfo();

    public User Technician => technician;

    public static async Task<PhoneDriver> CreateAsync(
        ApiFixture fixture, WebApplicationFactory<Program>? api = null)
    {
        var technician = await fixture.RegisterAsync(UserRole.Technician, api: api);
        var phone = new PhoneDriver(technician, fixture.ClientFor(technician.FirebaseUid, api));
        await CatalogDriver.OkAsync(phone.RegisterAsync());
        return phone;
    }

    public static byte[] Sample(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "samples", name));

    public Task<HttpResponseMessage> RegisterAsync(byte[]? publicKey = null) => client.PostAsJsonAsync(
        "/api/v1/devices", new { publicKey = publicKey ?? PublicKey, model = "Pixel 7" }, Cancellation);

    /// <summary>Answers every question with success, from what the server sent to the phone.</summary>
    public async Task<JsonObject> InspectAsync(Guid equipmentId, bool failed = false, Guid? correctionOf = null)
    {
        var data = JsonNode.Parse(await client.GetStringAsync("/api/v1/sync", Cancellation))!;
        var equipment = data["equipment"]!.AsArray().Single(e => e!["id"]!.GetValue<Guid>() == equipmentId)!;
        var checklist = data["checklists"]!.AsArray()
            .Single(c => (string)c!["checklistId"]! == (string)equipment["checklistId"]!)!;
        var assignment = correctionOf is null
            ? data["assignments"]!.AsArray().SingleOrDefault(a => a!["equipmentId"]!.GetValue<Guid>() == equipmentId)
            : data["corrections"]!.AsArray().Single(c => c!["correctionOf"]!.GetValue<Guid>() == correctionOf);
        var site = data["sites"]!.AsArray().Single(s => (string)s!["id"]! == (string)equipment["siteId"]!)!;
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
            ["formatVersion"] = 3,
            ["inspectionId"] = Guid.NewGuid(),
            ["assignmentId"] = (string?)assignment?["id"],
            ["correctionOf"] = correctionOf,
            ["equipment"] = new JsonObject
            {
                ["id"] = equipmentId,
                ["code"] = (string)equipment["code"]!,
                ["name"] = (string)equipment["name"]!,
                ["site"] = new JsonObject { ["id"] = (string)site["id"]!, ["name"] = (string)site["name"]! }
            },
            ["checklist"] = new JsonObject
            {
                ["versionId"] = (string)checklist["versionId"]!,
                ["number"] = (int)checklist["number"]!
            },
            ["technicianId"] = technician.Id,
            ["deviceKeySha256"] = P256.Fingerprint(PublicKey),
            ["startedAt"] = now.AddMinutes(-9),
            ["finishedAt"] = now,
            ["result"] = failed ? "failed" : "passed",
            ["answers"] = new JsonArray([.. answers]),
            ["siteSignature"] = null,
            ["siteSignatureAbsence"] = "The site was closed.",
            ["files"] = new JsonArray()
        };
    }

    /// <summary>What a phone sealed before the site was part of the document.</summary>
    public static void RemoveSite(JsonObject document)
    {
        document["formatVersion"] = 2;
        document["equipment"]!.AsObject().Remove("site");
    }

    public Guid AddPhoto(JsonObject document, byte[]? photo = null, int item = 0) => AddFile(
        document, (string)document["answers"]![item]!["itemId"]!, "photo", ImageCheck.Jpeg, photo ?? Sample("photo.jpg"));

    public void SignAs(JsonObject document, string name, byte[]? drawing = null)
    {
        var id = AddFile(document, null, "site_signature", ImageCheck.Png, drawing ?? Sample("site-signature.png"));
        document["siteSignature"] = new JsonObject { ["name"] = name, ["fileId"] = id };
        document["siteSignatureAbsence"] = null;
    }

    private Guid AddFile(JsonObject document, string? itemId, string kind, string type, byte[] content)
    {
        var id = Guid.NewGuid();
        files[id] = content;
        document["files"]!.AsArray().Add((JsonNode)new JsonObject
        {
            ["id"] = id,
            ["itemId"] = itemId,
            ["kind"] = kind,
            ["type"] = type,
            ["size"] = content.Length,
            ["sha256"] = P256.Fingerprint(content)
        });
        return id;
    }

    public Task<HttpResponseMessage> StoreAsync(JsonObject document) =>
        StoreAsync(document["inspectionId"]!.GetValue<Guid>(), JsonSerializer.SerializeToUtf8Bytes(document));

    public Task<HttpResponseMessage> StoreAsync(Guid id, byte[] bytes, string? signature = null) =>
        PutAsync($"/api/v1/inspections/{id}", bytes, signature ?? Convert.ToBase64String(
            key.SignData(bytes, HashAlgorithmName.SHA256, DSASignatureFormat.Rfc3279DerSequence)));

    public Task<HttpResponseMessage> StoreFileAsync(JsonObject document, Guid fileId, byte[]? content = null) =>
        PutAsync($"/api/v1/inspections/{document["inspectionId"]!.GetValue<Guid>()}/files/{fileId}",
            content ?? files[fileId]);

    private Task<HttpResponseMessage> PutAsync(string path, byte[] bytes, string? signature = null)
    {
        var request = new HttpRequestMessage(HttpMethod.Put, path) { Content = new ByteArrayContent(bytes) };
        request.Content.Headers.ContentType = new MediaTypeHeaderValue("application/octet-stream");
        if (signature is not null) request.Headers.Add("X-Signature", signature);
        return client.SendAsync(request, Cancellation);
    }

    public Task<HttpResponseMessage> CompleteAsync(JsonObject document) =>
        client.PostAsync($"/api/v1/inspections/{document["inspectionId"]!.GetValue<Guid>()}/complete", null, Cancellation);

    public async Task<string[]> SendAsync(JsonObject document)
    {
        var stored = await CatalogDriver.OkAsync(StoreAsync(document));
        foreach (var missing in stored.GetProperty("missingFiles").EnumerateArray())
            await CatalogDriver.OkAsync(StoreFileAsync(document, missing.GetGuid()));
        var state = await CatalogDriver.OkAsync(CompleteAsync(document));
        Assert.Equal("submitted", state.GetProperty("status").GetString());
        return [.. state.GetProperty("flags").EnumerateArray().Select(flag => flag.GetString()!)];
    }

    public Task<HttpResponseMessage> KeepAddressAsync(string installationId) => client.PutAsJsonAsync(
        "/api/v1/notifications/phone", new { installationId }, Cancellation);

    public Task<HttpResponseMessage> ForgetAddressAsync(string installationId) => client.PostAsJsonAsync(
        "/api/v1/notifications/phone/forget", new { installationId }, Cancellation);

    public Task<JsonElement> ReadDataAsync() =>
        client.GetFromJsonAsync<JsonElement>("/api/v1/sync", Cancellation);

    public Task<HttpResponseMessage> DownloadAsync(string? knownVersion = null)
    {
        var request = new HttpRequestMessage(HttpMethod.Get, "/api/v1/sync");
        if (knownVersion is not null) request.Headers.TryAddWithoutValidation("If-None-Match", knownVersion);
        return client.SendAsync(request, Cancellation);
    }

    public void Dispose()
    {
        key.Dispose();
        client.Dispose();
    }
}
