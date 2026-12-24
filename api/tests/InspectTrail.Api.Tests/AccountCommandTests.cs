using System.Net;
using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class AccountCommandTests(ApiFixture fixture)
{
    [Fact]
    public async Task Person_enters_leaves_and_returns()
    {
        var uid = $"uid-{Guid.NewGuid()}";
        await ExpectAsync(uid, HttpStatusCode.Forbidden, "user_not_registered");

        Assert.Equal((0, "Done."), await RunAsync("add-user", uid, "technician", "Lia Prado"));
        await ExpectAsync(uid, HttpStatusCode.OK);
        Assert.Equal(0, (await RunAsync("deactivate-user", uid)).Code);
        await ExpectAsync(uid, HttpStatusCode.Forbidden, "user_inactive");
        Assert.Equal(0, (await RunAsync("activate-user", uid)).Code);
        await ExpectAsync(uid, HttpStatusCode.OK);

        Assert.Equal((1, "This account is already registered."), await RunAsync("add-user", uid, "supervisor", "Lia"));
    }

    [Theory]
    [InlineData("add-user")]
    [InlineData("add-user", "uid-x", "technician")]
    [InlineData("add-user", "uid-x", "owner", "Lia")]
    [InlineData("add-user", "uid-x", "0", "Lia")]
    [InlineData("add-user", "uid-x", "technician", " ")]
    [InlineData("add-user", " ", "technician", "Lia")]
    [InlineData("deactivate-user", "uid-nobody")]
    [InlineData("activate-user")]
    public async Task Wrong_command_changes_nothing_and_says_why(params string[] args)
    {
        var (code, output) = await RunAsync(args);

        Assert.Equal(1, code);
        Assert.NotEmpty(output);
        Assert.DoesNotContain("Done.", output, StringComparison.Ordinal);
    }

    private async Task<(int Code, string Output)> RunAsync(params string[] args)
    {
        Assert.True(AccountCommand.Matches(args));
        await using var output = new StringWriter();
        var code = await AccountCommand.RunAsync(fixture.AppConnection, args, output);
        return (code, output.ToString().Trim());
    }

    private async Task ExpectAsync(string uid, HttpStatusCode status, string? problem = null)
    {
        using var client = fixture.ClientFor(uid);
        using var response = await client.GetAsync("/api/v1/me", TestContext.Current.CancellationToken);
        if (problem is not null) await ProblemAssert.IsAsync(response, status, problem);
        else Assert.Equal(status, response.StatusCode);
    }
}
