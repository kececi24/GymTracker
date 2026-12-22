namespace GymTracker.Api.Data;

public sealed record AchievementBadge(
    string Id,
    string Title,
    string Description,
    string RuleSummary,
    bool Earned,
    int CurrentValue,
    int TargetValue,
    DateTimeOffset? EarnedAtUtc = null);

public static class AchievementBadges
{
    public const string FirstWorkoutId = "first-workout";
    public const string ThreeDayStreakId = "three-day-streak";
    public const string TenSetSessionId = "ten-set-session";

    public const int FirstWorkoutTarget = 1;
    public const int ThreeDayStreakTarget = 3;
    public const int TenSetSessionTarget = 10;

    /// <summary>
    /// Evaluates the three deterministic WBS-13.1 achievement badge rules over completed workouts
    /// performed on or before <paramref name="nowUtc"/> in the caller's profile timezone.
    /// </summary>
    public static IReadOnlyList<AchievementBadge> Evaluate(
        IEnumerable<WorkoutRecord> workouts,
        TimeZoneInfo timezone,
        DateTimeOffset nowUtc)
    {
        var eligible = workouts
            .Where(workout => workout.PerformedAtUtc <= nowUtc)
            .OrderBy(workout => workout.PerformedAtUtc)
            .ThenBy(workout => workout.Id)
            .ToList();

        return
        [
            EvaluateFirstWorkout(eligible),
            EvaluateThreeDayStreak(eligible, timezone),
            EvaluateTenSetSession(eligible)
        ];
    }

    private static AchievementBadge EvaluateFirstWorkout(IReadOnlyList<WorkoutRecord> eligible)
    {
        var totalWorkouts = eligible.Count;
        var earned = totalWorkouts >= FirstWorkoutTarget;
        return new AchievementBadge(
            Id: FirstWorkoutId,
            Title: "First Step",
            Description: "Log your first completed workout.",
            RuleSummary: "1 completed workout",
            Earned: earned,
            CurrentValue: totalWorkouts,
            TargetValue: FirstWorkoutTarget,
            EarnedAtUtc: earned ? eligible[0].PerformedAtUtc : null);
    }

    private static AchievementBadge EvaluateThreeDayStreak(
        IReadOnlyList<WorkoutRecord> eligible,
        TimeZoneInfo timezone)
    {
        var orderedDays = eligible
            .GroupBy(workout => DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(workout.PerformedAtUtc, timezone).Date))
            .OrderBy(group => group.Key)
            .Select(group => (Day: group.Key, EarliestPerformedAtUtc: group.First().PerformedAtUtc))
            .ToList();

        var bestStreak = 0;
        var runningStreak = 0;
        DateOnly? previousDay = null;
        DateTimeOffset? earnedAtUtc = null;

        foreach (var entry in orderedDays)
        {
            runningStreak = previousDay.HasValue && entry.Day == previousDay.Value.AddDays(1)
                ? runningStreak + 1
                : 1;
            if (runningStreak > bestStreak)
                bestStreak = runningStreak;
            if (earnedAtUtc is null && runningStreak >= ThreeDayStreakTarget)
                earnedAtUtc = entry.EarliestPerformedAtUtc;
            previousDay = entry.Day;
        }

        return new AchievementBadge(
            Id: ThreeDayStreakId,
            Title: "3-Day Streak",
            Description: "Train on 3 consecutive local calendar days.",
            RuleSummary: "3 consecutive training days",
            Earned: bestStreak >= ThreeDayStreakTarget,
            CurrentValue: bestStreak,
            TargetValue: ThreeDayStreakTarget,
            EarnedAtUtc: earnedAtUtc);
    }

    private static AchievementBadge EvaluateTenSetSession(IReadOnlyList<WorkoutRecord> eligible)
    {
        var maxSetsInWorkout = eligible.Count == 0 ? 0 : eligible.Max(workout => workout.Sets.Count);
        var qualifying = eligible.FirstOrDefault(workout => workout.Sets.Count >= TenSetSessionTarget);
        return new AchievementBadge(
            Id: TenSetSessionId,
            Title: "10-Set Session",
            Description: "Complete at least 10 sets in a single workout.",
            RuleSummary: "10 sets in 1 workout",
            Earned: qualifying is not null,
            CurrentValue: maxSetsInWorkout,
            TargetValue: TenSetSessionTarget,
            EarnedAtUtc: qualifying?.PerformedAtUtc);
    }
}
