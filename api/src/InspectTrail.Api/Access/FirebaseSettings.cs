namespace InspectTrail.Api.Access;

public sealed record FirebaseSettings(string ProjectId, string? EmulatorHost)
{
    public const string EmulatorVariable = "FIREBASE_AUTH_EMULATOR_HOST";

    public bool UsesEmulator => EmulatorHost is not null;

    public static FirebaseSettings Create(string? projectId, string? emulatorHost, bool development)
    {
        if (string.IsNullOrWhiteSpace(projectId))
            throw new InvalidOperationException("Set Firebase__ProjectId.");

        if (string.IsNullOrWhiteSpace(emulatorHost))
            return new FirebaseSettings(projectId, null);

        // The emulator issues unsigned tokens, so anyone could impersonate any user.
        if (!development || !projectId.StartsWith("demo-", StringComparison.Ordinal))
            throw new InvalidOperationException(
                $"{EmulatorVariable} is allowed only in development with a demo- project.");

        return new FirebaseSettings(projectId, emulatorHost);
    }
}
