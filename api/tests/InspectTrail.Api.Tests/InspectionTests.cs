using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Access;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Tests;

public sealed class InspectionTests(ApiFixture fixture)
{
    [Fact]
    public async Task Sent_inspection_completes_the_assignment_and_reaches_the_supervisor()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var (equipment, assignment) = await AssignedAsync(supervisor, ana);
        var document = await ana.InspectAsync(equipment, failed: true);

        Assert.Empty(await ana.SendAsync(document));

        Assert.Equal("completed", await StatusAsync(supervisor, assignment));
        var details = await supervisor.ReadAsync($"/inspections/{document["inspectionId"]!.GetValue<Guid>()}");
        var item = Assert.Single(details.GetProperty("items").EnumerateArray());
        Assert.Equal("pass_fail", item.GetProperty("kind").GetString());
        var summary = details.GetProperty("summary");
        Assert.Equal("failed", summary.GetProperty("result").GetString());
        Assert.Equal(ana.Technician.DisplayName, summary.GetProperty("technicianName").GetString());
        Assert.True(JsonNode.DeepEquals(document, JsonNode.Parse(details.GetProperty("document").GetRawText())));
    }

    [Fact]
    public async Task Repeating_any_step_changes_nothing()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var (equipment, _) = await AssignedAsync(supervisor, ana);
        var document = await ana.InspectAsync(equipment);

        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        Assert.Empty(await ana.SendAsync(document));
        Assert.Empty(await ana.SendAsync(document));

        Assert.Equal(1, await CountAsync(equipment));
    }

    [Fact]
    public async Task Simultaneous_attempts_store_one_inspection()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var (equipment, _) = await AssignedAsync(supervisor, ana);
        var document = await ana.InspectAsync(equipment);

        var flags = await Task.WhenAll(Enumerable.Range(0, 8).Select(_ => ana.SendAsync(document)));

        Assert.All(flags, Assert.Empty);
        Assert.Equal(1, await CountAsync(equipment));
    }

    [Fact]
    public async Task Same_identifier_with_other_content_is_refused()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await ana.SendAsync(document);

        document["answers"]![0]!["note"] = "Changed later";
        using var response = await ana.StoreAsync(document);

        await ProblemAssert.IsAsync(response, HttpStatusCode.Conflict, "inspection_content_differs");
    }

    [Fact]
    public async Task Two_technicians_finishing_the_same_assignment_are_both_stored()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var (equipment, assignment) = await AssignedAsync(supervisor, ana);
        var fromAna = await ana.InspectAsync(equipment);
        await ReassignAsync(supervisor, assignment, bruno);
        var fromBruno = await bruno.InspectAsync(equipment);

        Assert.Empty(await bruno.SendAsync(fromBruno));
        Assert.Equal(["duplicate_assignment", "reassigned"], await ana.SendAsync(fromAna));

        Assert.Equal(2, await CountAsync(equipment));
        Assert.Equal("completed", await StatusAsync(supervisor, assignment));
    }

    [Fact]
    public async Task Only_one_of_many_simultaneous_inspections_completes_the_assignment()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var (equipment, _) = await AssignedAsync(supervisor, ana);
        var documents = await Task.WhenAll(Enumerable.Range(0, 6).Select(_ => ana.InspectAsync(equipment)));

        var flags = await Task.WhenAll(documents.Select(ana.SendAsync));

        Assert.Single(flags, list => list.Length == 0);
        Assert.Equal(5, flags.Count(list => list is ["duplicate_assignment"]));
    }

    [Fact]
    public async Task Reassigned_work_is_kept_without_taking_the_assignment_from_the_new_technician()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var (equipment, assignment) = await AssignedAsync(supervisor, ana);
        var document = await ana.InspectAsync(equipment);
        await ReassignAsync(supervisor, assignment, bruno);

        Assert.Equal(["reassigned"], await ana.SendAsync(document));

        Assert.Equal("open", await StatusAsync(supervisor, assignment));
    }

    [Fact]
    public async Task Work_given_back_to_who_had_already_finished_it_is_not_asked_again()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var (equipment, assignment) = await AssignedAsync(supervisor, ana);
        var document = await ana.InspectAsync(equipment);
        await ReassignAsync(supervisor, assignment, bruno);
        await ana.SendAsync(document);

        await ReassignAsync(supervisor, assignment, ana);

        Assert.Equal("completed", await StatusAsync(supervisor, assignment));
        Assert.Empty((await ana.ReadDataAsync()).GetProperty("assignments").EnumerateArray());
    }

    [Fact]
    public async Task Inspection_made_with_old_data_is_stored_with_every_reason()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var checklist = await supervisor.ChecklistAsync();
        var equipment = await supervisor.EquipmentAsync(checklist: checklist);
        var assignment = await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, ana.Technician.Id));
        var document = await ana.InspectAsync(equipment);

        await supervisor.SaveDraftAsync(checklist, 2, CatalogDriver.PassFail("New question"));
        await supervisor.PublishAsync(checklist, 2);
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/cancel"));
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/equipment/{equipment}", new { active = false }));

        Assert.Equal(["cancelled_assignment", "outdated_checklist", "inactive_equipment"], await ana.SendAsync(document));
        Assert.Equal("cancelled", await StatusAsync(supervisor, assignment));
    }

    [Fact]
    public async Task Equipment_that_changed_to_another_checklist_flags_the_old_answers()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var document = await ana.InspectAsync(equipment);
        await CatalogDriver.OkAsync(supervisor.PatchAsync(
            $"/equipment/{equipment}", new { checklistId = await supervisor.ChecklistAsync() }));

        Assert.Equal(["outdated_checklist"], await ana.SendAsync(document));
    }

    [Fact]
    public async Task Site_and_names_stay_as_they_were_when_the_equipment_was_inspected()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var harbor = await supervisor.SiteAsync("Harbor");
        var equipment = await supervisor.EquipmentAsync("Old name", site: harbor);
        var current = await ana.InspectAsync(equipment);
        var earlier = await ana.InspectAsync(equipment);
        PhoneDriver.RemoveSite(earlier);
        await ana.SendAsync(earlier);
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/sites/{harbor}", new { name = "Renamed" }));
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/equipment/{equipment}",
            new { name = "New name", siteId = await supervisor.SiteAsync("North Plant") }));
        await ana.SendAsync(current);

        foreach (var document in new[] { current, earlier })
        {
            var details = await supervisor.ReadAsync($"/inspections/{document["inspectionId"]!.GetValue<Guid>()}");
            Assert.Equal("Harbor", details.GetProperty("summary").GetProperty("siteName").GetString());
            Assert.Equal("Old name", details.GetProperty("summary").GetProperty("equipmentName").GetString());
            Assert.Equal(JsonValueKind.Null, details.GetProperty("seal").GetProperty("problem").ValueKind);
        }
    }

    [Fact]
    public async Task Undone_cancellation_lets_sealed_work_close_the_assignment()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var assignment = await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, ana.Technician.Id));
        var document = await ana.InspectAsync(equipment);
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/cancel"));

        var reopened = await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/reopen"));

        Assert.Equal("open", reopened.GetProperty("status").GetString());
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/reopen"));
        Assert.Empty(await ana.SendAsync(document));
        using var closed = await supervisor.PostAsync($"/assignments/{assignment}/reopen");
        await ProblemAssert.IsAsync(closed, HttpStatusCode.Conflict, "assignment_closed");
    }

    [Fact]
    public async Task Cancellation_undone_after_the_work_arrived_does_not_ask_for_it_again()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var assignment = await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, ana.Technician.Id));
        var document = await ana.InspectAsync(equipment);
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/cancel"));
        Assert.Equal(["cancelled_assignment"], await ana.SendAsync(document));

        var reopened = await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{assignment}/reopen"));

        Assert.Equal("completed", reopened.GetProperty("status").GetString());
    }

    [Fact]
    public async Task Renaming_equipment_and_site_does_not_invalidate_finished_work()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync("Old name");
        var document = await ana.InspectAsync(equipment);
        await CatalogDriver.OkAsync(supervisor.PatchAsync($"/equipment/{equipment}", new { name = "New name" }));

        Assert.Empty(await ana.SendAsync(document));
    }

    [Theory]
    [InlineData(-9, 6, "phone_clock_ahead")]
    [InlineData(0, -30, "phone_clock_changed")]
    [InlineData(-9, 4, null)]
    [InlineData(-20_000_000, -19_999_999, null)]
    public async Task Wrong_phone_clock_is_reported_without_losing_the_inspection(
        int startedMinutes, int finishedMinutes, string? flag)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        document["startedAt"] = DateTimeOffset.UtcNow.AddMinutes(startedMinutes);
        document["finishedAt"] = DateTimeOffset.Now.AddMinutes(finishedMinutes);

        Assert.Equal(flag is null ? [] : [flag], await ana.SendAsync(document));
    }

    public static TheoryData<string, string, string> Tampering => new()
    {
        { "result", "\"passed\"", "result_mismatch" },
        { "answers.0.failed", "false", "result_mismatch" },
        { "answers.0.value", "\"maybe\"", "validation_failed" },
        { "answers.0.value", "null", "validation_failed" },
        { "answers.0.notApplicable", "true", "validation_failed" },
        { "answers.0.note", "\"\\u0000\"", "validation_failed" },
        { "answers.0.note", $"\"{new string('x', 501)}\"", "validation_failed" },
        { "answers.0.prompt", "\"Another question\"", "checklist_mismatch" },
        { "answers.0.itemId", $"\"{Guid.NewGuid()}\"", "checklist_mismatch" },
        { "answers.0", "null", "checklist_mismatch" },
        { "answers", "[]", "required_answer_missing" },
        { "answers", "null", "document_unreadable" },
        { "checklist.number", "7", "checklist_mismatch" },
        { "checklist.versionId", $"\"{Guid.NewGuid()}\"", "checklist_mismatch" },
        { "equipment.id", $"\"{Guid.NewGuid()}\"", "equipment_unknown" },
        { "equipment.code", "\"EQ-999999\"", "equipment_unknown" },
        { "assignmentId", $"\"{Guid.NewGuid()}\"", "assignment_unknown" },
        { "inspectionId", "upper", "document_unreadable" },
        { "technicianId", "upper", "document_unreadable" },
        { "deviceKeySha256", "upper", "document_unreadable" },
        { "equipment.site.id", "upper", "document_unreadable" },
        { "equipment.site.name", "\" \"", "validation_failed" },
        { "equipment.site", "null", "document_unreadable" },
        { "equipment.name", "\"\"", "validation_failed" },
        { "result", "\"Failed\"", "document_unreadable" },
        { "result", "\" failed\"", "document_unreadable" },
        { "formatVersion", "0", "document_unreadable" },
        { "formatVersion", "2", "document_unreadable" },
        { "formatVersion", "4", "unsupported_format" },
        { "unknown", "1", "document_unreadable" },
        { "startedAt", "\"yesterday\"", "document_unreadable" },
        { "result", "1", "document_unreadable" },
        { "correctionOf", $"\"{Guid.NewGuid()}\"", "correction_mismatch" },
        { "siteSignatureAbsence", "null", "site_signature_missing" },
        { "siteSignatureAbsence", "\" \"", "site_signature_missing" },
        { "siteSignature", $$"""{"name":"Rui","fileId":"{{Guid.NewGuid()}}"}""", "site_signature_missing" },
        { "files", "[null]", "validation_failed" },
        { "files", "null", "document_unreadable" }
    };

    [Theory]
    [MemberData(nameof(Tampering))]
    public async Task Inconsistent_document_is_refused_with_a_reason(string path, string value, string code)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var document = await ana.InspectAsync(equipment, failed: true);
        var id = document["inspectionId"]!.GetValue<Guid>();
        var steps = path.Split('.');
        var original = steps.Aggregate((JsonNode?)document, (node, step) =>
            node is JsonArray list ? list[int.Parse(step)] : node![step]);
        Replace(document, steps, value == "upper"
            ? JsonValue.Create(original!.ToString().ToUpperInvariant())
            : JsonNode.Parse(value));

        using var response = await ana.StoreAsync(id, JsonSerializer.SerializeToUtf8Bytes(document));

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, code);
        Assert.Equal(0, await CountAsync(equipment));
    }

    [Theory]
    [InlineData("10", "passed", true)]
    [InlineData("14.000", "passed", true)]
    [InlineData("9.999", "failed", true)]
    [InlineData("14.001", "failed", true)]
    [InlineData("-3", "failed", true)]
    [InlineData("12,5", "passed", false)]
    [InlineData("1e1", "passed", false)]
    [InlineData("12\n", "passed", false)]
    [InlineData("١٢", "passed", false)]
    [InlineData("12.1234", "passed", false)]
    public async Task Reading_is_judged_by_the_limits_of_the_checklist(string value, string result, bool accepted)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var checklist = await supervisor.ChecklistAsync(published: false);
        await supervisor.SaveDraftAsync(checklist, 1,
            new { prompt = "Pressure", kind = "number", required = true, minimum = 10, maximum = 14, unit = "bar" });
        await supervisor.PublishAsync(checklist, 1);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync(checklist: checklist));
        document["answers"]![0]!["value"] = value;
        document["answers"]![0]!["failed"] = result == "failed";
        document["result"] = result;

        using var response = await ana.StoreAsync(document);

        Assert.Equal(accepted ? HttpStatusCode.OK : HttpStatusCode.UnprocessableEntity, response.StatusCode);
    }

    [Fact]
    public async Task Not_applicable_answer_needs_a_reason_and_is_not_a_failure()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var answer = document["answers"]![0]!;
        answer["value"] = null;
        answer["notApplicable"] = true;
        answer["note"] = "  ";
        using (var refused = await ana.StoreAsync(document))
            await ProblemAssert.IsAsync(refused, HttpStatusCode.UnprocessableEntity, "validation_failed");

        answer["note"] = "Removed for repair.\nBack on Monday";
        Assert.Empty(await ana.SendAsync(document));
    }

    [Theory]
    [InlineData("")]
    [InlineData("null")]
    [InlineData("[]")]
    [InlineData("{\"formatVersion\":2,\"formatVersion\":2}")]
    [InlineData("<html>Welcome to the hotel</html>")]
    [InlineData("{\"formatVersion\":2,\"inspectionId\":\"\\ud800\"}")]
    public async Task Unreadable_content_is_refused(string content)
    {
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var response = await ana.StoreAsync(Guid.NewGuid(), Encoding.UTF8.GetBytes(content));
        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "document_unreadable");
    }

    [Fact]
    public async Task Broken_character_inside_a_text_is_refused()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        var text = document.ToJsonString().Replace("\"note\":\"\"", "\"note\":\"\\ud800\"", StringComparison.Ordinal);

        using var response = await ana.StoreAsync(document["inspectionId"]!.GetValue<Guid>(), Encoding.UTF8.GetBytes(text));

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "document_unreadable");
    }

    [Fact]
    public async Task Document_above_the_limit_is_refused()
    {
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var response = await ana.StoreAsync(Guid.NewGuid(), new byte[1024 * 1024 + 1]);
        await ProblemAssert.IsAsync(response, HttpStatusCode.RequestEntityTooLarge, "document_too_large");
    }

    [Fact]
    public async Task Inspection_of_another_technician_cannot_be_sent_read_or_completed()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        using var bruno = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());

        using (var stolen = await bruno.StoreAsync(document))
            await ProblemAssert.IsAsync(stolen, HttpStatusCode.Forbidden, "technician_mismatch");
        await CatalogDriver.OkAsync(ana.StoreAsync(document));
        using (var repeated = await bruno.StoreAsync(document))
            await ProblemAssert.IsAsync(repeated, HttpStatusCode.NotFound, "not_found");
        using (var completed = await bruno.CompleteAsync(document))
            await ProblemAssert.IsAsync(completed, HttpStatusCode.NotFound, "not_found");
    }

    [Fact]
    public async Task Supervisor_sees_only_submitted_inspections_and_does_not_send()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await CatalogDriver.OkAsync(ana.StoreAsync(document));

        using (var hidden = await supervisor.GetAsync($"/inspections/{document["inspectionId"]!.GetValue<Guid>()}"))
            await ProblemAssert.IsAsync(hidden, HttpStatusCode.NotFound, "not_found");
        using (var sent = await supervisor.PutAsync($"/inspections/{Guid.NewGuid()}", new { }))
            await ProblemAssert.IsAsync(sent, HttpStatusCode.Forbidden, "role_not_allowed");
        using var phone = new CatalogDriver(fixture.ClientFor(ana.Technician.FirebaseUid));
        using var list = await phone.GetAsync("/inspections");
        await ProblemAssert.IsAsync(list, HttpStatusCode.Forbidden, "role_not_allowed");
    }

    [Fact]
    public async Task Long_history_comes_in_pages_from_the_newest()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var equipment = await supervisor.EquipmentAsync();
        var template = await ana.InspectAsync(equipment);
        for (var i = 0; i < 51; i++)
        {
            template["inspectionId"] = Guid.NewGuid();
            await ana.SendAsync(template);
        }

        var first = await supervisor.ReadAsync("/inspections");
        var last = first.GetProperty("items")[49].GetProperty("id").GetGuid();
        var second = await supervisor.ReadAsync($"/inspections?after={last}");

        Assert.Equal(50, first.GetProperty("items").GetArrayLength());
        var moments = first.GetProperty("items").EnumerateArray()
            .Select(i => i.GetProperty("submittedAt").GetDateTimeOffset()).ToList();
        Assert.Equal(moments.OrderDescending(), moments);
        Assert.True(first.GetProperty("hasMore").GetBoolean());
        var older = second.GetProperty("items").EnumerateArray().ToList();
        Assert.NotEmpty(older);
        Assert.All(older, i => Assert.True(i.GetProperty("submittedAt").GetDateTimeOffset() <= moments[^1]));
        Assert.DoesNotContain(older, i => i.GetProperty("id").GetGuid() == last);
        using var invalid = await supervisor.GetAsync($"/inspections?after={Guid.NewGuid()}");
        await ProblemAssert.IsAsync(invalid, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    [Theory]
    [InlineData("UPDATE inspections SET document = 'x' WHERE id = {0}")]
    [InlineData("UPDATE inspections SET result = 'failed' WHERE id = {0}")]
    [InlineData("UPDATE inspections SET status = 'receiving', submitted_at = NULL WHERE id = {0}")]
    [InlineData("UPDATE inspection_answers SET note = 'x' WHERE inspection_id = {0}")]
    [InlineData("DELETE FROM inspections WHERE id = {0}")]
    [InlineData("DELETE FROM inspection_answers WHERE inspection_id = {0}")]
    public async Task Stored_evidence_cannot_be_changed_in_the_database(string command)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        var document = await ana.InspectAsync(await supervisor.EquipmentAsync());
        await ana.SendAsync(document);

        await fixture.InDatabaseAsync(async db =>
            await Assert.ThrowsAsync<Npgsql.PostgresException>(() => db.Database.ExecuteSqlRawAsync(
                command, [document["inspectionId"]!.GetValue<Guid>()], TestContext.Current.CancellationToken)));
    }

    [Fact]
    public async Task Unchanged_download_is_not_sent_again()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        using var ana = await PhoneDriver.CreateAsync(fixture);
        string version;
        HttpStatusCode repeated;
        // Other tests register equipment at the same time, which is a real change.
        var attempts = 0;
        do
        {
            using var first = await ana.DownloadAsync();
            version = first.Headers.ETag!.ToString();
            using var second = await ana.DownloadAsync(version);
            repeated = second.StatusCode;
        } while (repeated != HttpStatusCode.NotModified && ++attempts < 20);

        Assert.Equal(HttpStatusCode.NotModified, repeated);
        await AssignedAsync(supervisor, ana);
        using var changed = await ana.DownloadAsync(version);
        Assert.Equal(HttpStatusCode.OK, changed.StatusCode);
    }

    private static async Task<(Guid Equipment, Guid Assignment)> AssignedAsync(
        CatalogDriver supervisor, PhoneDriver technician)
    {
        var equipment = await supervisor.EquipmentAsync();
        return (equipment, await CatalogDriver.CreatedIdAsync(
            supervisor.AssignAsync(equipment, technician.Technician.Id)));
    }

    private static Task<JsonElement> ReassignAsync(CatalogDriver supervisor, Guid assignment, PhoneDriver technician) =>
        CatalogDriver.OkAsync(supervisor.PatchAsync(
            $"/assignments/{assignment}", new { technicianId = technician.Technician.Id }));

    private static async Task<string?> StatusAsync(CatalogDriver supervisor, Guid assignment) =>
        (await supervisor.ReadAsync("/assignments")).EnumerateArray()
        .Single(a => a.GetProperty("id").GetGuid() == assignment).GetProperty("status").GetString();

    private async Task<int> CountAsync(Guid equipment)
    {
        var count = 0;
        await fixture.InDatabaseAsync(async db => count = await db.Inspections.CountAsync(i => i.EquipmentId == equipment));
        return count;
    }

    private static void Replace(JsonNode node, ReadOnlySpan<string> path, JsonNode? value)
    {
        while (path.Length > 1)
        {
            node = int.TryParse(path[0], out var index) ? node[index]! : node[path[0]]!;
            path = path[1..];
        }

        if (int.TryParse(path[0], out var last)) node[last] = value;
        else node[path[0]] = value;
    }
}
