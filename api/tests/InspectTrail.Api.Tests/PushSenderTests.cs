using InspectTrail.Api.Notifications;

namespace InspectTrail.Api.Tests;

public sealed class PushSenderTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 23, 20, 30, 0, TimeSpan.FromHours(-3));

    private static readonly PushMessage Message = new(
        "New inspection for you", "EQ-000001, due Dec 23", "assignment", TimeSpan.FromDays(2),
        new Dictionary<string, string>());

    [Fact]
    public void Notification_shows_when_the_work_was_assigned() =>
        Assert.Equal(new DateTime(2026, 12, 23, 23, 30, 0, DateTimeKind.Utc),
            FirebasePushSender.Compose(["phone"], Message, Now).Android.Notification.EventTimestamp);

    [Theory]
    [InlineData("")]
    [InlineData("{ \"type\": \"service_account\", \"private_key\": \"very-secret\" }")]
    public void Unreadable_key_stops_the_start_without_showing_it(string content)
    {
        var file = Path.GetTempFileName();
        File.WriteAllText(file, content);

        var refused = Assert.Throws<InvalidOperationException>(() => FirebasePushSender.Connect(file));

        File.Delete(file);
        Assert.Contains("Notifications__CredentialFile", refused.Message, StringComparison.Ordinal);
        Assert.DoesNotContain("very-secret", refused.ToString(), StringComparison.Ordinal);
    }
}
