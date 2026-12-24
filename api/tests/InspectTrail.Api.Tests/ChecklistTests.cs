using System.Net;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace InspectTrail.Api.Tests;

public sealed class ChecklistTests(ApiFixture fixture)
{
    [Fact]
    public async Task Editing_a_published_checklist_creates_the_next_version_and_keeps_the_first()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);
        await api.SaveDraftAsync(id, 1, CatalogDriver.PassFail("Pin is in place"), new
        {
            prompt = "Pressure",
            kind = "number",
            required = true,
            minimum = 10,
            maximum = 14.5,
            unit = "bar",
            critical = true
        });
        var first = Version(await api.PublishAsync(id, 1), 1);
        var pinKey = first.GetProperty("items")[0].GetProperty("itemKey").GetGuid();

        await api.SaveDraftAsync(id, 2, CatalogDriver.PassFail("Pin and seal are in place", pinKey));
        var published = await api.PublishAsync(id, 2);

        Assert.Equal(first.GetRawText(), Version(published, 1).GetRawText());
        var item = Assert.Single(Version(published, 2).GetProperty("items").EnumerateArray());
        Assert.Equal("Pin and seal are in place", item.GetProperty("prompt").GetString());
        Assert.Equal(pinKey, item.GetProperty("itemKey").GetGuid());
        Assert.Equal(3, published.GetProperty("nextVersion").GetInt32());
    }

    [Fact]
    public async Task Draft_is_replaced_and_keeps_the_order()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);
        await api.SaveDraftAsync(id, 1, CatalogDriver.PassFail("A"), CatalogDriver.PassFail("B"));

        var saved = await api.SaveDraftAsync(id, 1, CatalogDriver.PassFail("C"), CatalogDriver.PassFail("A"));

        Assert.Equal(["C", "A"], Prompts(Version(saved, 1)));
        Assert.Equal(["C", "A"], Prompts(Version(await api.ReadAsync($"/checklists/{id}"), 1)));
    }

    [Fact]
    public async Task Draft_changed_by_someone_else_is_neither_erased_nor_published()
    {
        using var ana = await CatalogDriver.ForSupervisorAsync(fixture);
        using var bruno = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await ana.ChecklistAsync(published: false);
        await ana.SaveDraftAsync(id, 1, CatalogDriver.PassFail("A"));
        var seen = await ana.RevisionAsync(id);
        await bruno.SaveDraftAsync(id, 1, CatalogDriver.PassFail("B"));

        using var published = await ana.PostAsync($"/checklists/{id}/publish", new { version = 1, revision = seen });
        using var saved = await ana.PutAsync($"/checklists/{id}/draft",
            new { version = 1, revision = seen, items = new[] { CatalogDriver.PassFail("C") } });
        using var withoutRevision = await ana.PutAsync($"/checklists/{id}/draft",
            new { version = 1, items = new[] { CatalogDriver.PassFail("C") } });

        foreach (var refused in new[] { published, saved, withoutRevision })
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "draft_changed");
        Assert.Equal(["B"], Prompts(Version(await ana.ReadAsync($"/checklists/{id}"), 1)));
    }

    [Fact]
    public async Task Save_repeated_after_a_lost_answer_is_accepted()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);
        var request = new { version = 1, items = new[] { CatalogDriver.PassFail(" A "), CatalogDriver.PassFail("B") } };

        var first = await CatalogDriver.OkAsync(api.PutAsync($"/checklists/{id}/draft", request));
        var second = await CatalogDriver.OkAsync(api.PutAsync($"/checklists/{id}/draft", request));

        Assert.Equal(first.GetRawText(), second.GetRawText());
    }

    [Fact]
    public async Task Simultaneous_publications_create_one_version()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);
        await api.SaveDraftAsync(id, 1, CatalogDriver.PassFail("A"));

        var revision = await api.RevisionAsync(id);

        var answers = await Task.WhenAll(Enumerable.Range(0, 6)
            .Select(_ => api.PostAsync($"/checklists/{id}/publish", new { version = 1, revision })));

        Assert.Single(answers, a => a.StatusCode == HttpStatusCode.OK);
        foreach (var refused in answers.Where(a => a.StatusCode != HttpStatusCode.OK))
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "version_already_published");
    }

    [Fact]
    public async Task A_draft_opened_before_a_publication_does_not_overwrite_it()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync();

        using var late = await api.PutAsync($"/checklists/{id}/draft",
            new { version = 1, items = new[] { CatalogDriver.PassFail("Late change") } });

        await ProblemAssert.IsAsync(late, HttpStatusCode.Conflict, "version_already_published");
    }

    [Theory]
    [InlineData(40, HttpStatusCode.OK)]
    [InlineData(41, HttpStatusCode.UnprocessableEntity)]
    public async Task Items_that_ask_for_a_photo_fit_in_one_inspection(int amount, HttpStatusCode expected)
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var checklist = await supervisor.ChecklistAsync(published: false);
        var items = Enumerable.Range(1, amount).Select(i => CatalogDriver.PassFail($"Item {i}", photo: true));

        using var response = await supervisor.PutAsync($"/checklists/{checklist}/draft", new { version = 1, items });

        Assert.Equal(expected, response.StatusCode);
    }

    [Fact]
    public async Task Draft_saved_before_the_limit_of_photos_is_not_published()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var checklist = await supervisor.ChecklistAsync(published: false);
        var items = Enumerable.Range(1, 41).Select(i => CatalogDriver.PassFail($"Item {i}"));
        await CatalogDriver.OkAsync(supervisor.PutAsync($"/checklists/{checklist}/draft", new { version = 1, items }));
        await fixture.TamperAsync("""
            UPDATE checklist_items SET photo_on_failure = true
            WHERE version_id IN (SELECT id FROM checklist_versions WHERE checklist_id = @p0)
            """, checklist);

        using var refused = await supervisor.PostAsync($"/checklists/{checklist}/publish",
            new { version = 1, revision = await supervisor.RevisionAsync(checklist) });

        Assert.Equal(HttpStatusCode.UnprocessableEntity, refused.StatusCode);
    }

    [Fact]
    public async Task Empty_draft_is_not_published()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);
        using var withoutDraft = await api.PostAsync($"/checklists/{id}/publish", new { version = 1 });
        await api.SaveDraftAsync(id, 1);
        using var withoutItems = await api.PostAsync($"/checklists/{id}/publish",
            new { version = 1, revision = await api.RevisionAsync(id) });

        await ProblemAssert.IsAsync(withoutDraft, HttpStatusCode.Conflict, "draft_empty");
        await ProblemAssert.IsAsync(withoutItems, HttpStatusCode.Conflict, "draft_empty");
    }

    public static TheoryData<string> InvalidItems =>
    [
        """{ "prompt": "", "kind": "pass_fail" }""",
        """{ "prompt": "Pressure", "kind": "number", "minimum": 10, "maximum": 5 }""",
        """{ "prompt": "Pressure", "kind": "number", "minimum": 0.0001 }""",
        """{ "prompt": "Pressure", "kind": "number", "maximum": 5000000000 }""",
        """{ "prompt": "Pin", "kind": "pass_fail", "unit": "bar" }""",
        """{ "prompt": "Note", "kind": "text", "critical": true }""",
        """{ "prompt": "Pin", "kind": "pass_fail", "itemKey": "0f0c4a52-4a0b-4a57-9b2f-6f2d3b1c9e10" }"""
    ];

    [Theory]
    [MemberData(nameof(InvalidItems))]
    public async Task Invalid_item_is_refused(string item)
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync(published: false);

        using var response = await api.PutAsync($"/checklists/{id}/draft",
            new { version = 1, items = new[] { JsonSerializer.Deserialize<JsonElement>(item) } });

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    [Theory]
    [InlineData("UPDATE checklist_versions SET number = 9 WHERE checklist_id = {0}")]
    [InlineData("UPDATE checklist_versions SET published_at = NULL WHERE checklist_id = {0}")]
    [InlineData("""
        UPDATE checklist_items SET prompt = 'x'
        WHERE version_id IN (SELECT id FROM checklist_versions WHERE checklist_id = {0})
        """)]
    [InlineData("""
        DELETE FROM checklist_items
        WHERE version_id IN (SELECT id FROM checklist_versions WHERE checklist_id = {0})
        """)]
    [InlineData("""
        INSERT INTO checklist_items (id, version_id, item_key, position, prompt, kind, required, photo_on_failure, critical)
        SELECT gen_random_uuid(), id, gen_random_uuid(), 99, 'x', 'text', false, false, false
        FROM checklist_versions WHERE checklist_id = {0}
        """)]
    public async Task Database_refuses_a_change_to_a_published_version(string sql)
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var id = await api.ChecklistAsync();

        await fixture.InDatabaseAsync(async db =>
        {
            var refused = await Assert.ThrowsAsync<PostgresException>(
                () => db.Database.ExecuteSqlRawAsync(sql, [id], TestContext.Current.CancellationToken));
            Assert.Equal(PostgresErrorCodes.RestrictViolation, refused.SqlState);
        });
    }

    private static JsonElement Version(JsonElement checklist, int number) =>
        checklist.GetProperty("versions").EnumerateArray().Single(v => v.GetProperty("number").GetInt32() == number);

    private static string[] Prompts(JsonElement version) =>
        [.. version.GetProperty("items").EnumerateArray().Select(i => i.GetProperty("prompt").GetString()!)];
}
