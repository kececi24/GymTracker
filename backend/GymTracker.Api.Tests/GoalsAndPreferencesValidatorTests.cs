using GymTracker.Api.Goals;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class GoalsAndPreferencesValidatorTests
{
    [Theory]
    [InlineData("Strength", "Strength")]
    [InlineData("strength", "Strength")]
    [InlineData(" HYPERTROPHY ", "Hypertrophy")]
    [InlineData("endurance", "Endurance")]
    [InlineData("fatloss", "FatLoss")]
    [InlineData(" OVERALLFITNESS ", "OverallFitness")]
    public void ValidateGoal_NormalizesCanonicalGoalTypes(string inputType, string expectedType)
    {
        var (error, goalType, title, metric) = GoalsAndPreferencesValidator.ValidateGoal(
            inputType,
            "  Bench 100 kg  ",
            "  3x5 @ 100 kg  ");

        Assert.Null(error);
        Assert.Equal(expectedType, goalType);
        Assert.Equal("Bench 100 kg", title);
        Assert.Equal("3x5 @ 100 kg", metric);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    [InlineData("Bodybuilding")]
    [InlineData("Powerlifting")]
    public void ValidateGoal_RejectsUnsupportedGoalTypes(string? invalidType)
    {
        var (error, _, _, _) = GoalsAndPreferencesValidator.ValidateGoal(invalidType, "Get stronger", null);
        Assert.NotNull(error);
    }

    [Fact]
    public void ValidateGoal_EnforcesTitleAndMetricLengthBounds()
    {
        var ok64 = new string('a', 64);
        var tooLong65 = new string('a', 65);
        var okMetric120 = new string('b', 120);
        var tooLongMetric121 = new string('b', 121);

        Assert.Null(GoalsAndPreferencesValidator.ValidateGoal("Strength", ok64, okMetric120).Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateGoal("Strength", "   ", null).Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateGoal("Strength", tooLong65, null).Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateGoal("Strength", "Valid", tooLongMetric121).Error);
    }

    [Theory]
    [InlineData(null, "UTC")]
    [InlineData("", "UTC")]
    [InlineData("  UTC  ", "UTC")]
    [InlineData("Europe/Istanbul", "Europe/Istanbul")]
    public void ValidateDisplayTimezone_AcceptsValidTimezones(string? input, string expected)
    {
        var (error, tz) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(input);
        Assert.Null(error);
        Assert.Equal(expected, tz);
    }

    [Theory]
    [InlineData("Mars/Phobos")]
    [InlineData("Not/A_Real_Zone")]
    public void ValidateDisplayTimezone_RejectsUnrecognizedTimezones(string invalidZone)
    {
        var (error, _) = GoalsAndPreferencesValidator.ValidateDisplayTimezone(invalidZone);
        Assert.NotNull(error);
    }

    [Fact]
    public void ValidatePreferences_EnforcesAllBounds()
    {
        Assert.Null(GoalsAndPreferencesValidator.ValidatePreferences(
            "intermediate",
            "Full Gym",
            "Strength training",
            "LIGHT",
            15,
            "Europe/Istanbul"));

        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences("Expert", null, null, null, null, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, new string('e', 513), null, null, null, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, null, new string('s', 257), null, null, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, null, null, "neon", null, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, null, null, null, -1, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, null, null, null, 1441, null));
        Assert.NotNull(GoalsAndPreferencesValidator.ValidatePreferences(null, null, null, null, null, "Mars/Phobos"));
    }

    [Fact]
    public void ValidateAndDecodeAvatar_AcceptsWebpPngAndJpeg_RejectsInvalidAndOversized()
    {
        var validWebp = Convert.ToBase64String(new byte[]
        {
            (byte)'R', (byte)'I', (byte)'F', (byte)'F',
            0x1A, 0x00, 0x00, 0x00,
            (byte)'W', (byte)'E', (byte)'B', (byte)'P',
            (byte)'V', (byte)'P', (byte)'8', (byte)' '
        });
        var validPng = Convert.ToBase64String(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A });
        var validJpeg = Convert.ToBase64String(new byte[] { 0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10 });
        var invalidMagic = Convert.ToBase64String("not an image"u8.ToArray());
        var oversizedBytes = new byte[GoalsAndPreferencesValidator.MaxAvatarDecodedBytes + 1];
        oversizedBytes[0] = 0x89;
        oversizedBytes[1] = 0x50;
        oversizedBytes[2] = 0x4E;
        oversizedBytes[3] = 0x47;

        Assert.Null(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(validWebp).Error);
        Assert.Null(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(validPng).Error);
        Assert.Null(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(validJpeg).Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar("").Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar("%%%not-base64%%%").Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(invalidMagic).Error);
        Assert.NotNull(GoalsAndPreferencesValidator.ValidateAndDecodeAvatar(Convert.ToBase64String(oversizedBytes)).Error);
    }

    [Theory]
    [InlineData(null, true, 15, 15)]
    [InlineData(null, true, 60, 60)]
    [InlineData(null, false, 30, 0)]
    [InlineData(45, false, 30, 45)]
    [InlineData(0, true, 30, 0)]
    public void ResolveEffectiveReminderLeadMinutes_UsesUserPreferenceUnlessExplicitlyOverridden(
        int? requested,
        bool remindersEnabled,
        int userDefaultLead,
        int expected)
    {
        var actual = GoalsAndPreferencesValidator.ResolveEffectiveReminderLeadMinutes(
            requested,
            remindersEnabled,
            userDefaultLead);

        Assert.Equal(expected, actual);
    }

    [Fact]
    public void ValidateGymStory_TrimsValidStory_AllowsBlank_AndRejectsOverLimit()
    {
        var (blankError, blankStory) = GoalsAndPreferencesValidator.ValidateGymStory("   ");
        Assert.Null(blankError);
        Assert.Null(blankStory);

        var (validError, validStory) = GoalsAndPreferencesValidator.ValidateGymStory("  Trained 3x/week for 2 years  ");
        Assert.Null(validError);
        Assert.Equal("Trained 3x/week for 2 years", validStory);

        var (tooLongError, tooLongStory) = GoalsAndPreferencesValidator.ValidateGymStory(
            new string('s', GoalsAndPreferencesValidator.MaxGymStoryLength + 1));
        Assert.NotNull(tooLongError);
        Assert.Null(tooLongStory);
    }
}
