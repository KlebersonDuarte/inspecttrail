using InspectTrail.Api.Notifications;

namespace InspectTrail.Api.Tests;

public sealed class PushSenderTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 23, 20, 30, 0, TimeSpan.FromHours(-3));

    private static PushMessage Message(string tag) =>
        new("New inspection for you", "EQ-000001, due Dec 23", tag, TimeSpan.FromDays(2), new Dictionary<string, string>());

    [Fact]
    public void Notification_shows_when_the_work_was_assigned() =>
        Assert.Equal(new DateTime(2026, 12, 23, 23, 30, 0, DateTimeKind.Utc),
            FirebasePushSender.Compose(["phone"], Message("one"), Now).Android.Notification.EventTimestamp);

    [Fact]
    public void Two_assignments_both_wait_for_a_phone_without_network() =>
        Assert.NotEqual(
            FirebasePushSender.Compose(["phone"], Message("one"), Now).Android.CollapseKey,
            FirebasePushSender.Compose(["phone"], Message("two"), Now).Android.CollapseKey);
}
