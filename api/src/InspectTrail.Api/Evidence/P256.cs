using System.Security.Cryptography;
using System.Text.RegularExpressions;

namespace InspectTrail.Api.Evidence;

/// <summary>Signatures in the format of the Android Keystore: ECDSA with SHA-256, encoded in DER.</summary>
public static partial class P256
{
    private const int EncodedKeyLength = 91;

    private static readonly byte[] KeyPrefix =
        Convert.FromHexString("3059301306072a8648ce3d020106082a8648ce3d03010703420004");

    public static bool IsPublicKey(byte[] key)
    {
        if (key.Length != EncodedKeyLength || !key.AsSpan().StartsWith(KeyPrefix)) return false;
        try
        {
            using var imported = Import(key);
            return true;
        }
        catch (Exception e) when (IsInvalidKey(e))
        {
            return false;
        }
    }

    public static bool IsSignedBy(byte[] key, byte[] content, byte[] signature)
    {
        try
        {
            using var imported = Import(key);
            return imported.VerifyData(
                content, signature, HashAlgorithmName.SHA256, DSASignatureFormat.Rfc3279DerSequence);
        }
        catch (Exception e) when (IsInvalidKey(e))
        {
            return false;
        }
    }

    /// <summary>Windows reports a point outside the curve as an unsupported platform.</summary>
    private static bool IsInvalidKey(Exception e) => e is CryptographicException or PlatformNotSupportedException;

    public static string Fingerprint(byte[] content) => Convert.ToHexStringLower(SHA256.HashData(content));

    [GeneratedRegex(@"\A[0-9a-f]{64}\z")]
    private static partial Regex FingerprintText();

    public static bool IsFingerprint(string text) => FingerprintText().IsMatch(text);

    private static ECDsa Import(byte[] key)
    {
        var imported = ECDsa.Create();
        try
        {
            imported.ImportSubjectPublicKeyInfo(key, out _);
            return imported;
        }
        catch
        {
            imported.Dispose();
            throw;
        }
    }
}
