using GymTracker.Api.Data;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class AchievementBadgesTests
{
    private static readonly DateTimeOffset NowUtc = new(2026, 12, 20, 12, 0, 0, TimeSpan.Zero);

    [Fact]
    public void EmptyHistoryReturnsAllThreeBadgesUnearned()
    {
        var badges = AchievementBadges.Evaluate([], TimeZoneInfo.Utc, NowUtc);

        Assert.Equal(3, badges.Count);
        Assert.Equal(
            [AchievementBadges.FirstWorkoutId, AchievementBadges.ThreeDayStreakId, AchievementBadges.TenSetSessionId],
            badges.Select(badge => badge.Id));
        Assert.All(badges, badge =>
        {
            Assert.False(badge.Earned);
            Assert.Equal(0, badge.CurrentValue);
            Assert.Null(badge.EarnedAtUtc);
            Assert.False(string.IsNullOrWhiteSpace(badge.Title));
            Assert.False(string.IsNullOrWhiteSpace(badge.Description));
            Assert.False(string.IsNullOrWhiteSpace(badge.RuleSummary));
        });
    }

    [Fact]
    public void FutureDatedWorkoutsAreExcludedFromBadgeEvaluation()
    {
        var futureWorkouts = new[]
        {
            BuildWorkout(NowUtc.AddHours(1), setCount: 12),
            BuildWorkout(NowUtc.AddDays(1), setCount: 12),
            BuildWorkout(NowUtc.AddDays(2), setCount: 12)
        };

        var badges = AchievementBadges.Evaluate(futureWorkouts, TimeZoneInfo.Utc, NowUtc);

        Assert.All(badges, badge =>
        {
            Assert.False(badge.Earned);
            Assert.Equal(0, badge.CurrentValue);
            Assert.Null(badge.EarnedAtUtc);
        });
    }

    [Fact]
    public void FirstWorkoutBoundaryAwardsAtOneAndRevokesWhenDeleted()
    {
        var workout = BuildWorkout(NowUtc.AddDays(-1), setCount: 3);

        var awarded = AchievementBadges.Evaluate([workout], TimeZoneInfo.Utc, NowUtc);
        var firstWorkout = awarded.Single(badge => badge.Id == AchievementBadges.FirstWorkoutId);
        Assert.True(firstWorkout.Earned);
        Assert.Equal(1, firstWorkout.CurrentValue);
        Assert.Equal(1, firstWorkout.TargetValue);
        Assert.Equal(workout.PerformedAtUtc, firstWorkout.EarnedAtUtc);

        var revoked = AchievementBadges.Evaluate([], TimeZoneInfo.Utc, NowUtc);
        var afterDelete = revoked.Single(badge => badge.Id == AchievementBadges.FirstWorkoutId);
        Assert.False(afterDelete.Earned);
        Assert.Equal(0, afterDelete.CurrentValue);
        Assert.Null(afterDelete.EarnedAtUtc);
    }

    [Fact]
    public void ThreeDayStreakRespectsBoundariesTimezoneAndRecalculatesAfterEditOrDelete()
    {
        // 3 workouts on the same UTC day do not satisfy a 3-day streak.
        var sameDay = new[]
        {
            BuildWorkout(new DateTimeOffset(2026, 12, 10, 7, 0, 0, TimeSpan.Zero), setCount: 3),
            BuildWorkout(new DateTimeOffset(2026, 12, 10, 12, 0, 0, TimeSpan.Zero), setCount: 3),
            BuildWorkout(new DateTimeOffset(2026, 12, 10, 18, 0, 0, TimeSpan.Zero), setCount: 3)
        };
        var sameDayBadge = AchievementBadges.Evaluate(sameDay, TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.False(sameDayBadge.Earned);
        Assert.Equal(1, sameDayBadge.CurrentValue);

        // Two separate 2-day runs still stay below the 3-day boundary.
        var twoDayRuns = new[]
        {
            BuildWorkout(new DateTimeOffset(2026, 12, 10, 10, 0, 0, TimeSpan.Zero), setCount: 3),
            BuildWorkout(new DateTimeOffset(2026, 12, 11, 10, 0, 0, TimeSpan.Zero), setCount: 3),
            BuildWorkout(new DateTimeOffset(2026, 12, 13, 10, 0, 0, TimeSpan.Zero), setCount: 3),
            BuildWorkout(new DateTimeOffset(2026, 12, 14, 10, 0, 0, TimeSpan.Zero), setCount: 3)
        };
        var twoDayBadge = AchievementBadges.Evaluate(twoDayRuns, TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.False(twoDayBadge.Earned);
        Assert.Equal(2, twoDayBadge.CurrentValue);
        Assert.Null(twoDayBadge.EarnedAtUtc);

        // 3 consecutive local days earn the badge deterministically regardless of input order.
        var day1 = BuildWorkout(new DateTimeOffset(2026, 12, 15, 18, 0, 0, TimeSpan.Zero), setCount: 2);
        var day2 = BuildWorkout(new DateTimeOffset(2026, 12, 16, 18, 0, 0, TimeSpan.Zero), setCount: 2);
        var day3 = BuildWorkout(new DateTimeOffset(2026, 12, 17, 18, 0, 0, TimeSpan.Zero), setCount: 2);

        var forward = AchievementBadges.Evaluate([day1, day2, day3], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        var reversed = AchievementBadges.Evaluate([day3, day1, day2], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.Equal(forward, reversed);
        Assert.True(forward.Earned);
        Assert.Equal(3, forward.CurrentValue);
        Assert.Equal(day3.PerformedAtUtc, forward.EarnedAtUtc);

        // Editing day 2 to a different day breaks the streak and revokes the badge.
        var movedDay2 = BuildWorkout(new DateTimeOffset(2026, 12, 19, 18, 0, 0, TimeSpan.Zero), setCount: 2);
        var afterEdit = AchievementBadges.Evaluate([day1, movedDay2, day3], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.False(afterEdit.Earned);
        Assert.Equal(1, afterEdit.CurrentValue);
        Assert.Null(afterEdit.EarnedAtUtc);

        // Deleting day 2 also revokes the badge.
        var afterDelete = AchievementBadges.Evaluate([day1, day3], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.False(afterDelete.Earned);
        Assert.Equal(1, afterDelete.CurrentValue);
        Assert.Null(afterDelete.EarnedAtUtc);

        // Profile timezone local calendar days govern consecutive day grouping.
        var utcMinusFive = TimeZoneInfo.CreateCustomTimeZone("Test-UTC-5", TimeSpan.FromHours(-5), "Test", "Test");
        var tzWorkouts = new[]
        {
            BuildWorkout(new DateTimeOffset(2026, 12, 11, 3, 0, 0, TimeSpan.Zero), setCount: 2), // Dec 10 22:00 local
            BuildWorkout(new DateTimeOffset(2026, 12, 11, 23, 0, 0, TimeSpan.Zero), setCount: 2), // Dec 11 18:00 local
            BuildWorkout(new DateTimeOffset(2026, 12, 12, 4, 0, 0, TimeSpan.Zero), setCount: 2)  // Dec 11 23:00 local
        };
        var tzBadge = AchievementBadges.Evaluate(tzWorkouts, utcMinusFive, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.ThreeDayStreakId);
        Assert.False(tzBadge.Earned);
        Assert.Equal(2, tzBadge.CurrentValue);
    }

    [Fact]
    public void TenSetSessionRespectsBoundariesAndRecalculatesAfterSetEditAndDelete()
    {
        // 9 sets in one session or 6+6 across two sessions stay below 10.
        var nineSets = BuildWorkout(NowUtc.AddDays(-4), setCount: 9);
        var nineBadge = AchievementBadges.Evaluate([nineSets], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.TenSetSessionId);
        Assert.False(nineBadge.Earned);
        Assert.Equal(9, nineBadge.CurrentValue);
        Assert.Null(nineBadge.EarnedAtUtc);

        var splitSessions = new[]
        {
            BuildWorkout(NowUtc.AddDays(-3), setCount: 6),
            BuildWorkout(NowUtc.AddDays(-2), setCount: 6)
        };
        var splitBadge = AchievementBadges.Evaluate(splitSessions, TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.TenSetSessionId);
        Assert.False(splitBadge.Earned);
        Assert.Equal(6, splitBadge.CurrentValue);
        Assert.Null(splitBadge.EarnedAtUtc);

        // Exactly 10 sets earns the badge.
        var tenSets = BuildWorkout(NowUtc.AddDays(-2), setCount: 10);
        var laterTwelveSets = BuildWorkout(NowUtc.AddDays(-1), setCount: 12);
        var earned = AchievementBadges.Evaluate([tenSets, laterTwelveSets], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.TenSetSessionId);
        Assert.True(earned.Earned);
        Assert.Equal(12, earned.CurrentValue);
        Assert.Equal(tenSets.PerformedAtUtc, earned.EarnedAtUtc);

        // Removing the earlier 10-set workout updates EarnedAtUtc to the remaining 12-set workout.
        var remaining = AchievementBadges.Evaluate([laterTwelveSets], TimeZoneInfo.Utc, NowUtc)
            .Single(badge => badge.Id == AchievementBadges.TenSetSessionId);
        Assert.True(remaining.Earned);
        Assert.Equal(12, remaining.CurrentValue);
        Assert.Equal(laterTwelveSets.PerformedAtUtc, remaining.EarnedAtUtc);

        // Editing the workout down to 9 sets revokes TenSetSession while preserving FirstWorkout.
        var editedDown = BuildWorkout(laterTwelveSets.PerformedAtUtc, setCount: 9);
        var afterEdit = AchievementBadges.Evaluate([editedDown], TimeZoneInfo.Utc, NowUtc);
        Assert.True(afterEdit.Single(badge => badge.Id == AchievementBadges.FirstWorkoutId).Earned);
        var revoked = afterEdit.Single(badge => badge.Id == AchievementBadges.TenSetSessionId);
        Assert.False(revoked.Earned);
        Assert.Equal(9, revoked.CurrentValue);
        Assert.Null(revoked.EarnedAtUtc);
    }

    private static WorkoutRecord BuildWorkout(DateTimeOffset performedAtUtc, int setCount)
    {
        var workoutId = Guid.NewGuid();
        return new WorkoutRecord
        {
            Id = workoutId,
            OwnerUid = "badge-test-owner",
            PerformedAtUtc = performedAtUtc,
            CreatedAtUtc = performedAtUtc,
            UpdatedAtUtc = performedAtUtc,
            Sets = Enumerable.Range(1, setCount)
                .Select(index => new WorkoutSet
                {
                    Id = Guid.NewGuid(),
                    WorkoutId = workoutId,
                    ExerciseId = "barbell-bench-press",
                    DisplayOrder = index,
                    Repetitions = 8,
                    LoadKg = 60m
                })
                .ToList()
        };
    }
}
