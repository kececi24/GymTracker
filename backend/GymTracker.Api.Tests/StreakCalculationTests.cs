using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class StreakCalculationTests
{
    [Fact]
    public void EmptyHistoryReturnsZeroCurrentAndBestStreak()
    {
        var (current, best) = ProgressEndpoints.ComputeStreaks([], new DateOnly(2026, 12, 21));

        Assert.Equal(0, current);
        Assert.Equal(0, best);
    }

    [Fact]
    public void CountsOnlyIndividualWorkoutDaysAcrossRestGapsUpToFourDays()
    {
        // 100 workouts spaced with alternating 1 and 2 rest days (gaps of 2 and 3 calendar days).
        var start = new DateOnly(2026, 1, 1);
        var days = new List<DateOnly>(100);
        var cursor = start;
        for (var i = 0; i < 100; i++)
        {
            days.Add(cursor);
            cursor = cursor.AddDays(i % 2 == 0 ? 2 : 3);
        }

        var today = days[^1].AddDays(2); // 1 full rest day since last workout (still active)
        var (current, best) = ProgressEndpoints.ComputeStreaks(days, today);

        Assert.Equal(100, current);
        Assert.Equal(100, best);
    }

    [Fact]
    public void FourConsecutiveRestDaysBetweenWorkoutsKeepsStreakAlive()
    {
        // Mon Dec 1 -> Sat Dec 6 has 4 rest days (Tue 2, Wed 3, Thu 4, Fri 5).
        var days = new[]
        {
            new DateOnly(2026, 12, 1),
            new DateOnly(2026, 12, 6),
        };

        var (current, best) = ProgressEndpoints.ComputeStreaks(days, new DateOnly(2026, 12, 6));

        Assert.Equal(2, current);
        Assert.Equal(2, best);
    }

    [Fact]
    public void FiveConsecutiveRestDaysBetweenWorkoutsResetsStreak()
    {
        // 4 workouts (Dec 1, 3, 5, 8), then 5 consecutive rest days (Dec 9-13),
        // then 2 workouts (Dec 14, 16).
        var days = new[]
        {
            new DateOnly(2026, 12, 1),
            new DateOnly(2026, 12, 3),
            new DateOnly(2026, 12, 5),
            new DateOnly(2026, 12, 8),
            new DateOnly(2026, 12, 14),
            new DateOnly(2026, 12, 16),
        };

        var (current, best) = ProgressEndpoints.ComputeStreaks(days, new DateOnly(2026, 12, 18));

        Assert.Equal(2, current);
        Assert.Equal(4, best);
    }

    [Fact]
    public void CurrentStreakStaysActiveThroughFourthRestDayAndResetsOnFifthRestDay()
    {
        var days = new[]
        {
            new DateOnly(2026, 12, 1),
            new DateOnly(2026, 12, 3),
            new DateOnly(2026, 12, 6),
        };

        // Dec 11 = 5 days after Dec 6 (4 full rest days Dec 7-10 elapsed; working out today still continues).
        var (stillActive, bestActive) = ProgressEndpoints.ComputeStreaks(days, new DateOnly(2026, 12, 11));
        Assert.Equal(3, stillActive);
        Assert.Equal(3, bestActive);

        // Dec 12 = 6 days after Dec 6 (5 full rest days Dec 7-11 elapsed -> streak reset).
        var (expired, bestExpired) = ProgressEndpoints.ComputeStreaks(days, new DateOnly(2026, 12, 12));
        Assert.Equal(0, expired);
        Assert.Equal(3, bestExpired);
    }

    [Fact]
    public void DeduplicatesMultipleWorkoutsSameDayAndIgnoresFutureDays()
    {
        var days = new[]
        {
            new DateOnly(2026, 12, 1),
            new DateOnly(2026, 12, 1),
            new DateOnly(2026, 12, 4),
            new DateOnly(2026, 12, 4),
            new DateOnly(2026, 12, 25), // Future
        };

        var (current, best) = ProgressEndpoints.ComputeStreaks(days, new DateOnly(2026, 12, 5));

        Assert.Equal(2, current);
        Assert.Equal(2, best);
    }
}
