using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgressEndpointsTests(PostgresApiFactory factory)
{
    [Fact]
    public async Task ProgressTracksOwnedWorkoutsAndRecalculatesAfterDelete()
    {
        using var owner = factory.CreateAuthenticatedClient($"progress-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"progress-{Guid.NewGuid():N}");
        using var created = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80 } }
        });
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var workout = await created.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(workout);

        var progress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(progress);
        Assert.Single(progress.History);
        Assert.Equal(1, progress.Muscles.Single(x => x.Label == "Chest").Sets);
        Assert.Contains(progress.Weeks, week => week.VolumeKg == 400);
        Assert.Empty((await other.GetFromJsonAsync<ProgressResponse>("/api/progress"))!.History);

        using var deleted = await owner.DeleteAsync($"/api/workouts/{workout.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        Assert.Empty((await owner.GetFromJsonAsync<ProgressResponse>("/api/progress"))!.History);
    }

    [Fact]
    public async Task PhotosArePrivateAndValidateUploads()
    {
        using var owner = factory.CreateAuthenticatedClient($"photo-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"photo-{Guid.NewGuid():N}");
        var input = new PhotoInput(DateTimeOffset.UtcNow, 80, 20, 50, null);
        using var saved = await owner.PutAsJsonAsync("/api/progress/photos/Front/0", input);
        Assert.Equal(HttpStatusCode.OK, saved.StatusCode);
        Assert.Single((await owner.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos"))!);
        Assert.Empty((await other.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos"))!);
        using var invalid = await owner.PutAsJsonAsync("/api/progress/photos/Front/2", input);
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);
        using var deleted = await owner.DeleteAsync("/api/progress/photos/Front/0");
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
    }

    [Fact]
    public async Task BodyMapRequiresAuthentication()
    {
        using var anonymous = factory.CreateClient();
        using var response = await anonymous.GetAsync("/api/progress/body-map/current-week");
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task BodyMapTracksNewAccountRestingThresholdsEditsDeletesAndIsolation()
    {
        using var owner = factory.CreateAuthenticatedClient($"bodymap-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"bodymap-other-{Guid.NewGuid():N}");

        // 1. New account: no completed workouts ever -> starting state across all 6 groups.
        var initial = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(initial);
        Assert.False(initial.HasWorkoutHistory);
        Assert.Equal(15, initial.Groups.Count);
        Assert.All(initial.Groups, group =>
        {
            Assert.Equal(0, group.Sets);
            Assert.Equal("starting", group.Status);
        });

        // 2. Established account resting this week (only prior-week workout) -> rest state.
        using var priorCreate = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow.AddDays(-10),
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 } }
        });
        Assert.Equal(HttpStatusCode.Created, priorCreate.StatusCode);
        var priorWorkout = await priorCreate.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(priorWorkout);

        var resting = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(resting);
        Assert.True(resting.HasWorkoutHistory);
        Assert.All(resting.Groups, group =>
        {
            Assert.Equal(0, group.Sets);
            Assert.Equal("rest", group.Status);
        });

        // 3. Current-week workouts across every set threshold: 0 rest, 1 & 5 low, 6 & 11 building, 12 strong.
        var thresholdSets = new List<object>();
        thresholdSets.Add(new { exerciseId = "conventional-deadlift", repetitions = 5, loadKg = 100 }); // Back: 1 (low)
        for (var i = 0; i < 5; i++)
            thresholdSets.Add(new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 70 }); // Chest: 5 (low)
        for (var i = 0; i < 6; i++)
            thresholdSets.Add(new { exerciseId = "overhead-barbell-press", repetitions = 8, loadKg = 40 }); // Shoulders: 6 (building)
        for (var i = 0; i < 11; i++)
            thresholdSets.Add(new { exerciseId = "dumbbell-bicep-curl", repetitions = 10, loadKg = 12 }); // Arms: 11 (building)
        thresholdSets.Add(new { exerciseId = "tricep-rope-pushdown", repetitions = 10, loadKg = 12 });
        for (var i = 0; i < 12; i++)
            thresholdSets.Add(new { exerciseId = "barbell-back-squat", repetitions = 6, loadKg = 90 }); // Legs: 12 (strong)

        using var weekCreate = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = thresholdSets
        });
        Assert.Equal(HttpStatusCode.Created, weekCreate.StatusCode);
        var weekWorkout = await weekCreate.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(weekWorkout);

        var active = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(active);
        Assert.True(active.HasWorkoutHistory);
        Assert.Equal((1, "low"), GroupState(active, "Erector Spinae"));
        Assert.Equal((5, "low"), GroupState(active, "Chest"));
        Assert.Equal((6, "building"), GroupState(active, "Shoulder"));
        Assert.Equal((11, "building"), GroupState(active, "Biceps"));
        Assert.Equal((1, "low"), GroupState(active, "Triceps"));
        Assert.Equal((0, "rest"), GroupState(active, "Cardio"));
        Assert.Equal(thresholdSets.Count, active.Groups.Sum(group => group.Sets));
        Assert.Equal((0, "rest"), GroupState(active, "Abs / Core"));
        Assert.Equal((12, "strong"), GroupState(active, "Leg"));

        // 4. Account isolation: another user never sees owner's history or weekly sets.
        var otherMap = await other.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(otherMap);
        Assert.False(otherMap.HasWorkoutHistory);
        Assert.All(otherMap.Groups, group =>
        {
            Assert.Equal(0, group.Sets);
            Assert.Equal("starting", group.Status);
        });

        // 5. Editing the current-week workout updates counts and statuses immediately.
        var editedSets = Enumerable.Range(0, 12)
            .Select(_ => (object)new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 75 })
            .ToList();
        using var edited = await owner.PutAsJsonAsync($"/api/workouts/{weekWorkout.Id}", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = editedSets
        });
        Assert.Equal(HttpStatusCode.OK, edited.StatusCode);

        var afterEdit = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(afterEdit);
        Assert.True(afterEdit.HasWorkoutHistory);
        Assert.Equal((12, "strong"), GroupState(afterEdit, "Chest"));
        Assert.Equal((0, "rest"), GroupState(afterEdit, "Erector Spinae"));
        Assert.Equal((0, "rest"), GroupState(afterEdit, "Leg"));

        // 6. Deleting current-week workout returns established user to rest; deleting all workouts returns to starting.
        using var deleteWeek = await owner.DeleteAsync($"/api/workouts/{weekWorkout.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deleteWeek.StatusCode);
        var afterDeleteWeek = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(afterDeleteWeek);
        Assert.True(afterDeleteWeek.HasWorkoutHistory);
        Assert.All(afterDeleteWeek.Groups, group => Assert.Equal("rest", group.Status));

        using var deletePrior = await owner.DeleteAsync($"/api/workouts/{priorWorkout.Id}");
        Assert.Equal(HttpStatusCode.NoContent, deletePrior.StatusCode);
        var afterDeleteAll = await owner.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(afterDeleteAll);
        Assert.False(afterDeleteAll.HasWorkoutHistory);
        Assert.All(afterDeleteAll.Groups, group => Assert.Equal("starting", group.Status));
    }

    private static (int Sets, string Status) GroupState(BodyMapResponse response, string label)
    {
        var group = response.Groups.Single(x => x.Label == label);
        return (group.Sets, group.Status);
    }

    [Fact]
    public async Task HomeSummaryRequiresAuthentication()
    {
        using var anonymous = factory.CreateClient();
        using var response = await anonymous.GetAsync("/api/progress/home-summary");
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task HomeSummaryComputesRealWeeklyStatsConsistencyTodaySessionAndInvites()
    {
        var ownerUid = $"home-owner-{Guid.NewGuid():N}";
        var inviteeUid = $"home-invitee-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var invitee = factory.CreateAuthenticatedClient(inviteeUid);

        // Initialize both local accounts so invitations can target invitee.
        using var ownerSession = await owner.PostAsync("/api/auth/session", null);
        using var inviteeSession = await invitee.PostAsync("/api/auth/session", null);
        Assert.Equal(HttpStatusCode.OK, ownerSession.StatusCode);
        Assert.Equal(HttpStatusCode.OK, inviteeSession.StatusCode);

        // Create a program and schedule a session today for owner, then invite invitee.
        using var programCreate = await owner.PostAsJsonAsync("/api/programs", new
        {
            name = "Upper Power",
            description = "Bench and row",
            exercises = new[]
            {
                new { exerciseId = "barbell-bench-press", targetSets = 3, targetReps = 8, targetLoadKg = (decimal?)80, restSeconds = (int?)90 }
            }
        });
        Assert.Equal(HttpStatusCode.Created, programCreate.StatusCode);
        var program = await programCreate.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
        var versionId = program.GetProperty("currentVersionId").GetGuid();

        var localToday = new DateTimeOffset(DateTime.UtcNow.Date.AddHours(18));
        var sessionId = Guid.NewGuid();
        var pastSessionId = Guid.NewGuid();
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            db.ScheduledSessions.AddRange(
                new ScheduledSession
                {
                    Id = sessionId,
                    OwnerUid = ownerUid,
                    ProgramVersionId = versionId,
                    StartAtUtc = localToday,
                    DisplayTimezone = "UTC"
                },
                new ScheduledSession
                {
                    Id = pastSessionId,
                    OwnerUid = ownerUid,
                    ProgramVersionId = versionId,
                    StartAtUtc = localToday.AddDays(-3),
                    DisplayTimezone = "UTC"
                });
            await db.SaveChangesAsync();
        }

        using var inviteCreate = await owner.PostAsJsonAsync($"/api/scheduled-sessions/{sessionId}/invitations", new
        {
            inviteeUid
        });
        Assert.Equal(HttpStatusCode.Created, inviteCreate.StatusCode);

        // The expired invitation comes from a session that was planned earlier.
        using var pastInvite = await owner.PostAsJsonAsync($"/api/scheduled-sessions/{pastSessionId}/invitations", new
        {
            inviteeUid
        });
        Assert.Equal(HttpStatusCode.Created, pastInvite.StatusCode);

        // Log two consecutive workout days for owner (yesterday and today).
        using var w1 = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow.AddDays(-1),
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 10, loadKg = 60 } }
        });
        using var w2 = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = new[]
            {
                new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 80 },
                new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 80 }
            }
        });
        Assert.Equal(HttpStatusCode.Created, w1.StatusCode);
        Assert.Equal(HttpStatusCode.Created, w2.StatusCode);

        var ownerSummary = await owner.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(ownerSummary);
        Assert.True(ownerSummary.BodyMap.HasWorkoutHistory);
        Assert.NotNull(ownerSummary.TodaySession);
        Assert.Equal("scheduled", ownerSummary.TodaySession!.Source);
        Assert.Equal("Upper Power", ownerSummary.TodaySession.ProgramName);
        Assert.Single(ownerSummary.TodaySession.Exercises);
        Assert.Equal(7, ownerSummary.WeeklySummary.DailyActivity.Count);
        Assert.Equal(8, ownerSummary.WeeklySummary.WeeklyVolumeTrend.Count);
        Assert.Equal(8, ownerSummary.WeeklySummary.WeeklyBodyweightTrend.Count);
        Assert.NotNull(ownerSummary.WeeklySummary.WeeklyTrend);
        Assert.Equal(8, ownerSummary.WeeklySummary.WeeklyTrend!.Count);
        Assert.True(ownerSummary.WeeklySummary.WeeklyTrend[^1].Sets >= 2);
        Assert.True(ownerSummary.WeeklySummary.WeeklyTrend[^1].Sessions >= 1);
        Assert.True(ownerSummary.WeeklySummary.TotalSets >= 2);
        Assert.Equal(2, ownerSummary.Consistency.CurrentStreakDays);
        Assert.Equal(2, ownerSummary.Consistency.BestStreakDays);
        Assert.Equal(30, ownerSummary.Consistency.Last30Days.Count);
        Assert.Equal(2, ownerSummary.Consistency.DaysSinceStart);
        Assert.True(ownerSummary.Consistency.Last30Days[^1]);
        Assert.True(ownerSummary.Consistency.Last30Days[^2]);
        Assert.Empty(ownerSummary.PendingInvitations);

        // Invitee sees the pending invitation but none of owner's workouts or streaks.
        var inviteeSummary = await invitee.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(inviteeSummary);
        Assert.False(inviteeSummary.BodyMap.HasWorkoutHistory);
        Assert.Equal(0, inviteeSummary.Consistency.CurrentStreakDays);
        Assert.Equal(1, inviteeSummary.Consistency.DaysSinceStart);
        Assert.Single(inviteeSummary.PendingInvitations);
        Assert.Equal("Upper Power", inviteeSummary.PendingInvitations[0].ProgramName);
    }

    [Fact]
    public async Task HomeSummaryComputesDaysSinceStartForColdStartAndMatureAccounts()
    {
        var uid = $"days-since-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);
        using var session = await client.PostAsync("/api/auth/session", null);
        Assert.Equal(HttpStatusCode.OK, session.StatusCode);

        // Brand-new account created today -> Day 1.
        var day1 = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(day1);
        Assert.Equal(1, day1.Consistency.DaysSinceStart);

        // Move account CreatedAtUtc back 4 days -> Day 5 (cold start).
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var user = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid);
            user.CreatedAtUtc = DateTimeOffset.UtcNow.AddDays(-4);
            await db.SaveChangesAsync();
        }
        var day5 = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(day5);
        Assert.Equal(5, day5.Consistency.DaysSinceStart);

        // Move account CreatedAtUtc back 34 days -> Day 35 (mature rolling 30-day window).
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var user = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid);
            user.CreatedAtUtc = DateTimeOffset.UtcNow.AddDays(-34);
            await db.SaveChangesAsync();
        }
        var day35 = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(day35);
        Assert.Equal(35, day35.Consistency.DaysSinceStart);
    }

    [Fact]
    public async Task HomeSummaryAndProgressEvaluateAndRecalculateBadgesAfterEditAndDelete()
    {
        using var owner = factory.CreateAuthenticatedClient($"badges-owner-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"badges-other-{Guid.NewGuid():N}");

        // 1. Empty history: all three badges unearned while DailyMotivation stays populated.
        var emptyHome = await owner.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        var emptyProgress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(emptyHome?.Badges);
        Assert.NotNull(emptyProgress?.Badges);
        Assert.False(string.IsNullOrWhiteSpace(emptyHome!.DailyMotivation));
        Assert.Equal(3, emptyHome.Badges!.Count);
        Assert.All(emptyHome.Badges, badge => Assert.False(badge.Earned));
        Assert.All(emptyProgress!.Badges!, badge => Assert.False(badge.Earned));

        // 2. Log 3 consecutive workout days with 10 sets on day 3 -> all 3 badges earned.
        var baseUtc = DateTimeOffset.UtcNow.AddHours(-1);
        using var day1Res = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = baseUtc.AddDays(-2),
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 } }
        });
        using var day2Res = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = baseUtc.AddDays(-1),
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 } }
        });
        using var day3Res = await owner.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = baseUtc,
            sets = Enumerable.Range(0, 10)
                .Select(_ => new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 })
                .ToArray()
        });
        Assert.Equal(HttpStatusCode.Created, day1Res.StatusCode);
        Assert.Equal(HttpStatusCode.Created, day2Res.StatusCode);
        Assert.Equal(HttpStatusCode.Created, day3Res.StatusCode);
        var day1 = (await day1Res.Content.ReadFromJsonAsync<WorkoutHistory>())!;
        var day2 = (await day2Res.Content.ReadFromJsonAsync<WorkoutHistory>())!;
        var day3 = (await day3Res.Content.ReadFromJsonAsync<WorkoutHistory>())!;

        var allEarnedHome = await owner.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        var allEarnedProgress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.All(allEarnedHome!.Badges!, badge => Assert.True(badge.Earned));
        Assert.All(allEarnedProgress!.Badges!, badge => Assert.True(badge.Earned));
        Assert.False(string.IsNullOrWhiteSpace(allEarnedHome.DailyMotivation));

        // Another user remains isolated with zero earned badges.
        var otherHome = await other.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.All(otherHome!.Badges!, badge => Assert.False(badge.Earned));

        // 3. Edit day 3 down from 10 sets to 9 sets -> ten-set-session revokes immediately.
        using var editSets = await owner.PutAsJsonAsync($"/api/workouts/{day3.Id}", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = baseUtc,
            sets = Enumerable.Range(0, 9)
                .Select(_ => new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 })
                .ToArray()
        });
        Assert.Equal(HttpStatusCode.OK, editSets.StatusCode);

        var afterSetEdit = await owner.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.True(afterSetEdit!.Badges!.Single(b => b.Id == AchievementBadges.FirstWorkoutId).Earned);
        Assert.True(afterSetEdit.Badges!.Single(b => b.Id == AchievementBadges.ThreeDayStreakId).Earned);
        var tenSetAfterEdit = afterSetEdit.Badges!.Single(b => b.Id == AchievementBadges.TenSetSessionId);
        Assert.False(tenSetAfterEdit.Earned);
        Assert.Equal(9, tenSetAfterEdit.CurrentValue);

        // 4. Edit day 2 date to break the 3-day streak -> three-day-streak revokes immediately.
        using var editDate = await owner.PutAsJsonAsync($"/api/workouts/{day2.Id}", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = baseUtc.AddDays(-6),
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 60 } }
        });
        Assert.Equal(HttpStatusCode.OK, editDate.StatusCode);

        var afterDateEdit = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.True(afterDateEdit!.Badges!.Single(b => b.Id == AchievementBadges.FirstWorkoutId).Earned);
        Assert.False(afterDateEdit.Badges!.Single(b => b.Id == AchievementBadges.ThreeDayStreakId).Earned);
        Assert.False(afterDateEdit.Badges!.Single(b => b.Id == AchievementBadges.TenSetSessionId).Earned);

        // 5. Delete all workouts -> first-workout revokes too while DailyMotivation stays intact.
        Assert.Equal(HttpStatusCode.NoContent, (await owner.DeleteAsync($"/api/workouts/{day1.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await owner.DeleteAsync($"/api/workouts/{day2.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await owner.DeleteAsync($"/api/workouts/{day3.Id}")).StatusCode);

        var afterDeleteAll = await owner.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.All(afterDeleteAll!.Badges!, badge =>
        {
            Assert.False(badge.Earned);
            Assert.Equal(0, badge.CurrentValue);
        });
        Assert.False(string.IsNullOrWhiteSpace(afterDeleteAll.DailyMotivation));
    }
}
