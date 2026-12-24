using System.Net;
using System.Text.Json;
using System.Text.Json.Nodes;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Tickets;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace InspectTrail.Api.Tests;

public sealed class TicketTests(ApiFixture fixture) : IAsyncLifetime
{
    private readonly FakeSupportFlow supportFlow = new();
    private readonly MovableTime time = new();
    private WebApplicationFactory<Program> api = null!;
    private CatalogDriver catalog = null!;
    private PhoneDriver phone = null!;

    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    public async ValueTask InitializeAsync()
    {
        var database = await fixture.CreateDatabaseAsync();
        await DatabaseSetup.MigrateAsync(database);
        api = CreateApi(database, connected: true);
        catalog = await CatalogDriver.ForSupervisorAsync(fixture, api);
        phone = await PhoneDriver.CreateAsync(fixture, api);
    }

    private WebApplicationFactory<Program> CreateApi(string database, bool connected) => fixture.CreateApi(
        connection: database, tokens: new ApiFixture.FakeTokenVerifier(), configure: host =>
        {
            if (connected)
            {
                host.UseSetting("SupportFlow:Url", "https://supportflow.test");
                host.UseSetting("SupportFlow:Email", "inspecttrail@example.com");
                host.UseSetting("SupportFlow:Password", "test-only");
            }

            host.ConfigureTestServices(services =>
            {
                services.AddSingleton<TimeProvider>(time);
                if (!connected) return;
                services.AddHttpClient<SupportFlowClient>().ConfigurePrimaryHttpMessageHandler(() => supportFlow);
                services.Remove(services.Single(s => s.ImplementationType == typeof(TicketWorker)));
            });
        });

    [Fact]
    public async Task Critical_failure_opens_one_ticket_with_its_photos()
    {
        var equipment = await EquipmentAsync("Pump room extinguisher");
        var document = await phone.InspectAsync(equipment, failed: true);
        document["answers"]![0]!["note"] = "Seal broken";
        phone.SignAs(document, "Marta Reis");
        for (var i = 0; i < 4; i++) phone.AddPhoto(document);
        await phone.SendAsync(document);

        await WorkAsync();

        var opened = Assert.Single(supportFlow.Tickets);
        Assert.Equal(3, opened.Photos);
        Assert.Contains("Pin is in place", opened.Title, StringComparison.Ordinal);
        Assert.Contains("Pump room extinguisher", opened.Description, StringComparison.Ordinal);
        Assert.Contains("Seal broken", opened.Description, StringComparison.Ordinal);
        Assert.Contains("3 de 4", opened.Description, StringComparison.Ordinal);
        Assert.Contains(document["inspectionId"]!.GetValue<Guid>().ToString(), opened.Description, StringComparison.Ordinal);
        Assert.DoesNotContain("Marta", opened.Description, StringComparison.Ordinal);
        var shown = await OnlyAsync();
        Assert.Equal("opened", shown.GetProperty("state").GetString());
        Assert.Equal(opened.Protocol, shown.GetProperty("protocol").GetString());
        var details = await catalog.ReadAsync($"/inspections/{document["inspectionId"]!.GetValue<Guid>()}");
        Assert.Equal(opened.Protocol, details.GetProperty("tickets")[0].GetProperty("protocol").GetString());
    }

    [Fact]
    public async Task Item_that_is_not_critical_or_passed_opens_nothing()
    {
        await FailAsync(await EquipmentAsync(critical: false));
        await phone.SendAsync(await phone.InspectAsync(await EquipmentAsync()));

        await WorkAsync();

        Assert.Empty(supportFlow.Tickets);
        Assert.Empty(await ListAsync());
    }

    [Fact]
    public async Task Inspection_is_accepted_during_an_outage_and_the_ticket_opens_once_afterwards()
    {
        supportFlow.Down = true;
        await FailAsync(await EquipmentAsync());

        for (var i = 0; i < 4; i++) await WorkAsync();
        var waiting = await OnlyAsync();
        Assert.Equal(("waiting", "unavailable"),
            (waiting.GetProperty("state").GetString(), waiting.GetProperty("problem").GetString()));

        supportFlow.Down = false;
        await WorkAsync();
        Assert.Empty(supportFlow.Tickets);
        time.Ahead += TimeSpan.FromMinutes(1);
        await WorkAsync();
        await WorkAsync();

        Assert.Single(supportFlow.Tickets);
        var opened = await OnlyAsync();
        Assert.Equal("opened", opened.GetProperty("state").GetString());
        Assert.Equal(JsonValueKind.Null, opened.GetProperty("problem").ValueKind);
    }

    [Fact]
    public async Task Lost_answer_does_not_open_a_second_ticket()
    {
        var document = await phone.InspectAsync(await EquipmentAsync(), failed: true);
        phone.AddPhoto(document);
        await phone.SendAsync(document);
        supportFlow.LoseNextAnswer = true;

        await WorkAsync();
        Assert.Equal("waiting", (await OnlyAsync()).GetProperty("state").GetString());
        time.Ahead += TimeSpan.FromMinutes(1);
        await WorkAsync();

        Assert.Equal(Assert.Single(supportFlow.Tickets).Protocol,
            (await OnlyAsync()).GetProperty("protocol").GetString());
    }

    [Fact]
    public async Task Next_failure_waits_while_the_first_ticket_has_no_answer()
    {
        var equipment = await EquipmentAsync();
        await FailAsync(equipment);
        supportFlow.LoseNextAnswer = true;
        await WorkAsync();
        await FailAsync(equipment);

        await WorkAsync();
        Assert.Single(supportFlow.Tickets);
        time.Ahead += TimeSpan.FromMinutes(1);
        await WorkAsync();
        await WorkAsync();

        Assert.Single(supportFlow.Tickets);
        Assert.Equal(2, (await ListAsync()).Count(t => t.GetProperty("protocol").GetString() == "SF-000001"));
    }

    [Theory]
    [InlineData("Open", 1)]
    [InlineData("InProgress", 1)]
    [InlineData("Resolved", 2)]
    [InlineData("Closed", 2)]
    [InlineData("Cancelled", 2)]
    public async Task Repeated_failure_joins_an_active_ticket_and_mentions_a_finished_one(string status, int tickets)
    {
        var equipment = await EquipmentAsync();
        await FailAsync(equipment);
        await WorkAsync();
        supportFlow.Tickets[0].Status = status;

        await FailAsync(equipment);
        await WorkAsync();

        Assert.Equal(tickets, supportFlow.Tickets.Count);
        if (tickets == 2)
            Assert.Contains("SF-000001", supportFlow.Tickets[1].Description, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Failure_of_a_new_checklist_version_is_still_the_same_failure()
    {
        var checklist = await catalog.ChecklistAsync(published: false);
        await catalog.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Pin", critical: true));
        var published = await catalog.PublishAsync(checklist, 1);
        var item = published.GetProperty("versions")[0].GetProperty("items")[0].GetProperty("itemKey").GetGuid();
        var equipment = await catalog.EquipmentAsync(checklist: checklist);
        await FailAsync(equipment);
        await catalog.SaveDraftAsync(checklist, 2, CatalogDriver.PassFail("Safety pin", item, critical: true));
        await catalog.PublishAsync(checklist, 2);
        await FailAsync(equipment);

        await WorkAsync();
        await WorkAsync();

        Assert.Single(supportFlow.Tickets);
    }

    [Fact]
    public async Task Other_equipment_has_a_ticket_of_its_own()
    {
        var checklist = await CriticalChecklistAsync();
        await FailAsync(await catalog.EquipmentAsync(checklist: checklist));
        await FailAsync(await catalog.EquipmentAsync(checklist: checklist));

        await WorkAsync();
        await WorkAsync();

        Assert.Equal(2, supportFlow.Tickets.Count);
    }

    [Fact]
    public async Task Wrong_settings_wait_and_go_on_alone_after_the_correction()
    {
        supportFlow.RefusePassword = true;
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        Assert.Equal("sign_in_refused", (await OnlyAsync()).GetProperty("problem").GetString());

        supportFlow.RefusePassword = false;
        supportFlow.Category = "Redes";
        time.Ahead += TimeSpan.FromMinutes(6);
        await WorkAsync();
        var waiting = await OnlyAsync();
        Assert.Equal(("waiting", "category_missing"),
            (waiting.GetProperty("state").GetString(), waiting.GetProperty("problem").GetString()));

        supportFlow.Category = "equipamentos";
        time.Ahead += TimeSpan.FromMinutes(6);
        await WorkAsync();
        Assert.Single(supportFlow.Tickets);
    }

    [Fact]
    public async Task Expired_session_signs_in_again()
    {
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        supportFlow.Token = "token-2";

        await FailAsync(await EquipmentAsync());
        await WorkAsync();

        Assert.Equal((2, 2), (supportFlow.Tickets.Count, supportFlow.SignIns));
    }

    [Fact]
    public async Task Refused_photos_do_not_stop_the_ticket()
    {
        supportFlow.RefusePhotos = true;
        var document = await phone.InspectAsync(await EquipmentAsync(), failed: true);
        phone.AddPhoto(document);
        await phone.SendAsync(document);

        await WorkAsync();

        var opened = Assert.Single(supportFlow.Tickets);
        Assert.Equal(0, opened.Photos);
        Assert.Contains("não puderam ser anexadas", opened.Description, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Photo_missing_in_the_storage_does_not_stop_the_ticket()
    {
        var document = await phone.InspectAsync(await EquipmentAsync(), failed: true);
        var photo = phone.AddPhoto(document);
        await phone.SendAsync(document);
        await fixture.DeleteStoredFileAsync(document["inspectionId"]!.GetValue<Guid>(), photo);

        await WorkAsync();

        Assert.Contains("0 de 1", Assert.Single(supportFlow.Tickets).Description, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Refused_text_asks_for_attention_and_can_be_tried_again()
    {
        supportFlow.RefuseText = true;
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        var refused = await OnlyAsync();
        Assert.Equal("attention", refused.GetProperty("state").GetString());

        supportFlow.RefuseText = false;
        await WorkAsync();
        Assert.Empty(supportFlow.Tickets);
        var retry = $"/tickets/{refused.GetProperty("id").GetGuid()}/retry";
        await Task.WhenAll(
            CatalogDriver.OkAsync(catalog.PostAsync(retry)), CatalogDriver.OkAsync(catalog.PostAsync(retry)));
        await WorkAsync();
        Assert.Single(supportFlow.Tickets);

        var opened = await CatalogDriver.OkAsync(catalog.PostAsync(retry));
        Assert.Equal("opened", opened.GetProperty("state").GetString());
        Assert.False(await WorkAsync());
    }

    [Fact]
    public async Task Longest_texts_fit_in_the_ticket()
    {
        var checklist = await catalog.ChecklistAsync(published: false);
        await catalog.SaveDraftAsync(checklist, 1,
            CatalogDriver.PassFail(string.Concat(Enumerable.Repeat("🧯", 100)), critical: true));
        await catalog.PublishAsync(checklist, 1);
        var equipment = await catalog.EquipmentAsync(new string('W', 100), checklist);
        var document = await phone.InspectAsync(equipment, failed: true);
        document["answers"]![0]!["note"] = new string('n', 500);
        await phone.SendAsync(document);

        await WorkAsync();

        var title = Assert.Single(supportFlow.Tickets).Title;
        Assert.EndsWith("🧯…", title, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Workers_at_the_same_time_open_one_ticket()
    {
        await FailAsync(await EquipmentAsync());

        await Task.WhenAll(Enumerable.Range(0, 6).Select(_ => WorkAsync()));

        Assert.Single(supportFlow.Tickets);
    }

    [Fact]
    public async Task Panel_follows_the_status_of_the_ticket()
    {
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        supportFlow.Tickets[0].Status = "InProgress";

        await WorkAsync();
        Assert.Equal("Open", (await OnlyAsync()).GetProperty("remoteStatus").GetString());
        time.Ahead += TimeSpan.FromMinutes(6);
        await WorkAsync();
        Assert.Equal("InProgress", (await OnlyAsync()).GetProperty("remoteStatus").GetString());

        supportFlow.Down = true;
        time.Ahead += TimeSpan.FromMinutes(6);
        Assert.False(await WorkAsync());
        Assert.Equal("InProgress", (await OnlyAsync()).GetProperty("remoteStatus").GetString());
    }

    [Theory]
    [InlineData(false, false)]
    [InlineData(true, false)]
    [InlineData(true, true)]
    public async Task Photo_lost_between_two_attempts_does_not_block_anything(bool firstArrived, bool olderSupportFlow)
    {
        supportFlow.HidesOriginal = olderSupportFlow;
        var equipment = await EquipmentAsync();
        var document = await phone.InspectAsync(equipment, failed: true);
        var photo = phone.AddPhoto(document);
        await phone.SendAsync(document);
        supportFlow.LoseNextAnswer = true;
        await WorkAsync();
        if (!firstArrived) supportFlow.Tickets.Clear();
        await fixture.DeleteStoredFileAsync(document["inspectionId"]!.GetValue<Guid>(), photo);
        time.Ahead += TimeSpan.FromMinutes(1);

        await WorkAsync();

        Assert.Equal(olderSupportFlow ? "attention" : "opened", (await OnlyAsync()).GetProperty("state").GetString());
        Assert.Equal(firstArrived ? 1 : 0, Assert.Single(supportFlow.Tickets).Photos);
        await FailAsync(equipment);
        await WorkAsync();
        Assert.Contains(await ListAsync(), t => t.GetProperty("state").GetString() == "opened");
        Assert.DoesNotContain(await ListAsync(), t => t.GetProperty("state").GetString() == "waiting");
    }

    [Fact]
    public async Task Wrong_address_does_not_make_tickets_disappear()
    {
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        supportFlow.WrongAddress = true;
        time.Ahead += TimeSpan.FromMinutes(6);

        await WorkAsync();

        Assert.Equal("Open", (await OnlyAsync()).GetProperty("remoteStatus").GetString());
    }

    [Fact]
    public async Task Ticket_that_SupportFlow_lost_can_be_opened_again()
    {
        await FailAsync(await EquipmentAsync());
        await WorkAsync();
        supportFlow.Tickets.Clear();
        time.Ahead += TimeSpan.FromMinutes(6);
        await WorkAsync();
        var gone = await OnlyAsync();
        Assert.Equal("NotFound", gone.GetProperty("remoteStatus").GetString());

        await CatalogDriver.OkAsync(catalog.PostAsync($"/tickets/{gone.GetProperty("id").GetGuid()}/retry"));
        await WorkAsync();

        Assert.Single(supportFlow.Tickets);
        Assert.Equal("Open", (await OnlyAsync()).GetProperty("remoteStatus").GetString());
    }

    [Fact]
    public async Task Number_used_again_by_a_recreated_SupportFlow_is_another_ticket()
    {
        var pump = await EquipmentAsync("Pump");
        await FailAsync(pump);
        await WorkAsync();
        supportFlow.Tickets.Clear();
        await FailAsync(await EquipmentAsync("Fan"));
        await WorkAsync();
        Assert.Equal("SF-000001", Assert.Single(supportFlow.Tickets).Protocol);
        supportFlow.Tickets[0].Status = "InProgress";

        await FailAsync(pump);
        await WorkAsync();

        Assert.Equal(2, supportFlow.Tickets.Count);
        Assert.Contains("Pump", supportFlow.Tickets[1].Description, StringComparison.Ordinal);
        time.Ahead += TimeSpan.FromMinutes(6);
        for (var i = 0; i < 4; i++) await WorkAsync();
        var shown = (await ListAsync()).Select(t =>
            (t.GetProperty("equipmentName").GetString(), t.GetProperty("remoteStatus").GetString())).ToHashSet();
        Assert.Equal([("Pump", "Open"), ("Fan", "InProgress"), ("Pump", "NotFound")], shown);
    }

    [Fact]
    public async Task Oldest_waiting_ticket_never_falls_off_the_list()
    {
        await FailAsync(await EquipmentAsync("Forgotten"));
        await fixture.InDatabaseAsync(async db =>
        {
            var waiting = await db.FailureTickets.AsNoTracking().SingleAsync(Cancellation);
            var item = await db.Set<ChecklistItem>().AsNoTracking().SingleAsync(i => i.Id == waiting.ItemId, Cancellation);
            for (var i = 1; i <= 200; i++)
            {
                var other = new ChecklistItem
                {
                    Id = Guid.NewGuid(),
                    VersionId = item.VersionId,
                    ItemKey = Guid.NewGuid(),
                    Position = i + 1,
                    Prompt = "x",
                    Kind = item.Kind,
                    Required = true,
                    PhotoOnFailure = false,
                    Critical = true
                };
                db.Add(other);
                db.Add(new FailureTicket
                {
                    Id = Guid.NewGuid(),
                    InspectionId = waiting.InspectionId,
                    ItemId = other.Id,
                    EquipmentId = waiting.EquipmentId,
                    ItemKey = other.ItemKey,
                    CreatedAt = waiting.CreatedAt.AddMinutes(i),
                    NextAttemptAt = waiting.CreatedAt,
                    State = TicketState.Opened,
                    Protocol = $"SF-{i}"
                });
            }

            await db.Database.ExecuteSqlRawAsync(
                "ALTER TABLE checklist_items DISABLE TRIGGER checklist_items_published", Cancellation);
            await db.SaveChangesAsync(Cancellation);
        }, api);

        var list = await catalog.ReadAsync("/tickets");

        Assert.Equal("waiting", list.GetProperty("items")[0].GetProperty("state").GetString());
        Assert.Equal(200, list.GetProperty("items").GetArrayLength());
        Assert.Equal((1, true), (list.GetProperty("unopened").GetInt32(), list.GetProperty("hasMore").GetBoolean()));
    }

    [Fact]
    public async Task Without_SupportFlow_the_failure_is_kept_for_later()
    {
        var database = await fixture.CreateDatabaseAsync();
        await DatabaseSetup.MigrateAsync(database);
        await using var alone = CreateApi(database, connected: false);
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture, alone);
        using var other = await PhoneDriver.CreateAsync(fixture, alone);
        var checklist = await supervisor.ChecklistAsync(published: false);
        await supervisor.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Pin", critical: true));
        await supervisor.PublishAsync(checklist, 1);
        await other.SendAsync(await other.InspectAsync(
            await supervisor.EquipmentAsync(checklist: checklist), failed: true));

        var list = await supervisor.ReadAsync("/tickets");

        Assert.False(list.GetProperty("connected").GetBoolean());
        Assert.Equal("waiting", Assert.Single(list.GetProperty("items").EnumerateArray()).GetProperty("state").GetString());
        Assert.DoesNotContain(alone.Services.GetServices<IHostedService>(), service => service is TicketWorker);
    }

    [Fact]
    public async Task Technician_does_not_see_tickets()
    {
        using var client = fixture.ClientFor(phone.Technician.FirebaseUid, api);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync("/api/v1/tickets", Cancellation)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await catalog.PostAsync($"/tickets/{Guid.NewGuid()}/retry")).StatusCode);
    }

    [Theory]
    [InlineData("http://supportflow.test", false)]
    [InlineData("supportflow", true)]
    [InlineData("ftp://supportflow.test", true)]
    public void Unsafe_address_stops_the_start(string url, bool development)
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["SupportFlow:Url"] = url,
            ["SupportFlow:Email"] = "a@example.com",
            ["SupportFlow:Password"] = "x"
        }).Build();
        Assert.Throws<InvalidOperationException>(() => SupportFlowSettings.Read(configuration, development));
    }

    private async Task<Guid> CriticalChecklistAsync(bool critical = true)
    {
        var checklist = await catalog.ChecklistAsync(published: false);
        await catalog.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Pin is in place", critical: critical));
        await catalog.PublishAsync(checklist, 1);
        return checklist;
    }

    private async Task<Guid> EquipmentAsync(string name = "Extinguisher", bool critical = true) =>
        await catalog.EquipmentAsync(name, await CriticalChecklistAsync(critical));

    private async Task<JsonObject> FailAsync(Guid equipment)
    {
        var document = await phone.InspectAsync(equipment, failed: true);
        await phone.SendAsync(document);
        return document;
    }

    private async Task<bool> WorkAsync()
    {
        await using var scope = api.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<TicketDesk>().WorkAsync(Cancellation);
    }

    private async Task<List<JsonElement>> ListAsync() =>
        [.. (await catalog.ReadAsync("/tickets")).GetProperty("items").EnumerateArray()];

    private async Task<JsonElement> OnlyAsync() => Assert.Single(await ListAsync());

    public async ValueTask DisposeAsync()
    {
        catalog.Dispose();
        phone.Dispose();
        await api.DisposeAsync();
    }
}
