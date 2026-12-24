using System.Text.Json;
using System.Text.Json.Serialization;
using InspectTrail.Api;
using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Inspections;
using InspectTrail.Api.Notifications;
using InspectTrail.Api.Reports;
using InspectTrail.Api.Retention;
using InspectTrail.Api.Synchronization;
using InspectTrail.Api.Tickets;

var builder = WebApplication.CreateBuilder(args);

if (args is ["migrate"])
{
    await DatabaseSetup.MigrateAsync(builder.Configuration.RequireConnection());
    return 0;
}

if (args is ["create-key", var keyFile])
{
    Console.WriteLine(ServerKey.Create(keyFile) ? "Server key created." : "The server key already exists.");
    return 0;
}

if (AccountCommand.Matches(args))
    return await AccountCommand.RunAsync(builder.Configuration.RequireConnection(), args, Console.Out);

if (args is [RetentionCommand.Name] or [RetentionCommand.Name, "--confirm"])
    return await RetentionCommand.RunAsync(
        builder.Configuration, args.Length == 2, Console.Out, TimeProvider.System);

var firebase = FirebaseSettings.Create(
    builder.Configuration["Firebase:ProjectId"],
    Environment.GetEnvironmentVariable(FirebaseSettings.EmulatorVariable),
    builder.Environment.IsDevelopment());

builder.WebHost.ConfigureKestrel(server => server.AddServerHeader = false);
builder.Services.AddDbContext<InspectTrailDb>((services, options) =>
    options.UseInspectTrail(services.GetRequiredService<IConfiguration>().RequireConnection()));
builder.Services.AddAccess(firebase);
builder.Services.AddDemoSignIn();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddEvidence();
builder.Services.AddReports();
builder.Services.AddTickets(SupportFlowSettings.Read(builder.Configuration, builder.Environment.IsDevelopment()));
builder.Services.AddNotifications(builder.Configuration["Notifications:CredentialFile"]);
builder.Services.AddProblemDetails();
builder.Services.Configure<RouteHandlerOptions>(options => options.ThrowOnBadRequest = false);
builder.Services.AddExceptionHandler<UnavailableServiceHandler>();
builder.Services.ConfigureHttpJsonOptions(json =>
    json.SerializerOptions.Converters.Add(new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower, false)));
builder.Services.AddHealthChecks().AddDbContextCheck<InspectTrailDb>(tags: ["ready"]);

var app = builder.Build();

if (args is ["verify-store"]) return await StoreCheck.RunAsync(app.Services, Console.Out);
app.Services.GetRequiredService<ServerKey>();

app.UseExceptionHandler();
app.UseStatusCodePages();
app.UsePanel(firebase);
app.UseAuthentication();
app.UseAuthorization();

app.MapHealthChecks("/health/live", new() { Predicate = _ => false }).AllowAnonymous();
app.MapHealthChecks("/health/ready", new() { Predicate = check => check.Tags.Contains("ready") }).AllowAnonymous();
var api = app.MapGroup("/api/v1");
api.MapUsers();
api.MapSites();
api.MapEquipment();
api.MapChecklists();
api.MapAssignments();
api.MapSync();
api.MapInspections();
api.MapReviews();
api.MapReports();
api.MapDevices();
api.MapEvidence();
api.MapTickets();
api.MapNotifications();
app.MapServerKey();
app.MapDemoSignIn(firebase);
app.MapPanel();

if (firebase.UsesEmulator && app.Configuration["Demo:Password"] is { Length: > 0 } demoPassword)
{
    await DemoUsers.CreateAsync(app.Services, demoPassword);
    await DemoCatalog.CreateAsync(app.Services);
}

app.Run();
return 0;

public partial class Program;
