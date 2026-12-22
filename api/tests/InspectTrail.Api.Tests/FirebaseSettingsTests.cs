using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class FirebaseSettingsTests
{
    [Fact]
    public void Emulator_is_accepted_in_development_with_a_demo_project() =>
        Assert.True(FirebaseSettings.Create("demo-inspecttrail", "sign-in:9099", development: true).UsesEmulator);

    [Theory]
    [InlineData("demo-inspecttrail", false)]
    [InlineData("inspecttrail", true)]
    [InlineData("inspecttrail", false)]
    public void Emulator_is_refused_in_any_other_case(string projectId, bool development) =>
        Assert.Throws<InvalidOperationException>(
            () => FirebaseSettings.Create(projectId, "sign-in:9099", development));

    [Theory]
    [InlineData(null)]
    [InlineData(" ")]
    public void Project_is_required(string? projectId) =>
        Assert.Throws<InvalidOperationException>(() => FirebaseSettings.Create(projectId, null, development: true));

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    public void Without_an_emulator_the_real_service_is_used(string? emulatorHost) =>
        Assert.False(FirebaseSettings.Create("inspecttrail", emulatorHost, development: false).UsesEmulator);
}
