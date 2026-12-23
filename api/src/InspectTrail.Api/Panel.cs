using InspectTrail.Api.Access;

namespace InspectTrail.Api;

public static class Panel
{
    private static readonly StaticFileOptions Files = new()
    {
        ServeUnknownFileTypes = true,
        OnPrepareResponse = file => file.Context.Response.Headers.CacheControl = "no-cache"
    };

    public static void UsePanel(this WebApplication app, FirebaseSettings firebase)
    {
        var signIn = firebase.UsesEmulator
            ? "http://127.0.0.1:9099"
            : "https://identitytoolkit.googleapis.com https://securetoken.googleapis.com";
        var policy = string.Join("; ",
            "default-src 'self'",
            "script-src 'self' 'wasm-unsafe-eval'",
            "style-src 'self' 'unsafe-inline'",
            "img-src 'self' data: blob:; frame-src blob:",
            $"connect-src 'self' {signIn}",
            "worker-src 'self' blob:",
            "object-src 'none'",
            "base-uri 'self'",
            "form-action 'self'",
            "frame-ancestors 'none'");

        app.Use((context, next) =>
        {
            var headers = context.Response.Headers;
            headers.ContentSecurityPolicy = policy;
            headers.XContentTypeOptions = "nosniff";
            headers["Referrer-Policy"] = "no-referrer";
            headers["Permissions-Policy"] = "camera=(), geolocation=(), microphone=()";
            return next();
        });
        app.UseDefaultFiles();
        app.UseStaticFiles(Files);
    }

    public static void MapPanel(this WebApplication app)
    {
        app.MapFallback("/api/{**path}", () => Results.NotFound()).AllowAnonymous();
        app.MapFallbackToFile("/verify/{*path:nonfile}", "verify/index.html", Files).AllowAnonymous();
        app.MapFallbackToFile("index.html", Files).AllowAnonymous();
    }
}
