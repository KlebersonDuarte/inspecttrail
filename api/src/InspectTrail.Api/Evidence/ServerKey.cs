using System.Security.Cryptography;

namespace InspectTrail.Api.Evidence;

/// <summary>The key that signs receipts. Whoever has this file can forge them.</summary>
public sealed class ServerKey
{
    private readonly string pem;

    private ServerKey(string pem)
    {
        this.pem = pem;
        using var key = Open();
        PublicKey = key.ExportSubjectPublicKeyInfo();
        if (!P256.IsPublicKey(PublicKey)) throw new InvalidOperationException("The server key must be a P-256 key.");
        PublicPem = key.ExportSubjectPublicKeyInfoPem() + "\n";
        Id = P256.Fingerprint(PublicKey);
    }

    public string Id { get; }
    public byte[] PublicKey { get; }
    public string PublicPem { get; }

    public static ServerKey Load(string? path) =>
        File.Exists(path)
            ? new ServerKey(File.ReadAllText(path))
            : throw new InvalidOperationException("Set Evidence__KeyFile and create the file with the command create-key.");

    /// <summary>Never replaces a key, because the receipts it signed would lose their proof.</summary>
    public static bool Create(string path)
    {
        if (File.Exists(path)) return false;
        using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        var options = new FileStreamOptions { Mode = FileMode.CreateNew, Access = FileAccess.Write };
        if (!OperatingSystem.IsWindows()) options.UnixCreateMode = UnixFileMode.UserRead | UnixFileMode.UserWrite;
        var unfinished = path + ".new";
        File.Delete(unfinished);
        using (var writer = new StreamWriter(unfinished, options)) writer.Write(key.ExportPkcs8PrivateKeyPem());
        File.Move(unfinished, path);
        return true;
    }

    public byte[] Sign(byte[] content)
    {
        using var key = Open();
        return key.SignData(content, HashAlgorithmName.SHA256, DSASignatureFormat.Rfc3279DerSequence);
    }

    private ECDsa Open()
    {
        var key = ECDsa.Create();
        key.ImportFromPem(pem);
        return key;
    }
}
