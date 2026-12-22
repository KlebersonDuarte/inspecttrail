using FirebaseAdmin;
using FirebaseAdmin.Auth;
using Google.Apis.Auth.OAuth2;

namespace InspectTrail.Api.Access;

public interface ITokenVerifier
{
    Task<string?> FindFirebaseUidAsync(string token, CancellationToken cancellation);
}

public sealed class SignInUnavailableException(Exception cause)
    : Exception("The sign-in service did not answer.", cause);

public sealed class FirebaseTokenVerifier(FirebaseAuth firebase) : ITokenVerifier
{
    public async Task<string?> FindFirebaseUidAsync(string token, CancellationToken cancellation)
    {
        try
        {
            return (await firebase.VerifyIdTokenAsync(token, cancellation)).Uid;
        }
        catch (FirebaseAuthException e) when (e.AuthErrorCode == AuthErrorCode.CertificateFetchFailed)
        {
            throw new SignInUnavailableException(e);
        }
        catch (FirebaseAuthException)
        {
            return null;
        }
    }

    public static FirebaseAuth Connect(FirebaseSettings settings)
    {
        // Checking tokens needs only the project name. The emulator expects the fixed token "owner".
        var app = FirebaseApp.Create(new AppOptions
        {
            ProjectId = settings.ProjectId,
            Credential = GoogleCredential.FromAccessToken("owner")
        }, $"inspecttrail-{Guid.NewGuid():N}");
        return FirebaseAuth.GetAuth(app);
    }
}
