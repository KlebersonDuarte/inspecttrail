namespace InspectTrail.Api;

public static class RequestBody
{
    /// <summary>Returns nothing when the content is larger than the limit.</summary>
    public static async Task<byte[]?> ReadLimitedAsync(
        this HttpRequest request, int maximum, CancellationToken cancellation)
    {
        if (request.ContentLength > maximum) return null;
        using var content = new MemoryStream((int)(request.ContentLength ?? 0));
        var buffer = new byte[16 * 1024];
        while (await request.Body.ReadAsync(buffer, cancellation) is > 0 and var read)
        {
            if (content.Length + read > maximum) return null;
            content.Write(buffer, 0, read);
        }

        return content.ToArray();
    }
}
