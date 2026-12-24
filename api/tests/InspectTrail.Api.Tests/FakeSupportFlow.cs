using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace InspectTrail.Api.Tests;

public sealed class FakeSupportFlow : HttpMessageHandler
{
    public sealed class Ticket
    {
        public required string Protocol { get; init; }
        public required string Key { get; init; }
        public required string Content { get; init; }
        public required string Title { get; init; }
        public required string Description { get; init; }
        public required int Photos { get; init; }
        public string Status { get; set; } = "Open";
    }

    public List<Ticket> Tickets { get; } = [];
    public int SignIns { get; private set; }
    public bool Down { get; set; }
    public bool WrongAddress { get; set; }
    public bool HidesOriginal { get; set; }
    public bool LoseNextAnswer { get; set; }
    public bool RefusePassword { get; set; }
    public bool RefusePhotos { get; set; }
    public bool RefuseText { get; set; }
    public string Category { get; set; } = "Equipamentos";
    public string Token { get; set; } = "token-1";

    protected override async Task<HttpResponseMessage> SendAsync(
        HttpRequestMessage request, CancellationToken cancellation)
    {
        if (Down) throw new HttpRequestException("refused");
        if (WrongAddress) return new HttpResponseMessage(HttpStatusCode.NotFound);
        var path = request.RequestUri!.AbsolutePath;
        if (path.EndsWith("/auth/login", StringComparison.Ordinal))
        {
            SignIns++;
            return RefusePassword
                ? Problem(HttpStatusCode.Unauthorized, "INVALID_CREDENTIALS")
                : Answer(HttpStatusCode.OK, new { accessToken = Token });
        }

        if (request.Headers.Authorization?.Parameter != Token) return Problem(HttpStatusCode.Unauthorized, "");
        if (path.EndsWith("/categories", StringComparison.Ordinal))
            return Answer(HttpStatusCode.OK, new[] { new { id = 7, name = Category } });
        if (request.Method == HttpMethod.Get)
            return Tickets.SingleOrDefault(t => path.EndsWith($"/{t.Protocol}", StringComparison.Ordinal)) is { } known
                ? Answer(HttpStatusCode.OK, new { protocol = known.Protocol, status = known.Status, title = known.Title })
                : Problem(HttpStatusCode.NotFound, "RESOURCE_NOT_FOUND");
        return await OpenAsync(request, cancellation);
    }

    private async Task<HttpResponseMessage> OpenAsync(HttpRequestMessage request, CancellationToken cancellation)
    {
        var fields = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var photos = new List<string>();
        if (request.Content is MultipartFormDataContent form)
            foreach (var part in form)
            {
                var name = part.Headers.ContentDisposition!.Name!.Trim('"');
                if (name == "files")
                    photos.Add(Convert.ToHexString(SHA256.HashData(await part.ReadAsByteArrayAsync(cancellation))));
                else fields[name] = await part.ReadAsStringAsync(cancellation);
            }
        else
            foreach (var field in (await request.Content!.ReadFromJsonAsync<JsonElement>(cancellation)).EnumerateObject())
                fields[field.Name] = field.Value.ToString();

        if (RefusePhotos && photos.Count > 0) return Problem(HttpStatusCode.UnprocessableEntity, "INVALID_FILE");
        if (RefuseText) return Problem(HttpStatusCode.BadRequest, "VALIDATION_ERROR");
        Assert.InRange(fields["title"].Length, 1, 150);
        Assert.InRange(fields["description"].Length, 1, 4000);
        Assert.Equal("7", fields["categoryId"]);

        var key = request.Headers.GetValues("Idempotency-Key").Single();
        var content = new StringBuilder(fields["title"]).Append(fields["description"]).AppendJoin('|', photos).ToString();
        var ticket = Tickets.SingleOrDefault(t => t.Key == key);
        if (ticket is not null && ticket.Content != content)
            return Answer(HttpStatusCode.Conflict, HidesOriginal
                ? new { code = "IDEMPOTENCY_KEY_REUSED" }
                : new { code = "IDEMPOTENCY_KEY_REUSED", protocol = ticket.Protocol });
        if (ticket is null)
            Tickets.Add(ticket = new Ticket
            {
                Protocol = $"SF-{Tickets.Count + 1:D6}",
                Key = key,
                Content = content,
                Title = fields["title"],
                Description = fields["description"],
                Photos = photos.Count
            });
        if (LoseNextAnswer)
        {
            LoseNextAnswer = false;
            throw new HttpRequestException("reset");
        }

        return Answer(HttpStatusCode.Created, new { protocol = ticket.Protocol, status = ticket.Status, title = ticket.Title });
    }

    private static HttpResponseMessage Problem(HttpStatusCode status, string code) => Answer(status, new { code });

    private static HttpResponseMessage Answer(HttpStatusCode status, object body) =>
        new(status) { Content = JsonContent.Create(body) };
}

public sealed class MovableTime : TimeProvider
{
    public TimeSpan Ahead { get; set; }

    public override DateTimeOffset GetUtcNow() => base.GetUtcNow() + Ahead;
}
