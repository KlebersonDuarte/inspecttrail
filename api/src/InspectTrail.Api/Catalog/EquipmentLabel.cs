using System.Net;
using System.Text;
using QRCoder;

namespace InspectTrail.Api.Catalog;

public static class EquipmentLabel
{
    private const int LineLength = 26;

    public static string Draw(string code, string name, string site)
    {
        using var qr = QRCodeGenerator.GenerateQrCode(code, QRCodeGenerator.ECCLevel.Q);
        var modules = qr.ModuleMatrix;
        var squares = new StringBuilder();
        for (var y = 0; y < modules.Count; y++)
            for (var x = 0; x < modules.Count; x++)
                if (modules[y][x])
                    squares.Append($"M{x} {y}h1v1h-1z");

        var lines = Wrap(name, maximumLines: 2);
        var text = new StringBuilder();
        for (var i = 0; i < lines.Count; i++)
            text.Append($"""<text x="30" y="{85 + i * 4.6:0.0}" font-size="3.8">{Escape(lines[i])}</text>""");

        return $"""
            <svg xmlns="http://www.w3.org/2000/svg" width="60mm" height="100mm" viewBox="0 0 60 100" role="img">
            <title>{Escape($"{code} {name}")}</title>
            <path d="M8 0.4H52L59.6 9V96a3.6 3.6 0 0 1-3.6 3.6H4A3.6 3.6 0 0 1 0.4 96V9Z" fill="#ffffff" stroke="#0a2328" stroke-width="0.5"/>
            <circle cx="30" cy="8" r="3" fill="#ffffff" stroke="#0a2328" stroke-width="0.5"/>
            <g transform="translate(5 14) scale({50m / modules.Count:0.#####})"><path d="{squares}" fill="#000000"/></g>
            <g fill="#0a2328" font-family="Archivo, 'Arial Narrow', Arial, sans-serif" text-anchor="middle">
            <text x="30" y="75" font-size="9.5" font-weight="700">{Escape(code)}</text>
            <text x="30" y="80" font-size="3" >{Escape(Shorten(site, 36))}</text>
            {text}
            </g>
            </svg>
            """.ReplaceLineEndings("\n");
    }

    private static List<string> Wrap(string text, int maximumLines)
    {
        var lines = new List<string> { "" };
        foreach (var word in text.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            var line = lines[^1];
            if (line.Length == 0) lines[^1] = word;
            else if (line.Length + 1 + word.Length <= LineLength) lines[^1] = $"{line} {word}";
            else lines.Add(word);
        }

        if (lines.Count > maximumLines)
        {
            lines[maximumLines - 1] += "…";
            lines.RemoveRange(maximumLines, lines.Count - maximumLines);
        }

        return lines.ConvertAll(line => Shorten(line, LineLength));
    }

    private static string Shorten(string text, int length) =>
        text.Length <= length ? text : $"{text[..(length - 1)].TrimEnd()}…";

    private static string Escape(string text) => WebUtility.HtmlEncode(text);
}
