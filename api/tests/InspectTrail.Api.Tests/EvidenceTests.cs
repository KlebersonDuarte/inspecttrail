using System.Diagnostics;
using System.IO.Compression;
using System.Net;
using System.Net.Http.Json;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Inspections;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace InspectTrail.Api.Tests;

public sealed class EvidenceTests(ApiFixture fixture)
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Fact]
    public async Task Photos_and_signature_reach_the_supervisor_as_they_were_taken()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync(), failed: true);
        var photo = ana.AddPhoto(document);
        ana.SignAs(document, "Rui Example");

        await ana.SendAsync(document);

        using var response = await supervisor.GetAsync($"/inspections/{Id(document)}/files/{photo}");
        Assert.Equal("image/jpeg", response.Content.Headers.ContentType?.MediaType);
        Assert.Contains("no-store", response.Headers.CacheControl?.ToString());
        Assert.Equal(PhoneDriver.Sample("photo.jpg"), await response.Content.ReadAsByteArrayAsync(Cancellation));
        var seal = (await supervisor.ReadAsync($"/inspections/{Id(document)}")).GetProperty("seal");
        Assert.Equal(JsonValueKind.Null, seal.GetProperty("problem").ValueKind);
        Assert.NotEqual(0, seal.GetProperty("receipt").GetInt64());
    }

    [Fact]
    public async Task Sending_continues_with_the_photos_that_are_missing()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var first = ana.AddPhoto(document);
        var second = ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using (var early = await ana.CompleteAsync(document))
            await ProblemAssert.IsAsync(early, HttpStatusCode.Conflict, "files_missing");
        await CatalogDriver.OkAsync(ana.StoreFileAsync(document, first));
        var repeated = await CatalogDriver.OkAsync(ana.StoreAsync(document));
        Assert.Equal([second], repeated.GetProperty("missingFiles").EnumerateArray().Select(id => id.GetGuid()));
        await CatalogDriver.OkAsync(ana.StoreFileAsync(document, first));
        var last = await CatalogDriver.OkAsync(ana.StoreFileAsync(document, second));
        Assert.Empty(last.GetProperty("missingFiles").EnumerateArray());

        Assert.Empty(await ana.SendAsync(document));
    }

    [Fact]
    public async Task Photo_lost_by_the_storage_is_asked_for_again_before_the_receipt()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var photo = ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        await CatalogDriver.OkAsync(ana.StoreFileAsync(document, photo));
        await fixture.DeleteStoredFileAsync(Id(document), photo);

        using (var early = await ana.CompleteAsync(document))
            await ProblemAssert.IsAsync(early, HttpStatusCode.Conflict, "files_missing");
        var repeated = await CatalogDriver.OkAsync(ana.StoreAsync(document));

        Assert.Equal([photo], repeated.GetProperty("missingFiles").EnumerateArray().Select(id => id.GetGuid()));
        Assert.Empty(await ana.SendAsync(document));
        Assert.Empty(await ProblemsAsync(document));
    }

    [Fact]
    public async Task Inspection_waiting_for_photos_is_shown_to_the_supervisor()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync("Boiler"), failed: true);
        var first = ana.AddPhoto(document);
        ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        await CatalogDriver.OkAsync(ana.StoreFileAsync(document, first));

        var arriving = await FindArrivingAsync(supervisor, document);
        Assert.Equal(("Boiler", "failed", 1, false), (
            arriving!.Value.GetProperty("equipmentName").GetString(), arriving.Value.GetProperty("result").GetString(),
            arriving.Value.GetProperty("missingFiles").GetInt32(), arriving.Value.GetProperty("phoneBlocked").GetBoolean()));
        await ana.SendAsync(document);
        Assert.Null(await FindArrivingAsync(supervisor, document));
    }

    [Fact]
    public async Task Inspection_stopped_by_a_deactivated_account_says_so()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        Assert.False((await FindArrivingAsync(supervisor, document))!.Value.GetProperty("technicianInactive").GetBoolean());

        await fixture.TamperAsync("UPDATE users SET active = false WHERE id = @p0", ana.Technician.Id);

        Assert.True((await FindArrivingAsync(supervisor, document))!.Value.GetProperty("technicianInactive").GetBoolean());
    }

    [Fact]
    public async Task Repeated_completion_returns_the_same_receipt()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        var answers = await Task.WhenAll(Enumerable.Range(0, 6)
            .Select(_ => CatalogDriver.OkAsync(ana.CompleteAsync(document))));
        var stored = await CatalogDriver.OkAsync(ana.StoreAsync(document));

        var receipts = answers.Append(stored).Select(a => a.GetProperty("receipt").GetRawText()).Distinct();
        var receipt = JsonDocument.Parse(Assert.Single(receipts)).RootElement;
        var content = receipt.GetProperty("content").GetBytesFromBase64();
        var pem = await fixture.Api.CreateClient().GetStringAsync("/.well-known/inspecttrail-key.pem", Cancellation);
        using var key = ECDsa.Create();
        key.ImportFromPem(pem);
        Assert.True(key.VerifyData(content, receipt.GetProperty("signature").GetBytesFromBase64(),
            HashAlgorithmName.SHA256, DSASignatureFormat.Rfc3279DerSequence));
        Assert.Equal(P256.Fingerprint(JsonSerializer.SerializeToUtf8Bytes(document)),
            ReceiptContent.Read(content)!.DocumentSha256);
    }

    [Fact]
    public async Task Receipts_name_nobody()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        ana.SignAs(document, "Rui Example");
        await ana.SendAsync(document);

        var state = await CatalogDriver.OkAsync(ana.CompleteAsync(document));
        var content = Encoding.UTF8.GetString(state.GetProperty("receipt").GetProperty("content").GetBytesFromBase64());

        Assert.DoesNotContain("Rui", content);
        Assert.DoesNotContain(ana.Technician.Id.ToString(), content);
    }

    [Fact]
    public async Task Simultaneous_inspections_form_one_chain()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var documents = await Task.WhenAll(Enumerable.Range(0, 12).Select(_ => ana.InspectAsync(equipment)));

        await Task.WhenAll(documents.Select(ana.SendAsync));

        await fixture.InDatabaseAsync(async db =>
        {
            var sent = documents.Select(Id).ToList();
            var first = await db.Receipts.Where(r => sent.Contains(r.InspectionId)).MinAsync(r => r.Sequence, Cancellation);
            var chain = await db.Receipts.Where(r => r.Sequence >= first).OrderBy(r => r.Sequence)
                .Select(r => new { r.Sequence, r.Sha256, r.PreviousSha256 }).ToListAsync(Cancellation);
            Assert.True(chain.Count >= sent.Count);
            Assert.All(chain.Index(), item => Assert.Equal(first + item.Index, item.Item.Sequence));
            Assert.All(chain.Zip(chain.Skip(1)), pair => Assert.Equal(pair.First.Sha256, pair.Second.PreviousSha256));
        });
    }

    [Fact]
    public async Task Failed_item_that_needs_a_photo_is_refused_without_it()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var checklist = await supervisor.ChecklistAsync(published: false);
        await supervisor.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Hose is intact", photo: true));
        await supervisor.PublishAsync(checklist, 1);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync(checklist: checklist), failed: true);
        using (var refused = await ana.StoreAsync(document))
            await ProblemAssert.IsAsync(refused, HttpStatusCode.UnprocessableEntity, "required_photo_missing");

        ana.AddPhoto(document);
        Assert.Empty(await ana.SendAsync(document));
    }

    public static TheoryData<string, string> WrongFiles => new()
    {
        { "id", "same" },
        { "itemId", "null" },
        { "itemId", "\"0199f000-0000-7000-8000-000000000000\"" },
        { "kind", "\"site_signature\"" },
        { "type", "\"image/png\"" },
        { "size", "0" },
        { "size", "5242881" },
        { "sha256", "\"ABCDEF\"" }
    };

    [Theory]
    [MemberData(nameof(WrongFiles))]
    public async Task Inconsistent_list_of_photos_is_refused(string field, string value)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var first = ana.AddPhoto(document);
        ana.AddPhoto(document);
        document["files"]![1]![field] = value == "same" ? first : JsonNode.Parse(value);

        using var response = await ana.StoreAsync(document);

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    [Fact]
    public async Task More_photos_than_the_limit_are_refused()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        for (var i = 0; i < 6; i++) ana.AddPhoto(document);

        using var response = await ana.StoreAsync(document);

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    public static TheoryData<string> BrokenPhotos =>
        ["location", "comment", "header", "thumbnail", "text", "cut", "extra", "png", "empty-after-start", "no-size", "huge"];

    [Theory]
    [MemberData(nameof(BrokenPhotos))]
    public async Task Photo_with_hidden_data_or_that_is_not_a_photo_is_refused(string problem)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var photo = PhoneDriver.Sample("photo.jpg");
        var size = photo.AsSpan().IndexOf<byte>([0xFF, 0xC0]);
        byte[] content = problem switch
        {
            "location" => [0xFF, 0xD8, 0xFF, 0xE1, 0, 8, .. "Exif\0\0"u8, .. photo[2..]],
            "header" => [0xFF, 0xD8, 0xFF, 0xE0, 0, 16, .. "GPS -23.5,-46."u8, .. photo[2..]],
            "thumbnail" => [0xFF, 0xD8, 0xFF, 0xE0, 0, 19, .. "JFIF\0"u8, 1, 1, 0, 0, 1, 0, 1, 1, 1, .. "Rui"u8, .. photo[2..]],
            "comment" => [0xFF, 0xD8, 0xFF, 0xFE, 0, 5, .. "Rui"u8, .. photo[2..]],
            "text" => [.. "<svg onload='alert(1)'>"u8],
            "cut" => photo[..^2],
            "extra" => [.. photo, .. "PK\u0003\u0004"u8],
            "png" => PhoneDriver.Sample("site-signature.png"),
            "empty-after-start" => [0xFF, 0xD8],
            "no-size" => [.. photo[..size], .. photo[(size + 19)..]],
            _ => [.. photo[..(size + 5)], 0xFF, 0xFF, 0xFF, 0xFF, .. photo[(size + 9)..]]
        };
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var id = ana.AddPhoto(document, content);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using var response = await ana.StoreFileAsync(document, id);

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity,
            problem is "location" or "comment" or "header" or "thumbnail" ? "metadata_present" : "unsupported_file");
        using var completed = await ana.CompleteAsync(document);
        await ProblemAssert.IsAsync(completed, HttpStatusCode.Conflict, "files_missing");
    }

    [Fact]
    public async Task Signature_with_hidden_text_is_refused()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var drawing = PhoneDriver.Sample("site-signature.png");
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        ana.SignAs(document, "Rui Example", [.. drawing[..33], 0, 0, 0, 3, .. "tEXtRui"u8, 0, 0, 0, 0, .. drawing[33..]]);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using var response = await ana.StoreFileAsync(document, document["files"]![0]!["id"]!.GetValue<Guid>());

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "metadata_present");
    }

    [Fact]
    public async Task Photo_changed_on_the_way_or_from_somewhere_else_is_refused()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var id = ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        var photo = PhoneDriver.Sample("photo.jpg");

        using (var changed = await ana.StoreFileAsync(document, id, [.. photo[..^3], 1, 0xFF, 0xD9]))
            await ProblemAssert.IsAsync(changed, HttpStatusCode.UnprocessableEntity, "hash_mismatch");
        using (var large = await ana.StoreFileAsync(document, id, new byte[5 * 1024 * 1024 + 1]))
            await ProblemAssert.IsAsync(large, HttpStatusCode.RequestEntityTooLarge, "file_too_large");
        using (var other = await ana.StoreFileAsync(document, Guid.NewGuid(), photo))
            await ProblemAssert.IsAsync(other, HttpStatusCode.NotFound, "not_found");
        using (var stolen = await bruno.StoreFileAsync(document, id, photo))
            await ProblemAssert.IsAsync(stolen, HttpStatusCode.NotFound, "not_found");
        using var early = await supervisor.GetAsync($"/inspections/{Id(document)}/files/{id}");
        await ProblemAssert.IsAsync(early, HttpStatusCode.NotFound, "not_found");
    }

    [Fact]
    public async Task Seal_must_come_from_the_registered_phone_of_that_technician()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var bytes = JsonSerializer.SerializeToUtf8Bytes(document);

        foreach (var signature in new[] { "", "not base64", Convert.ToBase64String(new byte[70]), new string('A', 5000) })
        {
            using var refused = await ana.StoreAsync(Id(document), bytes, signature);
            await ProblemAssert.IsAsync(refused, HttpStatusCode.UnprocessableEntity, "invalid_signature");
        }

        document["deviceKeySha256"] = P256.Fingerprint(bruno.PublicKey);
        using (var other = await ana.StoreAsync(document))
            await ProblemAssert.IsAsync(other, HttpStatusCode.Conflict, "device_unknown");
        await CatalogDriver.OkAsync(ana.RegisterAsync(bruno.PublicKey));
        using var forged = await ana.StoreAsync(document);
        await ProblemAssert.IsAsync(forged, HttpStatusCode.UnprocessableEntity, "invalid_signature");
    }

    [Fact]
    public async Task Only_a_valid_key_is_registered_and_only_once()
    {
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var larger = ECDsa.Create(ECCurve.NamedCurves.nistP384);
        var outside = (byte[])ana.PublicKey.Clone();
        outside[^1] ^= 1;
        foreach (var key in new[] { [], new byte[91], larger.ExportSubjectPublicKeyInfo(), outside })
        {
            using var refused = await ana.RegisterAsync(key);
            await ProblemAssert.IsAsync(refused, HttpStatusCode.UnprocessableEntity, "validation_failed");
        }

        using var phone = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        var registered = await Task.WhenAll(Enumerable.Range(0, 6)
            .Select(_ => CatalogDriver.OkAsync(ana.RegisterAsync(phone.ExportSubjectPublicKeyInfo()))));
        Assert.Single(registered.Select(d => d.GetProperty("id").GetGuid()).Distinct());
    }

    [Fact]
    public async Task Blocked_phone_sends_nothing_until_it_is_restored()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var received = await ana.InspectAsync(equipment);
        var photo = ana.AddPhoto(received);
        await CatalogDriver.OkAsync(ana.StoreAsync(received));
        var device = (await supervisor.ReadAsync("/devices")).EnumerateArray()
            .Single(d => d.GetProperty("technicianId").GetGuid() == ana.Technician.Id).GetProperty("id").GetGuid();

        var revoked = await CatalogDriver.OkAsync(supervisor.PostAsync($"/devices/{device}/revoke"));
        Assert.NotEqual(JsonValueKind.Null, revoked.GetProperty("revokedAt").ValueKind);
        foreach (var attempt in new[]
                 {
                     ana.StoreAsync(await ana.InspectAsync(equipment)), ana.StoreFileAsync(received, photo),
                     ana.CompleteAsync(received)
                 })
        {
            using var refused = await attempt;
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Forbidden, "device_revoked");
        }

        await CatalogDriver.OkAsync(ana.RegisterAsync());
        using (var still = await ana.CompleteAsync(received))
            await ProblemAssert.IsAsync(still, HttpStatusCode.Forbidden, "device_revoked");
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/devices/{device}/restore"));
        Assert.Empty(await ana.SendAsync(received));
    }

    [Fact]
    public async Task New_key_of_someone_with_a_blocked_phone_waits_for_the_supervisor()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var cleared = new PhoneDriver(ana.Technician, fixture.ClientFor(ana.Technician.FirebaseUid));
        var blocked = Assert.Single(await DevicesAsync(supervisor, ana)).GetProperty("id").GetGuid();
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/devices/{blocked}/revoke"));

        await CatalogDriver.OkAsync(cleared.RegisterAsync());

        var document = await cleared.InspectAsync(await supervisor.EquipmentAsync());
        using (var refused = await cleared.StoreAsync(document))
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Forbidden, "device_revoked");
        var waiting = Assert.Single(await DevicesAsync(supervisor, ana), d => d.GetProperty("waitsForAcceptance").GetBoolean());
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/devices/{waiting.GetProperty("id").GetGuid()}/restore"));
        await CatalogDriver.OkAsync(cleared.RegisterAsync());
        Assert.Empty(await cleared.SendAsync(document));
    }

    [Fact]
    public async Task Keys_cannot_be_registered_without_end()
    {
        using var ana = await PhoneDriver.CreateAsync(fixture);
        for (var i = 0; i < 49; i++) await CatalogDriver.OkAsync(ana.RegisterAsync(NewKey()));

        using var refused = await ana.RegisterAsync(NewKey());

        await ProblemAssert.IsAsync(refused, HttpStatusCode.TooManyRequests, "too_many_devices");
        await CatalogDriver.OkAsync(ana.RegisterAsync());
    }

    [Fact]
    public async Task Each_role_reaches_only_its_part_of_the_evidence()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var technician = new CatalogDriver(fixture.ClientFor(ana.Technician.FirebaseUid));
        var id = Guid.NewGuid();

        foreach (var attempt in new[]
                 {
                     technician.GetAsync($"/inspections/{id}/package"), technician.GetAsync("/devices"),
                     technician.GetAsync("/inspections/arriving"), technician.PostAsync($"/assignments/{id}/reopen"),
                     technician.GetAsync($"/inspections/{id}/files/{id}"), technician.PostAsync($"/devices/{id}/revoke"),
                     supervisor.PostAsync("/devices"), supervisor.PutAsync($"/inspections/{id}/files/{id}", new { })
                 })
        {
            using var refused = await attempt;
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Forbidden, "role_not_allowed");
        }

        using var package = await supervisor.GetAsync($"/inspections/{id}/package");
        await ProblemAssert.IsAsync(package, HttpStatusCode.NotFound, "not_found");
    }

    [Fact]
    public async Task Storage_outage_asks_to_try_again_and_loses_nothing()
    {
        await using var broken = fixture.CreateApi(
            storageConnection: "UseDevelopmentStorage=true;DevelopmentStorageProxyUri=http://127.0.0.1:1",
            tokens: new ApiFixture.FakeTokenVerifier());
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var offline = broken.CreateClient();
        offline.DefaultRequestHeaders.Authorization = new("Bearer", ana.Technician.FirebaseUid);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var photo = ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using var refused = await offline.PutAsync($"/api/v1/inspections/{Id(document)}/files/{photo}",
            new ByteArrayContent(PhoneDriver.Sample("photo.jpg")), Cancellation);

        await ProblemAssert.IsAsync(refused, HttpStatusCode.ServiceUnavailable, "storage_unavailable");
        Assert.Empty(await ana.SendAsync(document));
    }

    [Fact]
    public async Task Package_has_everything_that_a_verifier_needs()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var photo = ana.AddPhoto(document);
        ana.SignAs(document, "Rui Example");
        await ana.SendAsync(document);

        using var response = await supervisor.GetAsync($"/inspections/{Id(document)}/package");
        Assert.Equal("application/zip", response.Content.Headers.ContentType?.MediaType);
        Assert.Matches("^evidence-EQ-[0-9]{6}-[0-9a-f]{8}\\.zip$", response.Content.Headers.ContentDisposition?.FileName);
        await using var archive = new ZipArchive(await response.Content.ReadAsStreamAsync(Cancellation));

        var signature = document["siteSignature"]!["fileId"]!.GetValue<Guid>();
        Assert.Equal(
            new[]
            {
                "inspection.json", "inspection.sig", "device-key.pem", "receipt.json", "receipt.sig",
                $"files/{photo}", $"files/{signature}"
            }.Order(StringComparer.Ordinal),
            archive.Entries.Select(e => e.FullName).Order(StringComparer.Ordinal));
        using var content = new MemoryStream();
        await using (var entry = await archive.GetEntry("inspection.json")!.OpenAsync(Cancellation))
            await entry.CopyToAsync(content, Cancellation);
        Assert.Equal(JsonSerializer.SerializeToUtf8Bytes(document), content.ToArray());
    }

    [Theory]
    [InlineData("UPDATE evidence_files SET stored_at = now() WHERE inspection_id = {0}")]
    [InlineData("UPDATE evidence_files SET sha256 = '\\x00' WHERE inspection_id = {0}")]
    [InlineData("DELETE FROM evidence_files WHERE inspection_id = {0}")]
    [InlineData("UPDATE receipts SET content = 'x' WHERE inspection_id = {0}")]
    [InlineData("DELETE FROM receipts WHERE inspection_id = {0}")]
    [InlineData("UPDATE inspections SET signature = 'x' WHERE id = {0}")]
    [InlineData("UPDATE devices SET public_key = 'x' WHERE id = (SELECT device_id FROM inspections WHERE id = {0})")]
    public async Task Evidence_cannot_be_changed_by_the_api(string command)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        ana.AddPhoto(document);
        await ana.SendAsync(document);

        await fixture.InDatabaseAsync(async db => await Assert.ThrowsAsync<Npgsql.PostgresException>(
            () => db.Database.ExecuteSqlRawAsync(command, [Id(document)], Cancellation)));
    }

    [Theory]
    [InlineData("UPDATE inspections SET document = document || ' '::bytea WHERE id = @p0", "document_changed")]
    [InlineData("UPDATE inspections SET signature = 'x' WHERE id = @p0", "seal_changed")]
    [InlineData("UPDATE receipts SET content = content || ' '::bytea WHERE inspection_id = @p0", "receipt_changed")]
    [InlineData("UPDATE receipts SET key_id = 'x' WHERE inspection_id = @p0", "server_key_unknown")]
    [InlineData("UPDATE inspection_answers SET note = 'x' WHERE inspection_id = @p0", "copy_changed")]
    [InlineData("UPDATE inspections SET result = 'failed' WHERE id = @p0", "copy_changed")]
    [InlineData("INSERT INTO inspection_flags VALUES (@p0, 'reassigned')", "copy_changed")]
    [InlineData("UPDATE inspections SET submitted_at = submitted_at - interval '1 day' WHERE id = @p0", "copy_changed")]
    [InlineData("UPDATE inspections SET received_at = received_at - interval '1 day' WHERE id = @p0", "copy_changed")]
    [InlineData("UPDATE inspections SET site_name = 'x' WHERE id = @p0", "copy_changed")]
    [InlineData("UPDATE inspections SET equipment_name = 'x' WHERE id = @p0", "copy_changed")]
    [InlineData("UPDATE inspections SET document = 'x' WHERE id = @p0", "document_changed")]
    [InlineData("DELETE FROM evidence_files WHERE inspection_id = @p0", "file_changed")]
    [InlineData("UPDATE evidence_files SET sha256 = '\\x00' WHERE inspection_id = @p0", "file_changed")]
    [InlineData("UPDATE evidence_files SET id = gen_random_uuid() WHERE inspection_id = @p0", "file_changed")]
    public async Task Change_made_directly_in_the_database_is_found(string sql, string problem)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        ana.AddPhoto(document);
        await ana.SendAsync(document);
        Assert.Empty(await ProblemsAsync(document));

        await fixture.TamperAsync(sql, Id(document));

        Assert.Contains(problem, await ProblemsAsync(document));
        var details = await supervisor.ReadAsync($"/inspections/{Id(document)}");
        Assert.Equal(problem, details.GetProperty("seal").GetProperty("problem").GetString());
        if (problem == "copy_changed") return;
        using var package = await supervisor.GetAsync($"/inspections/{Id(document)}/package");
        await ProblemAssert.IsAsync(package, HttpStatusCode.Conflict, "evidence_changed");
    }

    [Fact]
    public async Task Photo_replaced_together_with_its_row_is_found()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var photo = ana.AddPhoto(document);
        await ana.SendAsync(document);
        byte[] other = [.. PhoneDriver.Sample("photo.jpg")[..^3], 1, 0xFF, 0xD9];
        await fixture.Api.Services.GetRequiredService<EvidenceStorage>()
            .SaveAsync(Id(document), photo, other, Cancellation);
        await fixture.TamperAsync("UPDATE evidence_files SET sha256 = @p1, size = @p2 WHERE inspection_id = @p0",
            Id(document), SHA256.HashData(other), other.Length);

        foreach (var path in new[] { $"files/{photo}", "package" })
        {
            using var refused = await supervisor.GetAsync($"/inspections/{Id(document)}/{path}");
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "evidence_changed");
        }

        Assert.Contains("file_changed", await ProblemsAsync(document));
    }

    [Fact]
    public async Task Storage_that_never_answers_is_noticed_before_the_phone_gives_up()
    {
        using var silent = new TcpListener(IPAddress.Loopback, 0);
        silent.Start();
        var storage = EvidenceStorage.Connect("DefaultEndpointsProtocol=http;AccountName=devstoreaccount1;" +
            $"AccountKey={Convert.ToBase64String(new byte[64])};" +
            $"BlobEndpoint=http://{silent.LocalEndpoint}/devstoreaccount1;");
        var file = new EvidenceFile
        {
            Id = Guid.NewGuid(),
            InspectionId = Guid.NewGuid(),
            ItemId = null,
            Kind = FileKind.Photo,
            Type = "image/jpeg",
            Size = 1,
            Sha256 = new byte[32]
        };
        var watch = Stopwatch.StartNew();

        await Assert.ThrowsAsync<StorageUnavailableException>(() => storage.HasAsync(file, Cancellation));

        Assert.InRange(watch.Elapsed.TotalSeconds, 0, 10);
    }

    [Fact]
    public async Task Receipt_moved_out_of_the_chain_is_found()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await ana.SendAsync(document);
        await ana.SendAsync(await ana.InspectAsync(await supervisor.EquipmentAsync()));
        await fixture.TamperAsync("ALTER TABLE receipts DROP CONSTRAINT ck_receipts_sequence");
        var sequence = 0L;
        await fixture.InDatabaseAsync(async db => sequence = await db.Receipts
            .Where(r => r.InspectionId == Id(document)).Select(r => r.Sequence).SingleAsync(Cancellation));
        await fixture.TamperAsync("UPDATE receipts SET sequence = 0 WHERE inspection_id = @p0", Id(document));
        try
        {
            Assert.Contains("chain_broken", await ProblemsAsync(document));
        }
        finally
        {
            await fixture.TamperAsync("UPDATE receipts SET sequence = @p1 WHERE inspection_id = @p0", Id(document), sequence);
            await fixture.TamperAsync("ALTER TABLE receipts ADD CONSTRAINT ck_receipts_sequence CHECK (sequence > 0)");
        }
    }

    [Fact]
    public async Task Removed_receipt_breaks_the_chain()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var removed = await ana.InspectAsync(equipment);
        await ana.SendAsync(removed);
        var next = await ana.InspectAsync(equipment);
        await ana.SendAsync(next);

        await fixture.TamperAsync("DELETE FROM receipts WHERE inspection_id = @p0", Id(removed));

        var report = await StoreCheck.ExamineAsync(fixture.Api.Services, Cancellation);
        Assert.Contains(report.Problems, p => p.Code == "receipt_missing" && p.InspectionId == Id(removed));
        Assert.Contains(report.Problems, p => p.Code == "chain_broken" && p.Receipt is not null);
        var details = await supervisor.ReadAsync($"/inspections/{Id(removed)}");
        Assert.Equal("receipt_missing", details.GetProperty("seal").GetProperty("problem").GetString());
    }

    [Fact]
    public async Task Another_server_key_does_not_vouch_for_old_receipts()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await ana.SendAsync(document);
        var keyFile = Path.Combine(Path.GetTempPath(), $"inspecttrail-{Guid.NewGuid()}.pem");
        try
        {
            Assert.True(ServerKey.Create(keyFile));
            Assert.False(ServerKey.Create(keyFile));
            await using var api = fixture.CreateApi(serverKeyFile: keyFile);
            var report = await StoreCheck.ExamineAsync(api.Services, Cancellation);
            Assert.Contains(report.Problems, p => p.Code == "server_key_unknown" && p.InspectionId == Id(document));
        }
        finally
        {
            File.Delete(keyFile);
        }
    }

    [Fact]
    public async Task Api_does_not_start_without_its_key()
    {
        await using var api = fixture.CreateApi(serverKeyFile: "missing.pem");
        Assert.Throws<InvalidOperationException>(() => api.CreateClient());
    }

    private static byte[] NewKey()
    {
        using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        return key.ExportSubjectPublicKeyInfo();
    }

    private static async Task<List<JsonElement>> DevicesAsync(CatalogDriver supervisor, PhoneDriver phone) =>
        [.. (await supervisor.ReadAsync("/devices")).EnumerateArray()
            .Where(d => d.GetProperty("technicianId").GetGuid() == phone.Technician.Id)];

    private static async Task<JsonElement?> FindArrivingAsync(CatalogDriver supervisor, JsonObject document) =>
        (await supervisor.ReadAsync("/inspections/arriving")).EnumerateArray().Cast<JsonElement?>()
            .SingleOrDefault(i => i!.Value.GetProperty("id").GetGuid() == Id(document));

    private async Task<string[]> ProblemsAsync(JsonObject document) =>
        [.. (await StoreCheck.ExamineAsync(fixture.Api.Services, Cancellation)).Problems
            .Where(p => p.InspectionId == Id(document)).Select(p => p.Code)];

    private static Guid Id(JsonObject document) => document["inspectionId"]!.GetValue<Guid>();
}
