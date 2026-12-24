using FsCheck.Xunit;
using GymTracker.Api.Goals;
using Xunit;

namespace GymTracker.Api.Tests.PropertyTests;

public sealed class PreferencePropertyTests
{
    [Property(MaxTest = 150, EndSize = 32)]
    public void RecordSelectionCapAppliesAfterTrimmingAndRemovingDuplicates(byte[] choices)
    {
        string[] ids = ["press", "Press", "row", "squat", "dip", "curl", "lunge", "plank"];
        var chosen = choices.Take(32).Select(n => ids[n % ids.Length]).ToArray();
        var expected = chosen.Distinct(StringComparer.Ordinal).ToArray();
        var padded = chosen.SelectMany(id => new[] { $"\t{id} ", id }).ToArray();

        var (error, normalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(padded, "Records");
        if (expected.Length > 5)
        {
            Assert.NotNull(error);
            Assert.Null(normalized);
            return;
        }

        Assert.Null(error);
        Assert.Equal(expected, normalized);
        var again = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(normalized, "Records");
        Assert.Null(again.Error);
        Assert.Equal(expected, again.Normalized);
    }
}
