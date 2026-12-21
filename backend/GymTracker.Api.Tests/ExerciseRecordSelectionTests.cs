using GymTracker.Api.Goals;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class ExerciseRecordSelectionTests
{
    [Fact]
    public void NullIdsReturnsNullNormalizedWithoutError()
    {
        var (error, normalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(null, "Progress exercise records");

        Assert.Null(error);
        Assert.Null(normalized);
    }

    [Fact]
    public void EmptyArrayClearsSelectionWithoutError()
    {
        var (error, normalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds([], "Progress exercise records");

        Assert.Null(error);
        Assert.NotNull(normalized);
        Assert.Empty(normalized);
    }

    [Fact]
    public void PreservesOrderTrimsAndDeduplicatesUpToFiveExercises()
    {
        var (error, normalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            ["  barbell-bench-press ", "pull-up", "barbell-bench-press", "deadlift", "squat", "plank"],
            "Progress exercise records");

        Assert.Null(error);
        Assert.NotNull(normalized);
        Assert.Equal(["barbell-bench-press", "pull-up", "deadlift", "squat", "plank"], normalized);
    }

    [Fact]
    public void RejectsMoreThanFiveDistinctExercises()
    {
        var (error, normalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            ["ex-1", "ex-2", "ex-3", "ex-4", "ex-5", "ex-6"],
            "Profile personal records");

        Assert.Equal("You can select at most 5 exercises.", error);
        Assert.Null(normalized);
    }

    [Fact]
    public void RejectsBlankAndOverlongExerciseIds()
    {
        var (blankError, blankNormalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            ["barbell-bench-press", "   "],
            "Progress exercise records");
        Assert.NotNull(blankError);
        Assert.Null(blankNormalized);

        var (longError, longNormalized) = GoalsAndPreferencesValidator.ValidateExerciseRecordIds(
            [new string('a', GoalsAndPreferencesValidator.MaxExerciseIdLength + 1)],
            "Profile personal records");
        Assert.NotNull(longError);
        Assert.Null(longNormalized);
    }
}
