using System.Buffers.Binary;
using System.Text;

namespace InspectTrail.Api.Evidence;

public enum ImageProblem
{
    NotSupported,
    HasMetadata
}

/// <summary>Reads the structure of an image without decoding it.</summary>
public static class ImageCheck
{
    public const string Jpeg = "image/jpeg";
    public const string Png = "image/png";
    private const int MaximumSide = 4096;

    private static readonly string[] PictureChunks =
    [
        "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "gAMA", "cHRM", "sRGB", "iCCP", "cICP", "mDCV", "cLLI", "sBIT", "pHYs"
    ];

    public static ImageProblem? Find(ReadOnlySpan<byte> image, string type) => type switch
    {
        Jpeg => InJpeg(image),
        Png => InPng(image),
        _ => ImageProblem.NotSupported
    };

    private static ImageProblem? InJpeg(ReadOnlySpan<byte> image)
    {
        if (!image.StartsWith<byte>([0xFF, 0xD8])) return ImageProblem.NotSupported;
        var position = 2;
        var hasSize = false;
        while (position + 4 <= image.Length)
        {
            if (image[position] != 0xFF) return ImageProblem.NotSupported;
            var marker = image[position + 1];
            var length = BinaryPrimitives.ReadUInt16BigEndian(image[(position + 2)..]);
            var end = position + 2 + length;
            if (length < 2 || end > image.Length) return ImageProblem.NotSupported;
            switch (marker)
            {
                case 0xC0 or 0xC1 or 0xC2:
                    if (length < 7 || !IsReasonable(
                            BinaryPrimitives.ReadUInt16BigEndian(image[(position + 7)..]),
                            BinaryPrimitives.ReadUInt16BigEndian(image[(position + 5)..])))
                        return ImageProblem.NotSupported;
                    hasSize = true;
                    break;
                case 0xDA:
                    end = SkipPixels(image, end);
                    if (end + 2 == image.Length && image[end + 1] == 0xD9)
                        return hasSize ? null : ImageProblem.NotSupported;
                    break;
                case 0xE0:
                    if (!IsPlainHeader(image[(position + 4)..end])) return ImageProblem.HasMetadata;
                    break;
                case 0xDB or 0xC4 or 0xDD:
                    break;
                case 0xFE or (> 0xE0 and <= 0xEF):
                    return ImageProblem.HasMetadata;
                default:
                    return ImageProblem.NotSupported;
            }

            position = end;
        }

        return ImageProblem.NotSupported;
    }

    /// <summary>Version, density and no thumbnail.</summary>
    private static bool IsPlainHeader(ReadOnlySpan<byte> content) =>
        content.Length == 14 && content.StartsWith("JFIF\0"u8) && content[12] == 0 && content[13] == 0;

    private static int SkipPixels(ReadOnlySpan<byte> image, int position)
    {
        while (position + 1 < image.Length &&
               (image[position] != 0xFF || image[position + 1] is 0x00 or (>= 0xD0 and <= 0xD7)))
            position++;
        return position;
    }

    private static ImageProblem? InPng(ReadOnlySpan<byte> image)
    {
        if (!image.StartsWith<byte>([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return ImageProblem.NotSupported;
        var position = 8;
        var first = true;
        while (position + 12 <= image.Length)
        {
            var length = BinaryPrimitives.ReadUInt32BigEndian(image[position..]);
            if (length > image.Length - position - 12) return ImageProblem.NotSupported;
            var name = Encoding.ASCII.GetString(image.Slice(position + 4, 4));
            var data = image.Slice(position + 8, (int)length);
            if (first != (name == "IHDR")) return ImageProblem.NotSupported;
            if (first && (length != 13 || !IsReasonable(
                    BinaryPrimitives.ReadUInt32BigEndian(data), BinaryPrimitives.ReadUInt32BigEndian(data[4..]))))
                return ImageProblem.NotSupported;
            if (!PictureChunks.Contains(name)) return ImageProblem.HasMetadata;
            first = false;
            position += 12 + (int)length;
            if (name == "IEND") return position == image.Length ? null : ImageProblem.NotSupported;
        }

        return ImageProblem.NotSupported;
    }

    private static bool IsReasonable(uint width, uint height) =>
        width is > 0 and <= MaximumSide && height is > 0 and <= MaximumSide;
}
