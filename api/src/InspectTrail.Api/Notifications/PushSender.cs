using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;

namespace InspectTrail.Api.Notifications;

public sealed record PushMessage(
    string Title, string Body, string Tag, TimeSpan UsefulFor, IReadOnlyDictionary<string, string> Data);

public interface IPushSender
{
    /// <summary>Returns the installations that no longer exist.</summary>
    Task<IReadOnlyList<string>> SendAsync(
        IReadOnlyList<string> installations, PushMessage message, CancellationToken cancellation);
}

public sealed class FirebasePushSender(
    FirebaseMessaging firebase, TimeProvider time, ILogger<FirebasePushSender> logger) : IPushSender
{
    public const string Channel = "assignments";

    public static FirebaseMessaging Connect(string credentialFile)
    {
        if (!File.Exists(credentialFile))
            throw new InvalidOperationException("Notifications__CredentialFile does not exist.");
        var app = FirebaseApp.Create(new AppOptions
        {
            Credential = CredentialFactory.FromFile<ServiceAccountCredential>(credentialFile).ToGoogleCredential()
        }, $"notifications-{Guid.NewGuid():N}");
        return FirebaseMessaging.GetMessaging(app);
    }

    /// <summary>Without a collapse key, only the last message waits for a phone that has no network.</summary>
    public static MulticastMessage Compose(
        IReadOnlyList<string> installations, PushMessage message, DateTimeOffset now) => new()
        {
            Fids = installations,
            Data = message.Data,
            Notification = new Notification { Title = message.Title, Body = message.Body },
            Android = new AndroidConfig
            {
                Priority = Priority.High,
                TimeToLive = message.UsefulFor,
                CollapseKey = message.Tag,
                Notification = new AndroidNotification
                {
                    ChannelId = Channel,
                    Tag = message.Tag,
                    EventTimestamp = now.UtcDateTime
                }
            }
        };

    public async Task<IReadOnlyList<string>> SendAsync(
        IReadOnlyList<string> installations, PushMessage message, CancellationToken cancellation)
    {
        var answers = await firebase.SendEachForMulticastAsync(
            Compose(installations, message, time.GetUtcNow()), cancellation);

        var gone = new List<string>();
        foreach (var (index, answer) in answers.Responses.Index())
        {
            if (answer.IsSuccess) continue;
            logger.LogWarning("Notification not sent: {Reason}, {Status}",
                answer.Exception?.MessagingErrorCode, answer.Exception?.ErrorCode);
            if (answer.Exception?.MessagingErrorCode is MessagingErrorCode.Unregistered
                or MessagingErrorCode.SenderIdMismatch)
                gone.Add(installations[index]);
        }

        return gone;
    }
}
