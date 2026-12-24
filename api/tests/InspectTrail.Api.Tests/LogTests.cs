using System.Collections.Concurrent;
using System.Net;
using InspectTrail.Api.Tickets;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace InspectTrail.Api.Tests;

public sealed class LogTests(ApiFixture fixture)
{
    [Fact]
    public async Task Logs_never_have_names_answers_or_tokens()
    {
        var log = new MemoryLog();
        var supportFlow = new FakeSupportFlow { RefuseText = true };
        await using var api = fixture.CreateApi(tokens: new ApiFixture.FakeTokenVerifier(), configure: host =>
        {
            host.UseSetting("SupportFlow:Url", "https://supportflow.test");
            host.UseSetting("SupportFlow:Email", "inspecttrail@example.com");
            host.UseSetting("SupportFlow:Password", "password-of-supportflow");
            host.ConfigureTestServices(services =>
            {
                services.AddSingleton<ILoggerProvider>(log);
                services.AddHttpClient<SupportFlowClient>().ConfigurePrimaryHttpMessageHandler(() => supportFlow);
                services.Remove(services.Single(s => s.ImplementationType == typeof(TicketWorker)));
            });
        });
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture, api);
        using var ana = await PhoneDriver.CreateAsync(fixture, api);
        var checklist = await supervisor.ChecklistAsync(published: false);
        await supervisor.SaveDraftAsync(checklist, 1, CatalogDriver.PassFail("Pin", critical: true));
        await supervisor.PublishAsync(checklist, 1);
        var document = await ana.InspectAsync(
            await supervisor.EquipmentAsync("Secret equipment", checklist), failed: true);
        document["answers"]![0]!["note"] = "Private note";
        ana.SignAs(document, "Marta Reis");
        await ana.SendAsync(document);
        await using (var scope = api.Services.CreateAsyncScope())
            await scope.ServiceProvider.GetRequiredService<TicketDesk>().WorkAsync(TestContext.Current.CancellationToken);
        document["answers"]![0]!["note"] = "Other private note";
        using var conflict = await ana.StoreAsync(document);
        Assert.Equal(HttpStatusCode.Conflict, conflict.StatusCode);

        var text = string.Join('\n', log.Lines);

        Assert.NotEmpty(text);
        foreach (var secret in new[]
                 {
                     ana.Technician.DisplayName, ana.Technician.FirebaseUid, "Marta", "rivate note",
                     "Secret equipment", "password-of-supportflow", supportFlow.Token
                 })
            Assert.DoesNotContain(secret, text, StringComparison.OrdinalIgnoreCase);
    }

    private sealed class MemoryLog : ILoggerProvider, ILogger
    {
        public ConcurrentQueue<string> Lines { get; } = [];

        public ILogger CreateLogger(string categoryName) => this;
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception,
            Func<TState, Exception?, string> formatter) => Lines.Enqueue($"{formatter(state, exception)} {exception}");

        public void Dispose()
        {
        }
    }
}
