using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using InspectTrail.Api.Access;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api.Tests;

public sealed class AccessTests(ApiFixture fixture)
{
    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Theory]
    [InlineData(null)]
    [InlineData("Bearer")]
    [InlineData("Bearer unknown-token")]
    [InlineData("Basic dXNlcjpwYXNz")]
    public async Task Request_without_a_valid_token_is_unauthorized(string? authorization)
    {
        using var client = fixture.Api.CreateClient();
        if (authorization is not null)
            client.DefaultRequestHeaders.TryAddWithoutValidation("Authorization", authorization);

        using var response = await client.GetAsync("/api/v1/me", Cancellation);

        await ProblemAssert.IsAsync(response, HttpStatusCode.Unauthorized, "invalid_token");
        Assert.Equal("Bearer", response.Headers.WwwAuthenticate.ToString());
    }

    [Fact]
    public async Task Firebase_user_that_is_not_registered_is_refused()
    {
        using var client = fixture.ClientFor("uid-stranger");
        using var response = await client.GetAsync("/api/v1/me", Cancellation);
        await ProblemAssert.IsAsync(response, HttpStatusCode.Forbidden, "user_not_registered");
    }

    [Theory]
    [InlineData(UserRole.Technician, "technician")]
    [InlineData(UserRole.Supervisor, "supervisor")]
    public async Task Registered_user_sees_the_own_profile(UserRole role, string expectedRole)
    {
        var user = await fixture.RegisterAsync(role);
        using var client = fixture.ClientFor(user.FirebaseUid);

        var profile = await client.GetFromJsonAsync<JsonElement>("/api/v1/me", Cancellation);

        Assert.Equal(user.Id, profile.GetProperty("id").GetGuid());
        Assert.Equal(user.DisplayName, profile.GetProperty("displayName").GetString());
        Assert.Equal(expectedRole, profile.GetProperty("role").GetString());
    }

    [Fact]
    public async Task Deactivation_applies_to_a_token_already_in_use()
    {
        var user = await fixture.RegisterAsync(UserRole.Technician);
        using var client = fixture.ClientFor(user.FirebaseUid);
        using var before = await client.GetAsync("/api/v1/me", Cancellation);
        Assert.Equal(HttpStatusCode.OK, before.StatusCode);

        await fixture.InDatabaseAsync(db => db.Users.Where(u => u.Id == user.Id)
            .ExecuteUpdateAsync(set => set.SetProperty(u => u.Active, false), Cancellation));

        using var after = await client.GetAsync("/api/v1/me", Cancellation);
        await ProblemAssert.IsAsync(after, HttpStatusCode.Forbidden, "user_inactive");
    }

    [Fact]
    public async Task Only_a_supervisor_lists_users()
    {
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        var supervisor = await fixture.RegisterAsync(UserRole.Supervisor);

        using var technicianClient = fixture.ClientFor(technician.FirebaseUid);
        using var refused = await technicianClient.GetAsync("/api/v1/users", Cancellation);
        await ProblemAssert.IsAsync(refused, HttpStatusCode.Forbidden, "role_not_allowed");

        using var supervisorClient = fixture.ClientFor(supervisor.FirebaseUid);
        var users = await supervisorClient.GetFromJsonAsync<JsonElement>("/api/v1/users", Cancellation);
        Assert.Contains(users.EnumerateArray(), u => u.GetProperty("id").GetGuid() == technician.Id);
        Assert.DoesNotContain(users.EnumerateArray(), u => u.TryGetProperty("firebaseUid", out _));
    }

    [Fact]
    public async Task Sign_in_outage_is_temporary_and_not_an_invalid_token()
    {
        using var client = fixture.ClientFor("sign-in-outage");
        using var response = await client.GetAsync("/api/v1/me", Cancellation);
        await ProblemAssert.IsAsync(response, HttpStatusCode.ServiceUnavailable, "sign_in_unavailable");
    }

    [Fact]
    public async Task Unsigned_token_is_refused_by_the_real_verifier()
    {
        await using var api = ApiFixture.CreateApi(fixture.AppConnection);
        using var client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", UnsignedToken());

        using var response = await client.GetAsync("/api/v1/me", Cancellation);

        await ProblemAssert.IsAsync(response, HttpStatusCode.Unauthorized, "invalid_token");
    }

    private static string UnsignedToken()
    {
        var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        var payload = JsonSerializer.Serialize(new
        {
            iss = "https://securetoken.google.com/inspecttrail-test",
            aud = "inspecttrail-test",
            sub = "uid-forged",
            auth_time = now,
            iat = now,
            exp = now + 3600
        });
        return $"{Encode("""{"alg":"none","typ":"JWT"}""")}.{Encode(payload)}.";

        static string Encode(string text) => Convert.ToBase64String(Encoding.UTF8.GetBytes(text))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }
}
