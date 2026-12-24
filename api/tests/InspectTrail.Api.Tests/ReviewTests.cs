using System.Net;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Access;
using InspectTrail.Api.Evidence;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Tests;

public sealed class ReviewTests(ApiFixture fixture)
{
    private const string Reason = "The photo of the gauge is blurred.";

    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Fact]
    public async Task Returned_inspection_is_corrected_and_approved_with_the_whole_history()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);

        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));

        var phone = await ana.ReadDataAsync();
        Assert.Empty(phone.GetProperty("assignments").EnumerateArray());
        var asked = Assert.Single(phone.GetProperty("corrections").EnumerateArray());
        Assert.Equal((Reason, first), (asked.GetProperty("reason").GetString(), asked.GetProperty("correctionOf").GetGuid()));
        var review = Assert.Single(phone.GetProperty("reviews").EnumerateArray());
        Assert.Equal((first, "returned"),
            (review.GetProperty("inspectionId").GetGuid(), review.GetProperty("decision").GetString()));

        var correction = await ana.InspectAsync(equipment, correctionOf: first);
        ana.AddPhoto(correction);
        Assert.Empty(await ana.SendAsync(correction));
        await CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{Id(correction)}/approve"));

        var returned = await carla.ReadAsync($"/inspections/{first}");
        Assert.Equal("returned", Decision(returned));
        Assert.Equal((Id(correction), "completed"), (
            returned.GetProperty("correction").GetProperty("inspectionId").GetGuid(),
            returned.GetProperty("correction").GetProperty("status").GetString()));
        var approved = await carla.ReadAsync($"/inspections/{Id(correction)}");
        Assert.Equal("approved", Decision(approved));
        Assert.Equal(first, approved.GetProperty("summary").GetProperty("correctionOf").GetGuid());
        Assert.Null(approved.GetProperty("seal").GetProperty("problem").GetString());
        Assert.Empty((await ana.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
        using var package = await carla.GetAsync($"/inspections/{Id(correction)}/package");
        Assert.Equal(HttpStatusCode.OK, package.StatusCode);
    }

    [Fact]
    public async Task Queue_has_only_what_waits_for_a_decision()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var waiting = await SentAsync(ana, equipment);
        var approved = await SentAsync(ana, equipment);
        var returned = await SentAsync(ana, equipment);
        await CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{approved}/approve"));
        await CatalogDriver.OkAsync(ReturnAsync(carla, returned, ana));

        foreach (var (filter, expected) in new[]
                 {
                     ("?review=waiting", new[] { waiting }), ("?review=approved", [approved]),
                     ("?review=returned", [returned]), ("", [returned, approved, waiting])
                 })
        {
            var page = await carla.ReadAsync($"/inspections{filter}");
            Assert.Equal(expected, page.GetProperty("items").EnumerateArray()
                .Where(i => i.GetProperty("equipmentId").GetGuid() == equipment).Select(i => i.GetProperty("id").GetGuid()));
            Assert.True(page.GetProperty("toReview").GetInt32() > 0);
        }

        using var unknown = await carla.GetAsync("/inspections?review=lost");
        await ProblemAssert.IsAsync(unknown, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    [Fact]
    public async Task Decision_is_final_and_repeating_it_changes_nothing()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var bea = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var id = await SentAsync(ana, await carla.EquipmentAsync());

        await CatalogDriver.OkAsync(ReturnAsync(carla, id, ana));
        await CatalogDriver.OkAsync(ReturnAsync(carla, id, ana));

        foreach (var attempt in new[]
                 {
                     carla.PostAsync($"/inspections/{id}/approve"), bea.PostAsync($"/inspections/{id}/approve"),
                     ReturnAsync(bea, id, ana), ReturnAsync(carla, id, ana, "Another reason")
                 })
        {
            using var refused = await attempt;
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "already_reviewed");
        }

        await fixture.InDatabaseAsync(async db =>
        {
            Assert.Equal(1, await db.Assignments.CountAsync(a => a.CorrectionOf == id, Cancellation));
            foreach (var sql in new[] { "UPDATE reviews SET reason = 'x'", "DELETE FROM reviews" })
                await Assert.ThrowsAsync<PostgresException>(() => db.Database.ExecuteSqlRawAsync(sql, Cancellation));
        });
    }

    [Fact]
    public async Task Supervisors_deciding_at_once_leave_one_decision()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var bea = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var id = await SentAsync(ana, await carla.EquipmentAsync());

        var answers = await Task.WhenAll(Enumerable.Range(0, 4).SelectMany(_ => new[]
        {
            carla.PostAsync($"/inspections/{id}/approve"), ReturnAsync(bea, id, ana)
        }));

        Assert.Equal(4, answers.Count(a => a.StatusCode == HttpStatusCode.OK));
        Assert.Equal(4, answers.Count(a => a.StatusCode == HttpStatusCode.Conflict));
        var decision = Decision(await carla.ReadAsync($"/inspections/{id}"));
        await fixture.InDatabaseAsync(async db => Assert.Equal(
            decision == "returned" ? 1 : 0, await db.Assignments.CountAsync(a => a.CorrectionOf == id, Cancellation)));
        foreach (var answer in answers) answer.Dispose();
    }

    [Fact]
    public async Task Return_needs_a_reason_an_active_technician_and_a_date()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var former = await fixture.RegisterAsync(UserRole.Technician, active: false);
        var id = await SentAsync(ana, await carla.EquipmentAsync());
        var technicianId = ana.Technician.Id;
        var dueOn = CatalogDriver.Today;

        foreach (var (body, field) in new (object, string)[]
                 {
                     (new { technicianId, dueOn }, "reason"), (new { reason = "   ", technicianId, dueOn }, "reason"),
                     (new { reason = new string('a', 501), technicianId, dueOn }, "reason"),
                     (new { reason = "a\u0000b", technicianId, dueOn }, "reason"),
                     (new { reason = Reason, dueOn }, "technicianId"),
                     (new { reason = Reason, technicianId = former.Id, dueOn }, "technicianId"),
                     (new { reason = Reason, technicianId }, "dueOn"),
                     (new { reason = Reason, technicianId, dueOn = dueOn.AddDays(-9) }, "dueOn")
                 })
        {
            using var refused = await carla.PostAsync($"/inspections/{id}/return", body);
            Assert.Equal(HttpStatusCode.UnprocessableEntity, refused.StatusCode);
            var problem = JsonNode.Parse(await refused.Content.ReadAsStringAsync(Cancellation))!;
            Assert.Equal([field], problem["errors"]!.AsObject().Select(e => e.Key));
        }

        Assert.Equal(JsonValueKind.Null,
            (await carla.ReadAsync($"/inspections/{id}")).GetProperty("summary").GetProperty("review").ValueKind);
    }

    [Fact]
    public async Task Correction_lives_beside_the_normal_assignment_and_ignores_the_deactivation()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);
        await CatalogDriver.CreatedIdAsync(carla.AssignAsync(equipment, ana.Technician.Id));
        await CatalogDriver.OkAsync(carla.PatchAsync($"/equipment/{equipment}", new { active = false }));

        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));

        var phone = await ana.ReadDataAsync();
        Assert.Single(phone.GetProperty("assignments").EnumerateArray());
        Assert.Single(phone.GetProperty("corrections").EnumerateArray());
        Assert.Equal(["inactive_equipment"], await ana.SendAsync(await ana.InspectAsync(equipment, correctionOf: first)));
        Assert.Single((await ana.ReadDataAsync()).GetProperty("assignments").EnumerateArray());
    }

    [Fact]
    public async Task Correction_can_be_moved_cancelled_and_asked_again()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);
        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));
        await CatalogDriver.CreatedIdAsync(carla.AssignAsync(equipment, ana.Technician.Id));
        await CatalogDriver.OkAsync(carla.PatchAsync($"/equipment/{equipment}", new { active = false }));
        var correction = (await carla.ReadAsync($"/inspections/{first}")).GetProperty("correction");
        var assignment = correction.GetProperty("assignmentId").GetGuid();

        await CatalogDriver.OkAsync(carla.PatchAsync($"/assignments/{assignment}", new { technicianId = bruno.Technician.Id }));
        Assert.Empty((await ana.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
        var document = await bruno.InspectAsync(equipment, correctionOf: first);

        await CatalogDriver.OkAsync(carla.PostAsync($"/assignments/{assignment}/cancel"));
        Assert.Empty((await bruno.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
        await CatalogDriver.OkAsync(carla.PostAsync($"/assignments/{assignment}/reopen"));
        Assert.Single((await bruno.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
        await CatalogDriver.OkAsync(carla.PostAsync($"/assignments/{assignment}/cancel"));

        Assert.Equal(["cancelled_assignment", "inactive_equipment"], (await bruno.SendAsync(document)).Order());
    }

    [Fact]
    public async Task Cancelled_correction_of_someone_who_left_goes_to_another_technician()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var first = await SentAsync(ana, await carla.EquipmentAsync());
        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));
        var assignment = (await carla.ReadAsync($"/inspections/{first}"))
            .GetProperty("correction").GetProperty("assignmentId").GetGuid();
        await CatalogDriver.OkAsync(carla.PostAsync($"/assignments/{assignment}/cancel"));
        await fixture.TamperAsync("UPDATE users SET active = false WHERE id = @p0", ana.Technician.Id);

        await CatalogDriver.OkAsync(carla.PostAsync($"/assignments/{assignment}/reopen"));

        var correction = (await carla.ReadAsync($"/inspections/{first}")).GetProperty("correction");
        Assert.Equal(("open", true),
            (correction.GetProperty("status").GetString(), correction.GetProperty("technicianInactive").GetBoolean()));
        await CatalogDriver.OkAsync(
            carla.PatchAsync($"/assignments/{assignment}", new { technicianId = bruno.Technician.Id }));
        Assert.Single((await bruno.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
    }

    [Fact]
    public async Task Late_correction_of_the_earlier_technician_does_not_hide_the_open_one()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);
        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));
        var late = await ana.InspectAsync(equipment, correctionOf: first);
        var assignment = (await carla.ReadAsync($"/inspections/{first}"))
            .GetProperty("correction").GetProperty("assignmentId").GetGuid();
        await CatalogDriver.OkAsync(
            carla.PatchAsync($"/assignments/{assignment}", new { technicianId = bruno.Technician.Id }));
        Assert.Equal(["reassigned"], await ana.SendAsync(late));

        var open = (await carla.ReadAsync($"/inspections/{first}")).GetProperty("correction");
        Assert.Equal(("open", Id(late), bruno.Technician.DisplayName),
            (open.GetProperty("status").GetString(), open.GetProperty("inspectionId").GetGuid(),
                open.GetProperty("technicianName").GetString()));

        var asked = await bruno.InspectAsync(equipment, correctionOf: first);
        await bruno.SendAsync(asked);
        var closed = (await carla.ReadAsync($"/inspections/{first}")).GetProperty("correction");
        Assert.Equal(("completed", Id(asked)),
            (closed.GetProperty("status").GetString(), closed.GetProperty("inspectionId").GetGuid()));
    }

    [Fact]
    public async Task Correction_can_be_returned_and_done_twice()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);
        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));
        var second = await ana.InspectAsync(equipment, correctionOf: first);
        var repeated = await ana.InspectAsync(equipment, correctionOf: first);

        Assert.Empty(await ana.SendAsync(second));
        Assert.Equal(["duplicate_assignment"], await ana.SendAsync(repeated));
        await CatalogDriver.OkAsync(ReturnAsync(carla, Id(second), ana));

        var chain = await carla.ReadAsync($"/inspections/{first}");
        Assert.Equal(Id(second), chain.GetProperty("correction").GetProperty("inspectionId").GetGuid());
        var asked = Assert.Single((await ana.ReadDataAsync()).GetProperty("corrections").EnumerateArray());
        Assert.Equal(Id(second), asked.GetProperty("correctionOf").GetGuid());
    }

    [Fact]
    public async Task Document_must_name_the_inspection_that_it_corrects()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var first = await SentAsync(ana, equipment);
        await CatalogDriver.OkAsync(ReturnAsync(carla, first, ana));

        var hidden = await ana.InspectAsync(equipment, correctionOf: first);
        hidden["correctionOf"] = null;
        var invented = await ana.InspectAsync(equipment);
        invented["correctionOf"] = first;
        var other = await ana.InspectAsync(equipment, correctionOf: first);
        other["correctionOf"] = Guid.NewGuid();

        foreach (var document in new[] { hidden, invented, other })
        {
            using var refused = await ana.StoreAsync(document);
            await ProblemAssert.IsAsync(refused, HttpStatusCode.UnprocessableEntity, "correction_mismatch");
        }
    }

    [Fact]
    public async Task Changed_evidence_is_not_approved_but_can_be_returned()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await carla.EquipmentAsync();
        var withoutPhoto = await ana.InspectAsync(equipment);
        var photo = ana.AddPhoto(withoutPhoto);
        await ana.SendAsync(withoutPhoto);
        await fixture.DeleteStoredFileAsync(Id(withoutPhoto), photo);
        var edited = await SentAsync(ana, equipment);
        await fixture.TamperAsync("UPDATE inspection_answers SET note = 'x' WHERE inspection_id = @p0", edited);
        var damaged = await ana.InspectAsync(equipment);
        var changed = PhoneDriver.Sample("photo.jpg");
        var damagedPhoto = ana.AddPhoto(damaged);
        await ana.SendAsync(damaged);
        changed[^3] ^= 1;
        await EvidenceStorage.Connect(fixture.StorageConnection)
            .SaveAsync(Id(damaged), damagedPhoto, changed, TestContext.Current.CancellationToken);

        foreach (var id in new[] { Id(withoutPhoto), edited, Id(damaged) })
        {
            using var refused = await carla.PostAsync($"/inspections/{id}/approve");
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "evidence_changed");
            await CatalogDriver.OkAsync(ReturnAsync(carla, id, ana));
        }
    }

    [Fact]
    public async Task Return_repeated_with_another_technician_or_date_is_not_reported_as_done()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var id = await SentAsync(ana, await carla.EquipmentAsync());
        Task<HttpResponseMessage> Return(PhoneDriver technician, int days) => carla.PostAsync(
            $"/inspections/{id}/return", new
            {
                reason = "Dark photo",
                technicianId = technician.Technician.Id,
                dueOn = CatalogDriver.Today.AddDays(days)
            });
        await CatalogDriver.OkAsync(Return(ana, 1));

        await CatalogDriver.OkAsync(Return(ana, 1));
        foreach (var different in new[] { Return(bruno, 1), Return(ana, 2) })
        {
            using var refused = await different;
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "already_reviewed");
        }
    }

    [Fact]
    public async Task Storage_outage_decides_nothing()
    {
        await using var broken = fixture.CreateApi(
            storageConnection: "UseDevelopmentStorage=true;DevelopmentStorageProxyUri=http://127.0.0.1:1",
            tokens: new ApiFixture.FakeTokenVerifier());
        var supervisor = await fixture.RegisterAsync(UserRole.Supervisor);
        using var carla = new CatalogDriver(fixture.ClientFor(supervisor.FirebaseUid));
        using var offline = new CatalogDriver(fixture.ClientFor(supervisor.FirebaseUid, broken));
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        ana.AddPhoto(document);
        await ana.SendAsync(document);

        using var refused = await offline.PostAsync($"/inspections/{Id(document)}/approve");

        await ProblemAssert.IsAsync(refused, HttpStatusCode.ServiceUnavailable, "storage_unavailable");
        await CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{Id(document)}/approve"));
    }

    [Fact]
    public async Task Only_a_supervisor_decides_and_only_about_what_arrived()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var technician = new CatalogDriver(fixture.ClientFor(ana.Technician.FirebaseUid));
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        foreach (var action in new[] { "approve", "return", "stop-waiting", "wait-again" })
        {
            using var forbidden = await technician.PostAsync($"/inspections/{Id(document)}/{action}");
            await ProblemAssert.IsAsync(forbidden, HttpStatusCode.Forbidden, "role_not_allowed");
            using var missing = await carla.PostAsync($"/inspections/{Guid.NewGuid()}/{action}");
            await ProblemAssert.IsAsync(missing, HttpStatusCode.NotFound, "not_found");
        }

        using var approved = await carla.PostAsync($"/inspections/{Id(document)}/approve");
        await ProblemAssert.IsAsync(approved, HttpStatusCode.NotFound, "not_found");
        using var returned = await ReturnAsync(carla, Id(document), ana);
        await ProblemAssert.IsAsync(returned, HttpStatusCode.NotFound, "not_found");
    }

    [Fact]
    public async Task Supervisor_stops_waiting_and_a_phone_that_comes_back_still_delivers()
    {
        using var carla = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await carla.EquipmentAsync());
        var first = ana.AddPhoto(document);
        ana.AddPhoto(document);
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        Task ChangeAsync(string action) =>
            CatalogDriver.OkAsync(carla.PostAsync($"/inspections/{Id(document)}/{action}"));

        await ChangeAsync("stop-waiting");
        Assert.False(await IsArrivingAsync(carla, document));
        await ChangeAsync("wait-again");
        Assert.True(await IsArrivingAsync(carla, document));
        await ChangeAsync("stop-waiting");
        await CatalogDriver.OkAsync(ana.StoreFileAsync(document, first));
        Assert.True(await IsArrivingAsync(carla, document));

        await ChangeAsync("stop-waiting");
        await ana.SendAsync(document);

        using var late = await carla.PostAsync($"/inspections/{Id(document)}/stop-waiting");
        await ProblemAssert.IsAsync(late, HttpStatusCode.Conflict, "already_arrived");
        Assert.Equal("submitted", (await CatalogDriver.OkAsync(ana.StoreAsync(document))).GetProperty("status").GetString());
        Assert.DoesNotContain((await StoreCheck.ExamineAsync(fixture.Api.Services, Cancellation)).Problems,
            p => p.InspectionId == Id(document));
    }

    private static Task<HttpResponseMessage> ReturnAsync(
        CatalogDriver supervisor, Guid id, PhoneDriver technician, string reason = Reason) =>
        supervisor.PostAsync($"/inspections/{id}/return",
            new { reason, technicianId = technician.Technician.Id, dueOn = CatalogDriver.Today });

    private static async Task<Guid> SentAsync(PhoneDriver phone, Guid equipment)
    {
        var document = await phone.InspectAsync(equipment);
        await phone.SendAsync(document);
        return Id(document);
    }

    private static async Task<bool> IsArrivingAsync(CatalogDriver supervisor, JsonObject document) =>
        (await supervisor.ReadAsync("/inspections/arriving")).EnumerateArray()
        .Any(i => i.GetProperty("id").GetGuid() == Id(document));

    private static string? Decision(JsonElement details) =>
        details.GetProperty("summary").GetProperty("review").GetProperty("decision").GetString();

    private static Guid Id(JsonObject document) => document["inspectionId"]!.GetValue<Guid>();
}
