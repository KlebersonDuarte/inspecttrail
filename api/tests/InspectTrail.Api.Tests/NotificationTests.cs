using System.Net;
using System.Threading.Channels;
using InspectTrail.Api.Notifications;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace InspectTrail.Api.Tests;

public sealed class NotificationTests(ApiFixture fixture) : IAsyncLifetime
{
    private readonly FakePushSender sender = new();
    private WebApplicationFactory<Program> api = null!;
    private CatalogDriver catalog = null!;
    private PhoneDriver ana = null!;
    private PhoneDriver bruno = null!;

    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    public async ValueTask InitializeAsync()
    {
        api = fixture.CreateApi(tokens: new ApiFixture.FakeTokenVerifier(), configure: host =>
            host.ConfigureTestServices(services =>
            {
                services.AddSingleton(new AssignmentNotifier(true));
                services.AddSingleton<IPushSender>(sender);
                services.AddHostedService<NotificationWorker>();
            }));
        catalog = await CatalogDriver.ForSupervisorAsync(fixture, api);
        ana = await PhoneDriver.CreateAsync(fixture, api);
        bruno = await PhoneDriver.CreateAsync(fixture, api);
    }

    [Fact]
    public async Task New_assignment_reaches_every_phone_of_the_technician_without_naming_anyone()
    {
        var (first, second) = (NewId(), NewId());
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(first));
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(first));
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(second));
        await CatalogDriver.OkAsync(bruno.KeepAddressAsync(NewId()));

        var equipment = await catalog.EquipmentAsync("Pump of Marta");
        await catalog.AssignAsync(equipment, ana.Technician.Id);

        var sent = await sender.NextAsync();
        Assert.Equal([.. new[] { first, second }.Order()], sent.Installations.Order());
        Assert.Matches("^EQ-[0-9]{6}, due ", sent.Message.Body);
        Assert.Equal(equipment.ToString(), sent.Message.Data["equipmentId"]);
        Assert.DoesNotContain("Marta", sent.Message.Title + sent.Message.Body, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Each_notification_tells_how_many_inspections_are_open()
    {
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(NewId()));
        await catalog.AssignAsync(await catalog.EquipmentAsync(), bruno.Technician.Id);

        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);
        Assert.DoesNotContain("open", (await sender.NextAsync()).Message.Body, StringComparison.Ordinal);

        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);
        Assert.EndsWith(". You have 2 open inspections.", (await sender.NextAsync()).Message.Body, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Only_a_new_technician_or_a_reopened_assignment_notifies_again()
    {
        var (anas, brunos) = (NewId(), NewId());
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(anas));
        await CatalogDriver.OkAsync(bruno.KeepAddressAsync(brunos));
        var assignment = await CatalogDriver.CreatedIdAsync(
            catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id));
        Assert.Equal([anas], (await sender.NextAsync()).Installations);

        await CatalogDriver.OkAsync(catalog.PatchAsync(
            $"/assignments/{assignment}", new { dueOn = CatalogDriver.Today.AddDays(3) }));
        await CatalogDriver.OkAsync(catalog.PatchAsync(
            $"/assignments/{assignment}", new { technicianId = ana.Technician.Id }));
        await CatalogDriver.OkAsync(catalog.PatchAsync(
            $"/assignments/{assignment}", new { technicianId = bruno.Technician.Id }));
        Assert.Equal([brunos], (await sender.NextAsync()).Installations);

        await CatalogDriver.OkAsync(catalog.PostAsync($"/assignments/{assignment}/cancel"));
        await CatalogDriver.OkAsync(catalog.PostAsync($"/assignments/{assignment}/reopen"));
        Assert.Equal([brunos], (await sender.NextAsync()).Installations);
        Assert.True(sender.IsQuiet);
    }

    [Fact]
    public async Task Returned_inspection_tells_who_will_correct_it()
    {
        await CatalogDriver.OkAsync(bruno.KeepAddressAsync(NewId()));
        var document = await ana.InspectAsync(await catalog.EquipmentAsync());
        await ana.SendAsync(document);

        await CatalogDriver.OkAsync(catalog.PostAsync($"/inspections/{document["inspectionId"]!.GetValue<Guid>()}/return",
            new { reason = "Photo is dark", technicianId = bruno.Technician.Id, dueOn = CatalogDriver.Today }));

        var sent = await sender.NextAsync();
        Assert.Equal("An inspection needs correction", sent.Message.Title);
        Assert.DoesNotContain("dark", sent.Message.Body, StringComparison.Ordinal);
    }

    [Fact]
    public async Task Address_belongs_to_the_last_person_who_signed_in()
    {
        var shared = NewId();
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(shared));
        await CatalogDriver.OkAsync(bruno.KeepAddressAsync(shared));
        await CatalogDriver.OkAsync(ana.ForgetAddressAsync(shared));

        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);
        await catalog.AssignAsync(await catalog.EquipmentAsync(), bruno.Technician.Id);

        Assert.Equal([shared], (await sender.NextAsync()).Installations);
        Assert.True(sender.IsQuiet);

        await CatalogDriver.OkAsync(bruno.ForgetAddressAsync(shared));
        Assert.False(await IsKnownAsync(shared));
    }

    [Fact]
    public async Task Address_that_no_longer_exists_is_forgotten()
    {
        var (gone, kept) = (NewId(), NewId());
        sender.Gone.Add(gone);
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(gone));
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(kept));

        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);
        await sender.NextAsync();
        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);

        Assert.Equal([kept], (await sender.NextAsync()).Installations);
        Assert.False(await IsKnownAsync(gone));
    }

    [Fact]
    public async Task Failure_at_Google_does_not_stop_the_next_notification()
    {
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(NewId()));
        sender.FailNext = true;

        await catalog.AssignAsync(await catalog.EquipmentAsync(), ana.Technician.Id);
        var second = await catalog.EquipmentAsync();
        await catalog.AssignAsync(second, ana.Technician.Id);

        Assert.Equal(second.ToString(), (await sender.NextAsync()).Message.Data["equipmentId"]);
    }

    [Fact]
    public async Task Bad_address_and_supervisor_are_refused()
    {
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await ana.KeepAddressAsync(" ")).StatusCode);
        Assert.Equal(HttpStatusCode.UnprocessableEntity, (await ana.KeepAddressAsync(new string('a', 201))).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden,
            (await catalog.PutAsync("/notifications/phone", new { installationId = "x" })).StatusCode);
    }

    [Fact]
    public async Task Without_a_credential_assignments_still_work()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        await CatalogDriver.OkAsync(ana.KeepAddressAsync(NewId()));
        await CatalogDriver.CreatedIdAsync(
            supervisor.AssignAsync(await supervisor.EquipmentAsync(), ana.Technician.Id));
        Assert.Null(fixture.Api.Services.GetService<IPushSender>());
    }

    private static string NewId() => Guid.NewGuid().ToString("N");

    private async Task<bool> IsKnownAsync(string installation)
    {
        var known = false;
        await fixture.InDatabaseAsync(async db =>
            known = await db.NotifiedPhones.AnyAsync(p => p.InstallationId == installation, Cancellation));
        return known;
    }

    public async ValueTask DisposeAsync()
    {
        catalog.Dispose();
        ana.Dispose();
        bruno.Dispose();
        await api.DisposeAsync();
    }

    private sealed record Sent(IReadOnlyList<string> Installations, PushMessage Message);

    private sealed class FakePushSender : IPushSender
    {
        private readonly Channel<Sent> sent = Channel.CreateUnbounded<Sent>();

        public HashSet<string> Gone { get; } = [];
        public bool FailNext { get; set; }
        public bool IsQuiet => !sent.Reader.TryPeek(out _);

        public Task<IReadOnlyList<string>> SendAsync(
            IReadOnlyList<string> installations, PushMessage message, CancellationToken cancellation)
        {
            if (FailNext)
            {
                FailNext = false;
                throw new HttpRequestException("unreachable");
            }

            sent.Writer.TryWrite(new Sent(installations, message));
            return Task.FromResult<IReadOnlyList<string>>([.. installations.Where(Gone.Contains)]);
        }

        public async Task<Sent> NextAsync() =>
            await sent.Reader.ReadAsync(Cancellation).AsTask().WaitAsync(TimeSpan.FromSeconds(10), Cancellation);
    }
}
