using Azure;
using Azure.Storage.Blobs;
using Azure.Storage.Blobs.Models;
using InspectTrail.Api.Inspections;

namespace InspectTrail.Api.Evidence;

public sealed class StorageUnavailableException(Exception cause) : Exception("The file storage is unavailable.", cause);

public sealed class EvidenceStorage(BlobContainerClient container)
{
    /// <summary>Shorter than the 15 seconds that the phone waits, so it learns what failed.</summary>
    private static readonly TimeSpan QuickAnswer = TimeSpan.FromSeconds(5);

    public static EvidenceStorage Connect(string? connection)
    {
        if (string.IsNullOrEmpty(connection))
            throw new InvalidOperationException("Set ConnectionStrings__Storage.");
        var options = new BlobClientOptions
        {
            Retry = { MaxRetries = 1, Delay = TimeSpan.FromMilliseconds(200), NetworkTimeout = TimeSpan.FromSeconds(10) }
        };
        return new EvidenceStorage(new BlobContainerClient(connection, "evidence", options));
    }

    public Task SaveAsync(Guid inspectionId, Guid fileId, byte[] content, CancellationToken cancellation) =>
        GuardAsync(async () =>
        {
            var blob = Find(inspectionId, fileId);
            try
            {
                await blob.UploadAsync(BinaryData.FromBytes(content), overwrite: true, cancellation);
            }
            catch (RequestFailedException e) when (e.ErrorCode == BlobErrorCode.ContainerNotFound)
            {
                await container.CreateIfNotExistsAsync(cancellationToken: cancellation);
                await blob.UploadAsync(BinaryData.FromBytes(content), overwrite: true, cancellation);
            }

            return true;
        }, cancellation);

    public Task<byte[]?> ReadAsync(Guid inspectionId, Guid fileId, CancellationToken cancellation) =>
        GuardAsync(async () =>
        {
            try
            {
                var stored = await Find(inspectionId, fileId).DownloadContentAsync(cancellation);
                return stored.Value.Content.ToArray();
            }
            catch (RequestFailedException e) when (e.Status == StatusCodes.Status404NotFound)
            {
                return null;
            }
        }, cancellation);

    public Task<bool> HasAsync(EvidenceFile file, CancellationToken cancellation) =>
        GuardAsync(async () =>
        {
            using var limit = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
            limit.CancelAfter(QuickAnswer);
            try
            {
                var stored = await Find(file.InspectionId, file.Id).GetPropertiesAsync(cancellationToken: limit.Token);
                return stored.Value.ContentLength == file.Size;
            }
            catch (RequestFailedException e) when (e.Status == StatusCodes.Status404NotFound)
            {
                return false;
            }
        }, cancellation);

    /// <summary>Follows the folder and not a list, so that nothing is left behind.</summary>
    public Task DeleteAllAsync(Guid inspectionId, CancellationToken cancellation) =>
        GuardAsync(async () =>
        {
            if (!await container.ExistsAsync(cancellation)) return true;
            var options = new GetBlobsOptions { Prefix = $"{inspectionId}/" };
            await foreach (var blob in container.GetBlobsAsync(options, cancellation))
                await container.DeleteBlobIfExistsAsync(blob.Name, cancellationToken: cancellation);
            return true;
        }, cancellation);

    private BlobClient Find(Guid inspectionId, Guid fileId) => container.GetBlobClient($"{inspectionId}/{fileId}");

    private static async Task<T> GuardAsync<T>(Func<Task<T>> work, CancellationToken cancellation)
    {
        try
        {
            return await work();
        }
        catch (Exception e) when (!cancellation.IsCancellationRequested &&
                                  e is RequestFailedException or AggregateException or OperationCanceledException)
        {
            throw new StorageUnavailableException(e);
        }
    }
}
