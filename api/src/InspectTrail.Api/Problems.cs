using InspectTrail.Api.Access;
using InspectTrail.Api.Evidence;
using Microsoft.AspNetCore.Diagnostics;
using Npgsql;

namespace InspectTrail.Api;

public static class Problems
{
    public static Task WriteAsync(HttpContext context, int status, string code, string detail) =>
        Create(status, code, detail).ExecuteAsync(context);

    public static IResult NotFound() =>
        Create(StatusCodes.Status404NotFound, "not_found", "This record does not exist.");

    public static IResult Create(int status, string code, string detail) =>
        Results.Problem(detail, statusCode: status, extensions: new Dictionary<string, object?> { ["code"] = code });
}

public sealed class UnavailableServiceHandler(ILogger<UnavailableServiceHandler> logger) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(
        HttpContext context, Exception exception, CancellationToken cancellation)
    {
        var (code, detail) = exception switch
        {
            SignInUnavailableException => ("sign_in_unavailable", "The sign-in service is unavailable. Try again."),
            StorageUnavailableException => ("storage_unavailable", "The file storage is unavailable. Try again."),
            _ when IsDatabaseOutage(exception) => ("database_unavailable", "The service is unavailable. Try again."),
            _ => (null, null)
        };
        if (code is null) return false;

        logger.LogWarning("Request refused: {Code}", code);
        await Problems.WriteAsync(context, StatusCodes.Status503ServiceUnavailable, code, detail!);
        return true;
    }

    private static bool IsDatabaseOutage(Exception? exception) => exception switch
    {
        null => false,
        NpgsqlException { IsTransient: true } => true,
        _ => IsDatabaseOutage(exception.InnerException)
    };
}
