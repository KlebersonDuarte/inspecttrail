using System.Net;
using InspectTrail.Api.Access;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;

namespace InspectTrail.Api.Tests;

public sealed class ServiceTests(ApiFixture fixture)
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Theory]
    [InlineData("/health/live")]
    [InlineData("/health/ready")]
    public async Task Health_is_public(string path)
    {
        using var client = fixture.Api.CreateClient();
        using var response = await client.GetAsync(path, Cancellation);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task Database_outage_keeps_the_process_alive_and_asks_to_try_again()
    {
        await using var api = fixture.CreateApi(
            "Host=127.0.0.1;Port=1;Database=none;Username=none;Password=none;Timeout=2",
            tokens: new AcceptingVerifier());
        using var client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new("Bearer", "any");

        using var live = await client.GetAsync("/health/live", Cancellation);
        using var ready = await client.GetAsync("/health/ready", Cancellation);
        using var profile = await client.GetAsync("/api/v1/me", Cancellation);

        Assert.Equal(HttpStatusCode.OK, live.StatusCode);
        Assert.Equal(HttpStatusCode.ServiceUnavailable, ready.StatusCode);
        await ProblemAssert.IsAsync(profile, HttpStatusCode.ServiceUnavailable, "database_unavailable");
    }

    [Fact]
    public async Task Unknown_api_path_is_not_answered_with_the_panel()
    {
        using var client = fixture.Api.CreateClient();
        using var response = await client.GetAsync("/api/v1/unknown", Cancellation);
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
    }

    [Fact]
    public async Task Answers_carry_the_security_headers()
    {
        using var client = fixture.Api.CreateClient();
        using var response = await client.GetAsync("/health/live", Cancellation);
        var policy = Assert.Single(response.Headers.GetValues("Content-Security-Policy"));
        Assert.Contains("frame-ancestors 'none'", policy);
        Assert.DoesNotContain("127.0.0.1", policy);
        Assert.Equal("nosniff", Assert.Single(response.Headers.GetValues("X-Content-Type-Options")));
    }

    [Fact]
    public async Task Demonstration_sign_in_does_not_exist_in_production()
    {
        using var client = fixture.Api.CreateClient();
        using var response = await client.PostAsync(
            "/identitytoolkit.googleapis.com/v1/accounts:signUp", null, Cancellation);
        Assert.False(response.IsSuccessStatusCode);
        Assert.DoesNotContain(fixture.Api.Services.GetRequiredService<EndpointDataSource>().Endpoints,
            endpoint => endpoint.DisplayName?.Contains("googleapis", StringComparison.Ordinal) == true);
    }

    [Theory]
    [InlineData("CREATE TABLE intruder (id int)")]
    [InlineData("ALTER TABLE users ADD COLUMN intruder int")]
    [InlineData("DELETE FROM users")]
    public Task Runtime_user_cannot_change_the_structure_or_delete_users(string sql) =>
        fixture.InDatabaseAsync(async db =>
        {
            var refused = await Assert.ThrowsAsync<PostgresException>(
                () => db.Database.ExecuteSqlRawAsync(sql, Cancellation));
            Assert.Equal(PostgresErrorCodes.InsufficientPrivilege, refused.SqlState);
        });

    private sealed class AcceptingVerifier : ITokenVerifier
    {
        public Task<string?> FindFirebaseUidAsync(string token, CancellationToken cancellation) =>
            Task.FromResult<string?>("uid-any");
    }
}
