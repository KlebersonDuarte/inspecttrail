using System.Text.Json;
using System.Text.Json.Serialization;
using InspectTrail.Api;
using InspectTrail.Api.Access;
using InspectTrail.Api.Data;

var builder = WebApplication.CreateBuilder(args);

if (args is ["migrate"])
{
    await DatabaseSetup.MigrateAsync(builder.Configuration.RequireConnection());
    return;
}

var firebase = FirebaseSettings.Create(
    builder.Configuration["Firebase:ProjectId"],
    Environment.GetEnvironmentVariable(FirebaseSettings.EmulatorVariable),
    builder.Environment.IsDevelopment());

builder.WebHost.ConfigureKestrel(server => server.AddServerHeader = false);
builder.Services.AddDbContext<InspectTrailDb>((services, options) =>
    options.UseInspectTrail(services.GetRequiredService<IConfiguration>().RequireConnection()));
builder.Services.AddAccess(firebase);
builder.Services.AddProblemDetails();
builder.Services.AddExceptionHandler<UnavailableServiceHandler>();
builder.Services.ConfigureHttpJsonOptions(json =>
    json.SerializerOptions.Converters.Add(new JsonStringEnumConverter(JsonNamingPolicy.CamelCase, false)));
builder.Services.AddHealthChecks().AddDbContextCheck<InspectTrailDb>(tags: ["ready"]);

var app = builder.Build();

app.UseExceptionHandler();
app.UseStatusCodePages();
app.UsePanel(firebase);
app.UseAuthentication();
app.UseAuthorization();

app.MapHealthChecks("/health/live", new() { Predicate = _ => false }).AllowAnonymous();
app.MapHealthChecks("/health/ready", new() { Predicate = check => check.Tags.Contains("ready") }).AllowAnonymous();
app.MapGroup("/api/v1").MapUsers();
app.MapPanel();

if (firebase.UsesEmulator && app.Configuration["Demo:Password"] is { Length: > 0 } demoPassword)
    await DemoUsers.CreateAsync(app.Services, demoPassword);

app.Run();

public partial class Program;
