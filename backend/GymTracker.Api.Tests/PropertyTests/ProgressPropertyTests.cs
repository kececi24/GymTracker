using FsCheck.Xunit;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests.PropertyTests;

public sealed class ProgressPropertyTests
{
    private static readonly DateTimeOffset Epoch = new(2028, 2, 15, 0, 0, 0, TimeSpan.Zero);

    [Property(MaxTest = 150, EndSize = 32)]
    public void HomeStreakCountsDistinctTrainingDaysInEachRun(byte[] firstGaps, byte[] secondGaps, byte separation)
    {
        var first = BuildRun(DateOnly.FromDateTime(Epoch.UtcDateTime), firstGaps);
        // Within a run, gaps are 1–5 days. Between runs, leave at least five whole rest days.
        var second = BuildRun(first[^1].AddDays(6 + separation % 8), secondGaps);
        var last = second[^1];
        var best = Math.Max(first.Length, second.Length);
        var history = second.Reverse().Concat(first).Concat(second).Append(last.AddDays(7)).ToArray();

        // The extra future workout, duplicates and input order must not affect either result.
        Assert.Equal((second.Length, best), ProgressEndpoints.ComputeStreaks(history, last.AddDays(5)));
        Assert.Equal((0, best), ProgressEndpoints.ComputeStreaks(history, last.AddDays(6)));
    }

    [Property(MaxTest = 150, EndSize = 32)]
    public void StreakBadgeUsesConsecutiveLocalDatesAndEarliestQualifyingSession(bool[] trained, byte zoneIndex)
    {
        var days = trained.Take(32).ToArray();
        int[] offsetsInMinutes = [-480, -210, 0, 180, 345, 570];
        var offset = TimeSpan.FromMinutes(offsetsInMinutes[zoneIndex % offsetsInMinutes.Length]);
        var zone = TimeZoneInfo.CreateCustomTimeZone("fixture", offset, "fixture", "fixture");
        var localMidnight = new DateTimeOffset(2028, 2, 15, 0, 0, 0, offset);

        // Alternating early/late sessions make UTC dates differ from the local calendar.
        DateTimeOffset FirstOnDay(int i) =>
            localMidnight.AddDays(i).AddHours(i % 2 == 0 ? 0 : 23).AddMinutes(10).ToUniversalTime();

        var workouts = new List<WorkoutRecord>();
        for (var i = 0; i < days.Length; i++)
        {
            if (!days[i]) continue;
            workouts.Add(Workout(2 * i + 1, FirstOnDay(i), 1));
            workouts.Add(Workout(2 * i + 2, FirstOnDay(i).AddMinutes(20), 1));
        }
        workouts.Reverse();

        // Our oracle is the generated calendar, not the production date conversion/grouping.
        var longest = Enumerable.Range(0, days.Length)
            .Select(i => days.Skip(i).TakeWhile(active => active).Count())
            .DefaultIfEmpty(0).Max();
        var firstTriple = Enumerable.Range(2, Math.Max(0, days.Length - 2))
            .Where(i => days[i] && days[i - 1] && days[i - 2])
            .Select(i => (DateTimeOffset?)FirstOnDay(i))
            .FirstOrDefault();
        var badge = AchievementBadges.Evaluate(workouts, zone, localMidnight.AddDays(days.Length).ToUniversalTime())
            .Single(b => b.Id == AchievementBadges.ThreeDayStreakId);

        Assert.Equal(longest, badge.CurrentValue);
        Assert.Equal(firstTriple.HasValue, badge.Earned);
        Assert.Equal(firstTriple, badge.EarnedAtUtc);
    }

    [Property(MaxTest = 150, EndSize = 32)]
    public void SessionBadgesUseOnlyEligibleWorkoutsAndTheFirstTenSetSession(byte[] rawCounts, byte cutoff)
    {
        var counts = rawCounts.Take(32).Select(n => 1 + n % 14).ToArray();
        var eligible = cutoff % (counts.Length + 1);
        var now = Epoch.AddHours(eligible - 1);
        var workouts = counts.Select((n, i) => Workout(i + 1, Epoch.AddHours(i), n))
            .Append(Workout(counts.Length + 1, Epoch.AddHours(counts.Length), 20))
            .Reverse();
        var badges = AchievementBadges.Evaluate(workouts, TimeZoneInfo.Utc, now);

        var first = badges.Single(b => b.Id == AchievementBadges.FirstWorkoutId);
        Assert.Equal(eligible, first.CurrentValue);
        Assert.Equal(eligible != 0, first.Earned);
        Assert.Equal(eligible == 0 ? (DateTimeOffset?)null : Epoch, first.EarnedAtUtc);

        // The session exactly at 'now' counts; the future 20-set session never counts.
        var tenSets = badges.Single(b => b.Id == AchievementBadges.TenSetSessionId);
        var firstQualifying = Array.FindIndex(counts, 0, eligible, n => n >= 10);
        Assert.Equal(counts.Take(eligible).DefaultIfEmpty(0).Max(), tenSets.CurrentValue);
        Assert.Equal(firstQualifying >= 0, tenSets.Earned);
        Assert.Equal(firstQualifying < 0 ? (DateTimeOffset?)null : Epoch.AddHours(firstQualifying), tenSets.EarnedAtUtc);
    }

    private static DateOnly[] BuildRun(DateOnly start, IEnumerable<byte> gaps)
    {
        var run = new List<DateOnly> { start };
        foreach (var gap in gaps.Take(32))
            run.Add(run[^1].AddDays(1 + gap % 5));
        return run.ToArray();
    }

    private static WorkoutRecord Workout(int number, DateTimeOffset instant, int setCount)
    {
        var id = new Guid(number, 0, 0, new byte[8]);
        return new WorkoutRecord
        {
            Id = id,
            OwnerUid = "property-fixture",
            PerformedAtUtc = instant,
            CreatedAtUtc = instant,
            UpdatedAtUtc = instant,
            Sets = Enumerable.Range(1, setCount).Select(i => new WorkoutSet
            {
                Id = new Guid(number, (short)i, 0, new byte[8]),
                WorkoutId = id,
                DisplayOrder = i,
                ExerciseId = "push-up",
                Repetitions = 1
            }).ToList()
        };
    }
}
