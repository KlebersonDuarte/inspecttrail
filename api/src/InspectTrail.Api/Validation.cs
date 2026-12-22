namespace InspectTrail.Api;

public sealed class Validation
{
    private readonly Dictionary<string, string[]> errors = [];

    public IResult? Problem => errors.Count == 0
        ? null
        : Results.ValidationProblem(errors,
            detail: "Correct the highlighted fields.",
            statusCode: StatusCodes.Status422UnprocessableEntity,
            extensions: new Dictionary<string, object?> { ["code"] = "validation_failed" });

    public Validation Require(bool valid, string field, string message)
    {
        if (!valid) errors.TryAdd(field, [message]);
        return this;
    }

    public Validation Text(string? value, string field, int maximum) => this
        .Require(!string.IsNullOrWhiteSpace(value), field, "Fill in this field.")
        .Require(value is null || value.Trim().Length <= maximum, field, $"Use at most {maximum} characters.")
        .Require(value is null || !value.Any(char.IsControl), field, "Remove line breaks and special characters.");

    public Validation OptionalText(string? value, string field, int maximum) =>
        value is null ? this : Text(value, field, maximum);
}
