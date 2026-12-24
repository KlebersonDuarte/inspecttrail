namespace InspectTrail.Api.Access;

/// <summary>Delivers the sign-in emulator at the address of the API, so that only one port is published.</summary>
public static class DemoSignIn
{
    /// <summary>The last one is where the Android library signs in.</summary>
    private static readonly string[] Services =
        ["identitytoolkit.googleapis.com", "securetoken.googleapis.com", "www.googleapis.com/identitytoolkit"];

    public static void AddDemoSignIn(this IServiceCollection services) => services.AddHttpForwarder();

    public static void MapDemoSignIn(this IEndpointRouteBuilder app, FirebaseSettings firebase)
    {
        if (!firebase.UsesEmulator) return;
        foreach (var service in Services)
            app.MapForwarder($"/{service}/{{**path}}", $"http://{firebase.EmulatorHost}").AllowAnonymous();
    }
}
