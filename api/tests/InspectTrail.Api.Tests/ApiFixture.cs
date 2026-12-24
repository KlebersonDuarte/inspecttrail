using System.Net.Http.Headers;
using Azure.Storage.Blobs;
using DotNet.Testcontainers.Builders;
using InspectTrail.Api.Access;
using InspectTrail.Api.Data;
using InspectTrail.Api.Evidence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Testcontainers.Azurite;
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

    private readonly AzuriteContainer storage = new AzuriteBuilder("mcr.microsoft.com/azure-storage/azurite:3.38.0")
        .WithCommand("--skipApiVersionCheck")
        .Build();

    private readonly string keyFile = Path.Combine(Path.GetTempPath(), $"inspecttrail-{Guid.NewGuid()}.pem");

    public string AppConnection => Connection("inspecttrail_app", "app-test");

    public string StorageConnection => storage.GetConnectionString();

    public WebApplicationFactory<Program> Api { get; private set; } = null!;

    public async ValueTask InitializeAsync()
    {
        await Task.WhenAll(postgres.StartAsync(), storage.StartAsync());
        ServerKey.Create(keyFile);
        await DatabaseSetup.MigrateAsync(Connection("inspecttrail_owner", "owner-test"));
        Api = CreateApi(tokens: new FakeTokenVerifier());
    }

    public WebApplicationFactory<Program> CreateApi(
        string? connection = null, string? storageConnection = null, string? serverKeyFile = null,
        ITokenVerifier? tokens = null, Action<IWebHostBuilder>? configure = null) =>
        new WebApplicationFactory<Program>().WithWebHostBuilder(host =>
        {
            host.UseEnvironment("Production");
            host.UseSetting("ConnectionStrings:InspectTrail", connection ?? AppConnection);
            host.UseSetting("ConnectionStrings:Storage", storageConnection ?? storage.GetConnectionString());
            host.UseSetting("Evidence:KeyFile", serverKeyFile ?? keyFile);
            host.UseSetting("Firebase:ProjectId", "inspecttrail-test");
            host.ConfigureTestServices(services =>
            {
                if (tokens is not null) services.AddSingleton(tokens);
            });
            configure?.Invoke(host);
        });

    public HttpClient ClientFor(string firebaseUid, WebApplicationFactory<Program>? api = null)
    {
        var client = (api ?? Api).CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firebaseUid);
        return client;
    }

    public async Task<User> RegisterAsync(
        UserRole role, bool active = true, WebApplicationFactory<Program>? api = null)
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
        }, api);
        return user;
    }

    public async Task InDatabaseAsync(Func<InspectTrailDb, Task> work, WebApplicationFactory<Program>? api = null)
    {
        await using var scope = (api ?? Api).Services.CreateAsyncScope();
        await work(scope.ServiceProvider.GetRequiredService<InspectTrailDb>());
    }

    public async Task DeleteStoredFileAsync(Guid inspectionId, Guid fileId) =>
        await new BlobContainerClient(storage.GetConnectionString(), "evidence")
            .DeleteBlobAsync($"{inspectionId}/{fileId}");

    /// <summary>A database of its own, still without any table.</summary>
    public async Task<string> CreateDatabaseAsync()
    {
        var name = $"other_{Guid.NewGuid():N}";
        await using var server = new NpgsqlConnection(Connection("postgres", PostgreSqlBuilder.DefaultPassword));
        await server.OpenAsync();
        await using var command = new NpgsqlCommand($"CREATE DATABASE {name} OWNER inspecttrail_owner", server);
        await command.ExecuteNonQueryAsync();
        return new NpgsqlConnectionStringBuilder(Connection("inspecttrail_owner", "owner-test")) { Database = name }
            .ConnectionString;
    }

    /// <summary>What an administrator of the database server can do, without any trigger in the way.</summary>
    public async Task TamperAsync(string sql, params object[] values)
    {
        await using var connection = new NpgsqlConnection(Connection("postgres", PostgreSqlBuilder.DefaultPassword));
        await connection.OpenAsync();
        await using var command = new NpgsqlCommand($"SET session_replication_role = replica; {sql}", connection);
        foreach (var (index, value) in values.Index()) command.Parameters.AddWithValue($"p{index}", value);
        await command.ExecuteNonQueryAsync();
    }

    public async ValueTask DisposeAsync()
    {
        await Api.DisposeAsync();
        await postgres.DisposeAsync();
        await storage.DisposeAsync();
        File.Delete(keyFile);
    }

    private string Connection(string user, string password) =>
        new NpgsqlConnectionStringBuilder(postgres.GetConnectionString())
        {
            Database = "inspecttrail",
            Username = user,
            Password = password
        }.ConnectionString;

    public sealed class FakeTokenVerifier : ITokenVerifier
    {
        public Task<string?> FindFirebaseUidAsync(string token, CancellationToken cancellation) => token switch
        {
            "sign-in-outage" => throw new SignInUnavailableException(new HttpRequestException()),
            _ => Task.FromResult(token.StartsWith("uid-", StringComparison.Ordinal) ? token : null)
        };
    }
}
