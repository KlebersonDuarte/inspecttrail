using System.Net;
using System.Text;
using InspectTrail.Api.Access;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace InspectTrail.Api.Tests;

/// <summary>Finds the endpoints by itself, so that a new one is also tried.</summary>
public sealed class BadInputTests(ApiFixture fixture)
{
    private static readonly string[] Fields =
    [
        "name", "address", "reason", "model", "installationId", "revision", "publicKey", "technicianId", "equipmentId",
        "siteId", "checklistId", "dueOn", "items", "version", "active"
    ];

    private static readonly string[] Bodies =
    [
        "", "{", "null", "[]", "7", "\"text\"", "{}", "\0", "{\"items\":[null]}",
        All("null"), All("\"\""), All("\"a\\u0000b\""), All("\"\\ud800\""), All("-1"), All("99999999999999999999"),
        All("[]"), All("{}"), All($"\"{new string('x', 20_000)}\"")
    ];

    [Theory]
    [InlineData("Production")]
    [InlineData("Development")]
    public async Task Nothing_that_is_sent_breaks_the_server(string environment)
    {
        await using var api = fixture.CreateApi(
            tokens: new ApiFixture.FakeTokenVerifier(), configure: host => host.UseEnvironment(environment));
        using var supervisor = fixture.ClientFor((await fixture.RegisterAsync(UserRole.Supervisor)).FirebaseUid, api);
        using var technician = fixture.ClientFor((await fixture.RegisterAsync(UserRole.Technician)).FirebaseUid, api);
        var broken = new List<string>();
        var tried = 0;

        foreach (var (method, path) in Endpoints(api))
            foreach (var client in new[] { supervisor, technician })
                foreach (var body in method == "GET" ? [""] : Bodies)
                {
                    using var request = new HttpRequestMessage(new HttpMethod(method), path);
                    if (method != "GET") request.Content = new StringContent(body, Encoding.UTF8, "application/json");
                    using var answer = await client.SendAsync(request, TestContext.Current.CancellationToken);
                    tried++;
                    if (answer.StatusCode >= HttpStatusCode.InternalServerError)
                        broken.Add($"{(int)answer.StatusCode} {method} {path} {body[..Math.Min(body.Length, 60)]}");
                }

        Assert.Empty(broken);
        Assert.InRange(tried, 700, int.MaxValue);
    }

    private static string All(string value) => $"{{{string.Join(',', Fields.Select(f => $"\"{f}\":{value}"))}}}";

    private static IEnumerable<(string Method, string Path)> Endpoints(WebApplicationFactory<Program> api) =>
        from endpoint in api.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
        where endpoint.RoutePattern.RawText!.TrimStart('/').StartsWith("api/v1", StringComparison.Ordinal)
        from method in endpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? []
        select (method, string.Join('/', endpoint.RoutePattern.PathSegments.Select(segment =>
            segment.Parts[0] is Microsoft.AspNetCore.Routing.Patterns.RoutePatternLiteralPart literal
                ? literal.Content
                : Guid.NewGuid().ToString())));
}
