using System.Net;
using System.Text.Json.Nodes;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Retention;
using InspectTrail.Api.Tickets;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;

namespace InspectTrail.Api.Tests;

public sealed class RetentionTests(ApiFixture fixture) : IAsyncLifetime
{
    private const int Days = 60;

    private readonly MovableTime time = new();
    private string database = null!;
    private WebApplicationFactory<Program> api = null!;
    private CatalogDriver supervisor = null!;
    private PhoneDriver phone = null!;

    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;
    private DateOnly Today => DateOnly.FromDateTime(time.GetUtcNow().UtcDateTime);

    public async ValueTask InitializeAsync()
    {
        database = await fixture.CreateDatabaseAsync();
        await DatabaseSetup.MigrateAsync(database);
        api = fixture.CreateApi(connection: database, tokens: new ApiFixture.FakeTokenVerifier(), configure: host =>
            host.ConfigureTestServices(services => services.AddSingleton<TimeProvider>(time)));
        supervisor = await CatalogDriver.ForSupervisorAsync(fixture, api);
        phone = await PhoneDriver.CreateAsync(fixture, api);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("0")]
    [InlineData("-90")]
    [InlineData("29")]
    [InlineData("five years")]
    public async Task Period_is_required_and_never_too_short(string? days)
    {
        var document = await ApprovedAsync();
        time.Ahead = TimeSpan.FromDays(400);

        var (code, output) = await CleanAsync(days: days);

        Assert.Equal(1, code);
        Assert.Contains("Nothing was deleted", output, StringComparison.Ordinal);
        Assert.True(await ExistsAsync(document));
    }

    [Fact]
    public async Task Without_confirmation_it_only_tells_what_would_happen()
    {
        var document = await ApprovedAsync();
        time.Ahead = TimeSpan.FromDays(Days + 1);

        var (code, output) = await CleanAsync(confirmed: false);

        Assert.Equal(0, code);
        Assert.Contains("1 would be deleted", output, StringComparison.Ordinal);
        Assert.True(await ExistsAsync(document));
        await SupervisorReadsAsync(document, HttpStatusCode.OK);
    }

    [Fact]
    public async Task Expired_inspection_disappears_and_its_receipt_still_proves_the_chain()
    {
        var equipment = await supervisor.EquipmentAsync();
        var assignment = await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, phone.Technician.Id));
        var old = await SendAsync(equipment, signed: true);
        await ApproveAsync(old);
        time.Ahead = TimeSpan.FromDays(Days);
        var recent = await ApprovedAsync();
        time.Ahead = TimeSpan.FromDays(Days + 1);

        var (code, output) = await CleanAsync();

        Assert.Equal(0, code);
        Assert.Contains("1 inspections deleted", output, StringComparison.Ordinal);
        Assert.False(await ExistsAsync(old));
        Assert.True(await ExistsAsync(recent));
        await SupervisorReadsAsync(old, HttpStatusCode.NotFound);
        await SupervisorReadsAsync(recent, HttpStatusCode.OK);
        Assert.False(await HasFilesAsync(old));
        Assert.True(await HasFilesAsync(recent));
        await fixture.InDatabaseAsync(async db =>
        {
            Assert.False(await db.Assignments.AnyAsync(a => a.Id == assignment, Cancellation));
            Assert.Equal(2, await db.Receipts.CountAsync(Cancellation));
            Assert.NotNull((await db.Deletions.SingleAsync(Cancellation)).FilesDeletedAt);
        }, api);

        await ApprovedAsync();
        var report = await StoreCheck.ExamineAsync(api.Services, Cancellation);
        Assert.Empty(report.Problems);
        Assert.Equal((2, 1), (report.Inspections, report.Deleted));
    }

    [Fact]
    public async Task Whatever_still_needs_a_person_stays_and_is_reported()
    {
        var unreviewed = await SendAsync(await supervisor.EquipmentAsync());
        var returned = await SendAsync(await supervisor.EquipmentAsync());
        await ReturnAsync(returned);
        var unsent = await ApprovedAsync(await CriticalEquipmentAsync(), failed: true);
        time.Ahead = TimeSpan.FromDays(400);

        var (code, output) = await CleanAsync();

        Assert.Equal(0, code);
        Assert.Contains("0 inspections deleted", output, StringComparison.Ordinal);
        Assert.Contains($"Kept {Id(unreviewed)}: they wait for a review", output, StringComparison.Ordinal);
        Assert.Contains($"Kept {Id(returned)}: they have an open correction", output, StringComparison.Ordinal);
        Assert.Contains($"Kept {Id(unsent)}: they have a ticket", output, StringComparison.Ordinal);
        foreach (var document in new[] { unreviewed, returned, unsent }) Assert.True(await ExistsAsync(document));
    }

    [Fact]
    public async Task Original_leaves_together_with_its_correction()
    {
        var equipment = await supervisor.EquipmentAsync();
        var original = await SendAsync(equipment);
        await ReturnAsync(original);
        time.Ahead = TimeSpan.FromDays(Days);
        var correction = await SendAsync(equipment, correctionOf: Id(original));
        await ApproveAsync(correction);
        time.Ahead = TimeSpan.FromDays(Days + 1);

        await CleanAsync();
        Assert.True(await ExistsAsync(original));

        time.Ahead = TimeSpan.FromDays(Days * 2 + 1);
        await CleanAsync();

        Assert.False(await ExistsAsync(original));
        Assert.False(await ExistsAsync(correction));
        await fixture.InDatabaseAsync(
            async db => Assert.False(await db.Assignments.AnyAsync(Cancellation)), api);
        Assert.Empty((await StoreCheck.ExamineAsync(api.Services, Cancellation)).Problems);
    }

    [Fact]
    public async Task Opened_ticket_leaves_with_the_inspection()
    {
        var document = await ApprovedAsync(await CriticalEquipmentAsync(), failed: true);
        await fixture.InDatabaseAsync(db => db.FailureTickets.ExecuteUpdateAsync(set => set
            .SetProperty(t => t.State, TicketState.Opened).SetProperty(t => t.Protocol, "SF-1"), Cancellation), api);
        time.Ahead = TimeSpan.FromDays(Days + 1);

        await CleanAsync();

        Assert.False(await ExistsAsync(document));
        await fixture.InDatabaseAsync(
            async db => Assert.False(await db.FailureTickets.AnyAsync(Cancellation)), api);
    }

    [Fact]
    public async Task Assignment_stays_while_another_inspection_uses_it()
    {
        var equipment = await supervisor.EquipmentAsync();
        await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(equipment, phone.Technician.Id));
        var first = await phone.InspectAsync(equipment);
        var second = await phone.InspectAsync(equipment);
        await phone.SendAsync(first);
        await ApproveAsync(first);
        time.Ahead = TimeSpan.FromDays(Days);
        Assert.Contains("duplicate_assignment", await phone.SendAsync(second));
        time.Ahead = TimeSpan.FromDays(Days + 1);

        await CleanAsync();

        Assert.False(await ExistsAsync(first));
        Assert.True(await ExistsAsync(second));
        await fixture.InDatabaseAsync(
            async db => Assert.Equal(1, await db.Assignments.CountAsync(Cancellation)), api);
    }

    [Fact]
    public async Task Old_cancelled_assignment_leaves_and_an_open_one_stays()
    {
        var cancelled = await CatalogDriver.CreatedIdAsync(
            supervisor.AssignAsync(await supervisor.EquipmentAsync(), phone.Technician.Id));
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{cancelled}/cancel"));
        var open = await CatalogDriver.CreatedIdAsync(
            supervisor.AssignAsync(await supervisor.EquipmentAsync(), phone.Technician.Id));
        time.Ahead = TimeSpan.FromDays(400);

        await CleanAsync();

        await fixture.InDatabaseAsync(
            async db => Assert.Equal(open, (await db.Assignments.SingleAsync(Cancellation)).Id), api);
    }

    [Fact]
    public async Task Inspection_that_never_finished_arriving_leaves_and_can_come_back()
    {
        var document = await phone.InspectAsync(await supervisor.EquipmentAsync());
        var photo = phone.AddPhoto(document);
        phone.AddPhoto(document);
        await CatalogDriver.OkAsync(phone.StoreAsync(document));
        await CatalogDriver.OkAsync(phone.StoreFileAsync(document, photo));
        time.Ahead = TimeSpan.FromDays(Days + 1);

        await CleanAsync();
        Assert.False(await ExistsAsync(document));
        Assert.False(await HasFilesAsync(document));

        await phone.SendAsync(document);
        await CleanAsync();

        Assert.True(await HasFilesAsync(document));
        Assert.Empty((await StoreCheck.ExamineAsync(api.Services, Cancellation)).Problems);
    }

    [Fact]
    public async Task Files_left_by_a_stopped_storage_are_deleted_by_the_next_run()
    {
        var document = await ApprovedAsync();
        time.Ahead = TimeSpan.FromDays(Days + 1);

        var (code, output) = await CleanAsync(
            storage: "UseDevelopmentStorage=true;DevelopmentStorageProxyUri=http://127.0.0.1:1");

        Assert.Equal(1, code);
        Assert.Contains("could not be deleted. Run the command again", output, StringComparison.Ordinal);
        Assert.False(await ExistsAsync(document));
        Assert.True(await HasFilesAsync(document));

        Assert.Equal(0, (await CleanAsync()).Code);
        Assert.False(await HasFilesAsync(document));
    }

    [Fact]
    public async Task Phone_that_lost_the_answer_gets_the_same_receipt_after_the_deletion()
    {
        var document = await phone.InspectAsync(await supervisor.EquipmentAsync());
        phone.AddPhoto(document);
        await phone.SendAsync(document);
        var before = await CatalogDriver.OkAsync(phone.StoreAsync(document));
        await ApproveAsync(document);
        time.Ahead = TimeSpan.FromDays(Days + 1);
        await CleanAsync();

        var after = await CatalogDriver.OkAsync(phone.StoreAsync(document));

        Assert.Equal(before.GetRawText(), after.GetRawText());
        Assert.False(await ExistsAsync(document));
        document["result"] = "failed";
        using var changed = await phone.StoreAsync(document);
        await ProblemAssert.IsAsync(changed, HttpStatusCode.Conflict, "inspection_content_differs");
    }

    [Fact]
    public async Task Inactive_account_leaves_with_its_last_inspection()
    {
        await ApprovedAsync();
        var blocked = await PhoneDriver.CreateAsync(fixture, api);
        await fixture.InDatabaseAsync(async db =>
        {
            await db.Users.Where(u => u.Id == phone.Technician.Id)
                .ExecuteUpdateAsync(set => set.SetProperty(u => u.Active, false), Cancellation);
            await db.Devices.Where(d => d.TechnicianId == blocked.Technician.Id)
                .ExecuteUpdateAsync(set => set.SetProperty(d => d.RevokedAt, time.GetUtcNow()), Cancellation);
        }, api);

        await CleanAsync();
        Assert.True(await HasAccountAsync(phone));

        time.Ahead = TimeSpan.FromDays(Days + 1);
        var (_, output) = await CleanAsync();

        Assert.False(await HasAccountAsync(phone));
        Assert.True(await HasAccountAsync(blocked));
        Assert.Contains(phone.Technician.FirebaseUid, output, StringComparison.Ordinal);
        Assert.DoesNotContain(phone.Technician.DisplayName, output, StringComparison.Ordinal);
        await fixture.InDatabaseAsync(async db => Assert.Equal(
            blocked.Technician.Id, (await db.Devices.SingleAsync(Cancellation)).TechnicianId), api);
        blocked.Dispose();
    }

    [Fact]
    public async Task Row_removed_without_the_command_is_a_problem()
    {
        var document = await ApprovedAsync();
        await using (var owner = new NpgsqlConnection(database))
        {
            await owner.OpenAsync(Cancellation);
            await using var remove = new NpgsqlCommand("""
                SET inspecttrail.retention = 'on';
                DELETE FROM reviews; DELETE FROM evidence_files; DELETE FROM inspection_answers;
                DELETE FROM inspections;
                """, owner);
            await remove.ExecuteNonQueryAsync(Cancellation);
        }

        var problem = Assert.Single((await StoreCheck.ExamineAsync(api.Services, Cancellation)).Problems);
        Assert.Equal(("inspection_missing", Id(document)), (problem.Code, problem.InspectionId));
    }

    [Theory]
    [InlineData("SET inspecttrail.retention = 'on'; DELETE FROM inspections")]
    [InlineData("INSERT INTO deletions (inspection_id, deleted_at) VALUES (gen_random_uuid(), now())")]
    [InlineData("UPDATE deletions SET files_deleted_at = now()")]
    [InlineData("DELETE FROM deletions")]
    [InlineData("UPDATE receipts SET key_id = 'x'")]
    public Task Server_cannot_delete_or_pretend_that_it_did(string sql) => fixture.InDatabaseAsync(async db =>
    {
        var refused = await Assert.ThrowsAsync<PostgresException>(
            () => db.Database.ExecuteSqlRawAsync(sql, Cancellation));
        Assert.Equal(PostgresErrorCodes.InsufficientPrivilege, refused.SqlState);
    });

    [Fact]
    public async Task Receipts_are_never_deleted()
    {
        await ApprovedAsync();
        await using var owner = new NpgsqlConnection(database);
        await owner.OpenAsync(Cancellation);
        await using var remove = new NpgsqlCommand(
            "SET inspecttrail.retention = 'on'; DELETE FROM receipts", owner);
        await Assert.ThrowsAsync<PostgresException>(() => remove.ExecuteNonQueryAsync(Cancellation));
    }

    private async Task<(int Code, string Output)> CleanAsync(
        bool confirmed = true, string? days = "60", string? storage = null)
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:InspectTrail"] = database,
            ["ConnectionStrings:Storage"] = storage ?? fixture.StorageConnection,
            ["Retention:Days"] = days
        }).Build();
        await using var output = new StringWriter();
        var code = await RetentionCommand.RunAsync(configuration, confirmed, output, time);
        return (code, output.ToString());
    }

    private async Task<JsonObject> SendAsync(
        Guid equipment, bool failed = false, bool signed = false, Guid? correctionOf = null)
    {
        var document = await phone.InspectAsync(equipment, failed, correctionOf);
        phone.AddPhoto(document);
        if (signed) phone.SignAs(document, "Marta Reis");
        await phone.SendAsync(document);
        return document;
    }

    private async Task<JsonObject> ApprovedAsync(Guid? equipment = null, bool failed = false)
    {
        var document = await SendAsync(equipment ?? await supervisor.EquipmentAsync(), failed);
        await ApproveAsync(document);
        return document;
    }

    private async Task<Guid> CriticalEquipmentAsync()
    {
        var checklist = await supervisor.ChecklistAsync(published: false);
        await supervisor.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Pressure is safe", critical: true));
        await supervisor.PublishAsync(checklist, 1);
        return await supervisor.EquipmentAsync(checklist: checklist);
    }

    private Task ApproveAsync(JsonObject document) =>
        CatalogDriver.OkAsync(supervisor.PostAsync($"/inspections/{Id(document)}/approve"));

    private Task ReturnAsync(JsonObject document) =>
        CatalogDriver.OkAsync(supervisor.PostAsync($"/inspections/{Id(document)}/return",
            new { reason = "The photo is dark.", technicianId = phone.Technician.Id, dueOn = Today }));

    private async Task SupervisorReadsAsync(JsonObject document, HttpStatusCode expected)
    {
        using var response = await supervisor.GetAsync($"/inspections/{Id(document)}");
        Assert.Equal(expected, response.StatusCode);
    }

    private async Task<bool> ExistsAsync(JsonObject document)
    {
        var id = Id(document);
        var exists = false;
        await fixture.InDatabaseAsync(
            async db => exists = await db.Inspections.AnyAsync(i => i.Id == id, Cancellation), api);
        return exists;
    }

    private async Task<bool> HasAccountAsync(PhoneDriver driver)
    {
        var exists = false;
        await fixture.InDatabaseAsync(
            async db => exists = await db.Users.AnyAsync(u => u.Id == driver.Technician.Id, Cancellation), api);
        return exists;
    }

    private async Task<bool> HasFilesAsync(JsonObject document)
    {
        var storage = EvidenceStorage.Connect(fixture.StorageConnection);
        foreach (var file in document["files"]!.AsArray())
            if (await storage.ReadAsync(Id(document), file!["id"]!.GetValue<Guid>(), Cancellation) is not null)
                return true;
        return false;
    }

    private static Guid Id(JsonObject document) => document["inspectionId"]!.GetValue<Guid>();

    public async ValueTask DisposeAsync()
    {
        supervisor.Dispose();
        phone.Dispose();
        await api.DisposeAsync();
    }
}
