using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace InspectTrail.Api.Tickets;

public sealed record RemoteTicket(string Protocol, string Status, string Title)
{
    /// <summary>Our own word for a ticket that SupportFlow no longer has.</summary>
    public const string Gone = "NotFound";

    public bool IsActive => Status is "Open" or "InProgress";
}

public sealed record TicketPhoto(string Name, string Type, byte[] Content);

/// <summary>Nobody knows whether the request arrived, so the same one is repeated later.</summary>
public sealed class SupportFlowUnavailableException(string reason, Exception? cause = null) : Exception(reason, cause);

public sealed class SupportFlowRefusedException(HttpStatusCode status, string code, string? protocol = null)
    : Exception($"SupportFlow refused the request: {(int)status} {code}")
{
    public HttpStatusCode Status => status;
    public string Code => code;

    /// <summary>The ticket that an earlier attempt with the same key opened.</summary>
    public string? Protocol => protocol;
}

public sealed class SupportFlowSession
{
    public string? Token { get; set; }
}

public sealed class SupportFlowClient(HttpClient http, SupportFlowSettings settings, SupportFlowSession session)
{
    public const string SignInRefused = "SIGN_IN_REFUSED";
    private const string TicketMissing = "RESOURCE_NOT_FOUND";
    private const string KeyReused = "IDEMPOTENCY_KEY_REUSED";

    public async Task<int?> FindCategoryAsync(CancellationToken cancellation)
    {
        using var categories = await SendAsync(() => new(HttpMethod.Get, "api/v1/categories"), cancellation);
        return Read(categories, root => root.EnumerateArray()
            .Where(c => string.Equals(
                c.GetProperty("name").GetString(), settings.Category, StringComparison.OrdinalIgnoreCase))
            .Select(c => (int?)c.GetProperty("id").GetInt32()).FirstOrDefault());
    }

    /// <summary>Any other 404 comes from a wrong address or from a proxy, and says nothing about the ticket.</summary>
    public async Task<RemoteTicket?> FindAsync(string protocol, CancellationToken cancellation)
    {
        try
        {
            using var ticket = await SendAsync(
                () => new(HttpMethod.Get, $"api/v1/tickets/{Uri.EscapeDataString(protocol)}"), cancellation);
            return ReadTicket(ticket);
        }
        catch (SupportFlowRefusedException e) when (e is { Status: HttpStatusCode.NotFound, Code: TicketMissing })
        {
            return null;
        }
    }

    public async Task<RemoteTicket> OpenAsync(
        Guid key, TicketContent content, IReadOnlyList<TicketPhoto> photos, CancellationToken cancellation)
    {
        try
        {
            using var ticket = await SendAsync(() =>
            {
                var request = new HttpRequestMessage(HttpMethod.Post, "api/v1/tickets")
                {
                    Content = Write(content, photos)
                };
                request.Headers.Add("Idempotency-Key", key.ToString());
                return request;
            }, cancellation);
            return ReadTicket(ticket);
        }
        catch (SupportFlowRefusedException e) when (e is { Code: KeyReused, Protocol: not null })
        {
            if (await FindAsync(e.Protocol, cancellation) is not { } original) throw;
            return original;
        }
    }

    private static HttpContent Write(TicketContent content, IReadOnlyList<TicketPhoto> photos)
    {
        if (photos.Count == 0)
            return JsonContent.Create(new { content.Title, content.Description, content.CategoryId });

        var form = new MultipartFormDataContent
        {
            { new StringContent(content.Title), "title" },
            { new StringContent(content.Description), "description" },
            { new StringContent(content.CategoryId.ToString()), "categoryId" }
        };
        foreach (var photo in photos)
        {
            var file = new ByteArrayContent(photo.Content);
            file.Headers.ContentType = new MediaTypeHeaderValue(photo.Type);
            form.Add(file, "files", photo.Name);
        }

        return form;
    }

    private async Task<JsonDocument> SendAsync(Func<HttpRequestMessage> create, CancellationToken cancellation)
    {
        var isNew = session.Token is null;
        session.Token ??= await SignInAsync(cancellation);
        try
        {
            return await AttemptAsync(create(), session.Token, cancellation);
        }
        catch (SupportFlowRefusedException e) when (e.Status == HttpStatusCode.Unauthorized)
        {
            session.Token = null;
            if (isNew) throw;
        }

        session.Token = await SignInAsync(cancellation);
        return await AttemptAsync(create(), session.Token, cancellation);
    }

    private async Task<string> SignInAsync(CancellationToken cancellation)
    {
        var request = new HttpRequestMessage(HttpMethod.Post, "api/v1/auth/login")
        {
            Content = JsonContent.Create(new { settings.Email, settings.Password })
        };
        try
        {
            using var answer = await AttemptAsync(request, null, cancellation);
            return Read(answer, root => root.GetProperty("accessToken").GetString()!);
        }
        catch (SupportFlowRefusedException e)
        {
            throw new SupportFlowRefusedException(e.Status, SignInRefused);
        }
    }

    private async Task<JsonDocument> AttemptAsync(
        HttpRequestMessage request, string? token, CancellationToken cancellation)
    {
        using var _ = request;
        if (token is not null) request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        try
        {
            using var response = await http.SendAsync(request, cancellation);
            if (response.IsSuccessStatusCode)
                return JsonDocument.Parse(await response.Content.ReadAsByteArrayAsync(cancellation));
            if ((int)response.StatusCode is >= 400 and < 500 && response.StatusCode
                    is not (HttpStatusCode.RequestTimeout or HttpStatusCode.TooManyRequests))
                throw await ReadRefusalAsync(response, cancellation);
            throw new SupportFlowUnavailableException($"SupportFlow answered {(int)response.StatusCode}.");
        }
        catch (Exception e) when (!cancellation.IsCancellationRequested &&
                                  e is HttpRequestException or IOException or OperationCanceledException or JsonException)
        {
            throw new SupportFlowUnavailableException("SupportFlow did not answer.", e);
        }
    }

    private static async Task<SupportFlowRefusedException> ReadRefusalAsync(
        HttpResponseMessage response, CancellationToken cancellation)
    {
        try
        {
            using var problem = JsonDocument.Parse(await response.Content.ReadAsByteArrayAsync(cancellation));
            var root = problem.RootElement;
            return new SupportFlowRefusedException(response.StatusCode,
                root.TryGetProperty("code", out var code) ? code.GetString() ?? "" : "",
                root.TryGetProperty("protocol", out var protocol) ? protocol.GetString() : null);
        }
        catch (Exception e) when (e is JsonException or InvalidOperationException)
        {
            return new SupportFlowRefusedException(response.StatusCode, "");
        }
    }

    private static RemoteTicket ReadTicket(JsonDocument answer) => Read(answer, root =>
        new RemoteTicket(
            root.GetProperty("protocol").GetString()!, root.GetProperty("status").GetString()!,
            root.GetProperty("title").GetString()!));

    private static T Read<T>(JsonDocument answer, Func<JsonElement, T> read)
    {
        try
        {
            return read(answer.RootElement);
        }
        catch (Exception e) when (e is KeyNotFoundException or InvalidOperationException or FormatException)
        {
            throw new SupportFlowUnavailableException("SupportFlow answered something unexpected.", e);
        }
    }
}
