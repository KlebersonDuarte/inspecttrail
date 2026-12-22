using System.Net.Http.Headers;
using DotNet.Testcontainers.Builders;
using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Testcontainers.PostgreSql;

[assembly: AssemblyFixture(typeof(InspectTrail.Api.Tests.ApiFixture))]

namespace InspectTrail.Api.Tests;

public sealed class ApiFixture : IAsyncLifetime
{
    private readonly PostgreSqlContainer postgres = new PostgreSqlBuilder("postgres:18.7-alpine")
        .WithEnvironment("OWNER_PASSWORD", "owner-test")
        .WithEnvironment("APP_PASSWORD", "app-test")
        .WithResourceMapping(FilePath.Of("create-users.sh"), DirectoryPath.Of("/docker-entrypoint-initdb.d/"))
        .Build();

    public string AppConnection => Connection("inspecttrail_app", "app-test");

    public WebApplicationFactory<Program> Api { get; private set; } = null!;

    public async ValueTask InitializeAsync()
    {
        await postgres.StartAsync();
        await DatabaseSetup.MigrateAsync(Connection("inspecttrail_owner", "owner-test"));
        Api = CreateApi(AppConnection, services => services.AddSingleton<ITokenVerifier, FakeTokenVerifier>());
    }

    public static WebApplicationFactory<Program> CreateApi(
        string connection, Action<IServiceCollection>? replaceServices = null) =>
        new WebApplicationFactory<Program>().WithWebHostBuilder(host =>
        {
            host.UseEnvironment("Production");
            host.UseSetting("ConnectionStrings:InspectTrail", connection);
            host.UseSetting("Firebase:ProjectId", "inspecttrail-test");
            host.ConfigureTestServices(services => replaceServices?.Invoke(services));
        });

    public HttpClient ClientFor(string firebaseUid)
    {
        var client = Api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firebaseUid);
        return client;
    }

    public async Task<User> RegisterAsync(UserRole role, bool active = true)
    {
        var id = Guid.CreateVersion7();
        var user = new User
        {
            Id = id,
            FirebaseUid = $"uid-{id}",
            DisplayName = $"{role} {id}",
            Role = role,
            Active = active
        };
        await InDatabaseAsync(async db =>
        {
            db.Users.Add(user);
            await db.SaveChangesAsync();
        });
        return user;
    }

    public async Task InDatabaseAsync(Func<InspectTrailDb, Task> work)
    {
        await using var scope = Api.Services.CreateAsyncScope();
        await work(scope.ServiceProvider.GetRequiredService<InspectTrailDb>());
    }

    public async ValueTask DisposeAsync()
    {
        await Api.DisposeAsync();
        await postgres.DisposeAsync();
    }

    private string Connection(string user, string password) =>
        new NpgsqlConnectionStringBuilder(postgres.GetConnectionString())
        {
            Database = "inspecttrail",
            Username = user,
            Password = password
        }.ConnectionString;

    private sealed class FakeTokenVerifier : ITokenVerifier
    {
        public Task<string?> FindFirebaseUidAsync(string token, CancellationToken cancellation) => token switch
        {
            "sign-in-outage" => throw new SignInUnavailableException(new HttpRequestException()),
            _ => Task.FromResult(token.StartsWith("uid-", StringComparison.Ordinal) ? token : null)
        };
    }
}
