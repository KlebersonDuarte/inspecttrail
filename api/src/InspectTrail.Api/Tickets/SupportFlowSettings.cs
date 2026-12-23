namespace InspectTrail.Api.Tickets;

public sealed record SupportFlowSettings(Uri Url, string Email, string Password, string Category)
{
    public static SupportFlowSettings? Read(IConfiguration configuration, bool development)
    {
        var section = configuration.GetSection("SupportFlow");
        if (string.IsNullOrWhiteSpace(section["Url"])) return null;

        if (!Uri.TryCreate(section["Url"], UriKind.Absolute, out var url)
            || url.Scheme != Uri.UriSchemeHttps && !(development && url.Scheme == Uri.UriSchemeHttp))
            throw new InvalidOperationException("SupportFlow__Url must be an https address.");
        return new SupportFlowSettings(
            url, Require(section, "Email"), Require(section, "Password"), section["Category"] ?? "Equipamentos");
    }

    private static string Require(IConfigurationSection section, string name) =>
        section[name] is { Length: > 0 } value
            ? value
            : throw new InvalidOperationException($"Set SupportFlow__{name}.");
}
