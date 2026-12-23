using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class ProgressMetricFixturesTests(PostgresApiFactory factory)
{
    private static readonly DateTimeOffset FixtureNow = new(2026, 12, 9, 12, 0, 0, TimeSpan.Zero);

    [Fact]
    public async Task ProgressMatchesHandComputedEightWeekFixtureAndRecalculatesAfterEditAndDelete()
    {
        using var app = WithFixtureClock();
        var ownerUid = $"progress-fixture-{Guid.NewGuid():N}";
        using var owner = CreateAuthenticatedClient(app, ownerUid);
        using var other = CreateAuthenticatedClient(app, $"progress-fixture-other-{Guid.NewGuid():N}");

        var empty = await GetProgressAsync(owner);
        Assert.Equal(
            new[] { "2026-10-19", "2026-10-26", "2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23", "2026-11-30", "2026-12-07" },
            empty.Weeks.Select(x => x.StartDate));
        Assert.All(empty.Weeks, week => AssertWeek(week, sessions: 0, volumeKg: 0m, bodyweightRepetitions: 0));
        AssertMuscles(empty, back: 0, chest: 0, shoulders: 0, arms: 0, core: 0, legs: 0);
        Assert.Empty(empty.History);
        Assert.All(empty.Metrics, metric =>
        {
            Assert.Null(metric.BestLoadKg);
            Assert.Null(metric.BestRepetitions);
            Assert.All(metric.WeeklyBestKg, value => Assert.Null(value));
            Assert.All(metric.WeeklyBestRepetitions, value => Assert.Null(value));
        });

        // Fixture A: 5 x 80 kg bench, 12 unloaded bench reps, 4 x 100 kg squat,
        // 2 x 0 kg deadlift, and 12 push-ups. Null load contributes no volume;
        // explicit 0 kg contributes zero volume and remains a valid load record.
        var workoutA = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 10, 20, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 5, 80m), new FixtureSet("barbell-bench-press", 12, null),
            new FixtureSet("barbell-back-squat", 4, 100m), new FixtureSet("conventional-deadlift", 2, 0m),
            new FixtureSet("push-up", 12, null));

        // Fixture B contributes 300 + 550 kg-reps and separates max load from max reps.
        var workoutB = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 10, 23, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 3, 100m), new FixtureSet("conventional-deadlift", 5, 110m),
            new FixtureSet("push-up", 7, null));

        // Later week: 8 x 60 kg bench and 10 push-ups.
        _ = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 10, 28, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 8, 60m), new FixtureSet("push-up", 10, null));

        // A recent observation makes the ?weeks=4 selection independently checkable.
        _ = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 11, 17, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 2, 75m), new FixtureSet("push-up", 5, null));

        // Another owner's large record must not affect this response.
        _ = await CreateWorkoutAsync(other, new DateTimeOffset(2026, 10, 21, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 50, 500m));

        var recorded = await GetProgressAsync(owner);
        Assert.Equal(new[] { 17, 8, 0, 0, 2, 0, 0, 0 }, recorded.Weeks.Select(week => week.WeightedRepetitions));
        AssertWeek(recorded.Weeks[0], sessions: 2, volumeKg: 1_650m, bodyweightRepetitions: 19);
        AssertWeek(recorded.Weeks[1], sessions: 1, volumeKg: 480m, bodyweightRepetitions: 10);
        AssertWeek(recorded.Weeks[4], sessions: 1, volumeKg: 150m, bodyweightRepetitions: 5);
        Assert.All(recorded.Weeks.Skip(2).Take(2).Concat(recorded.Weeks.Skip(5)), week =>
            AssertWeek(week, sessions: 0, volumeKg: 0m, bodyweightRepetitions: 0));
        AssertMuscles(recorded, back: 2, chest: 9, shoulders: 0, arms: 0, core: 0, legs: 1);
        Assert.Equal(4, recorded.History.Count);
        AssertMetric(recorded, "barbell-bench-press", bestLoadKg: 100m, bestRepetitions: 12,
            weeklyLoads: [100m, 60m, null, null, 75m, null, null, null],
            weeklyRepetitions: [12, 8, null, null, 2, null, null, null]);
        AssertMetric(recorded, "barbell-back-squat", bestLoadKg: 100m, bestRepetitions: 4,
            weeklyLoads: [100m, null, null, null, null, null, null, null],
            weeklyRepetitions: [4, null, null, null, null, null, null, null]);
        AssertMetric(recorded, "conventional-deadlift", bestLoadKg: 110m, bestRepetitions: 5,
            weeklyLoads: [110m, null, null, null, null, null, null, null],
            weeklyRepetitions: [5, null, null, null, null, null, null, null]);
        AssertMetric(recorded, "push-up", bestLoadKg: null, bestRepetitions: 12,
            weeklyLoads: [null, null, null, null, null, null, null, null],
            weeklyRepetitions: [12, 10, null, null, 5, null, null, null]);
        Assert.DoesNotContain(recorded.History, workout => workout.Sets.Any(set => set.LoadKg == 500m));
        var otherProgress = await GetProgressAsync(other);
        Assert.Single(otherProgress.History);
        Assert.Equal(25_000m, otherProgress.Weeks[0].VolumeKg);
        AssertMuscles(otherProgress, back: 0, chest: 1, shoulders: 0, arms: 0, core: 0, legs: 0);
        AssertMetric(otherProgress, "barbell-bench-press", bestLoadKg: 500m, bestRepetitions: 50,
            weeklyLoads: [500m, null, null, null, null, null, null, null],
            weeklyRepetitions: [50, null, null, null, null, null, null, null]);

        // Editing replaces the full set list. The unloaded 12-rep bench and original sets disappear.
        using (var edited = await owner.PutAsJsonAsync($"/api/workouts/{workoutA}", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = new DateTimeOffset(2026, 10, 20, 18, 0, 0, TimeSpan.Zero),
            sets = new[]
            {
                new { exerciseId = "barbell-bench-press", repetitions = 6, loadKg = (decimal?)90m },
                new { exerciseId = "barbell-back-squat", repetitions = 2, loadKg = (decimal?)100m },
                new { exerciseId = "conventional-deadlift", repetitions = 4, loadKg = (decimal?)0m },
                new { exerciseId = "push-up", repetitions = 10, loadKg = (decimal?)null }
            }
        }))
        {
            Assert.Equal(HttpStatusCode.OK, edited.StatusCode);
        }

        var afterEdit = await GetProgressAsync(owner);
        AssertWeek(afterEdit.Weeks[0], sessions: 2, volumeKg: 1_590m, bodyweightRepetitions: 17);
        AssertMuscles(afterEdit, back: 2, chest: 8, shoulders: 0, arms: 0, core: 0, legs: 1);
        AssertMetric(afterEdit, "barbell-bench-press", bestLoadKg: 100m, bestRepetitions: 8,
            weeklyLoads: [100m, 60m, null, null, 75m, null, null, null],
            weeklyRepetitions: [6, 8, null, null, 2, null, null, null]);
        AssertMetric(afterEdit, "barbell-back-squat", bestLoadKg: 100m, bestRepetitions: 2,
            weeklyLoads: [100m, null, null, null, null, null, null, null],
            weeklyRepetitions: [2, null, null, null, null, null, null, null]);

        using (var deleted = await owner.DeleteAsync($"/api/workouts/{workoutB}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        }

        var afterDelete = await GetProgressAsync(owner);
        AssertWeek(afterDelete.Weeks[0], sessions: 1, volumeKg: 740m, bodyweightRepetitions: 10);
        AssertWeek(afterDelete.Weeks[1], sessions: 1, volumeKg: 480m, bodyweightRepetitions: 10);
        AssertWeek(afterDelete.Weeks[4], sessions: 1, volumeKg: 150m, bodyweightRepetitions: 5);
        AssertMuscles(afterDelete, back: 1, chest: 6, shoulders: 0, arms: 0, core: 0, legs: 1);
        Assert.Equal(3, afterDelete.History.Count);
        // Max load is 90 kg in week 0, while max reps is 8 in week 1: the two records
        // must be computed independently and then recalculated when their source sets disappear.
        AssertMetric(afterDelete, "barbell-bench-press", bestLoadKg: 90m, bestRepetitions: 8,
            weeklyLoads: [90m, 60m, null, null, 75m, null, null, null],
            weeklyRepetitions: [6, 8, null, null, 2, null, null, null]);
        AssertMetric(afterDelete, "conventional-deadlift", bestLoadKg: 0m, bestRepetitions: 4,
            weeklyLoads: [0m, null, null, null, null, null, null, null],
            weeklyRepetitions: [4, null, null, null, null, null, null, null]);

        var recent = await GetProgressAsync(owner, "?weeks=4");
        Assert.Equal(new[] { "2026-11-16", "2026-11-23", "2026-11-30", "2026-12-07" },
            recent.Weeks.Select(x => x.StartDate));
        Assert.Equal(4, recent.Weeks.Count);
        AssertWeek(recent.Weeks[0], sessions: 1, volumeKg: 150m, bodyweightRepetitions: 5);
        AssertMuscles(recent, back: 0, chest: 2, shoulders: 0, arms: 0, core: 0, legs: 0);
        AssertMetric(recent, "barbell-bench-press", bestLoadKg: 75m, bestRepetitions: 2,
            weeklyLoads: [75m, null, null, null], weeklyRepetitions: [2, null, null, null]);
        using var invalidWeeks = await owner.GetAsync("/api/progress?weeks=5");
        Assert.Equal(HttpStatusCode.BadRequest, invalidWeeks.StatusCode);

        _ = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 12, 10, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 500, 1_000m));
        var futureExcluded = await GetProgressAsync(owner);
        AssertWeek(futureExcluded.Weeks[7], sessions: 0, volumeKg: 0m, bodyweightRepetitions: 0);
        AssertMuscles(futureExcluded, back: 1, chest: 6, shoulders: 0, arms: 0, core: 0, legs: 1);
        AssertMetric(futureExcluded, "barbell-bench-press", bestLoadKg: 90m, bestRepetitions: 8,
            weeklyLoads: [90m, 60m, null, null, 75m, null, null, null],
            weeklyRepetitions: [6, 8, null, null, 2, null, null, null]);
        Assert.Equal(4, futureExcluded.History.Count);
    }

    [Fact]
    public async Task ProgressUsesProfileTimezoneForMondayBoundaries()
    {
        using var app = WithFixtureClock();
        var uid = $"progress-timezone-{Guid.NewGuid():N}";
        using var client = CreateAuthenticatedClient(app, uid);
        using (var session = await client.PostAsync("/api/auth/session", content: null))
        {
            Assert.Equal(HttpStatusCode.OK, session.StatusCode);
        }

        using (var update = await client.PutAsJsonAsync($"/api/users/{uid}/profile",
            new UpdateProfileRequest("Progress Fixture", 22, 180m, 80m, "Intermediate", "Strength", "Barbell", "Europe/Istanbul")))
        {
            Assert.Equal(HttpStatusCode.OK, update.StatusCode);
        }

        // Istanbul is UTC+3 here. 20:59Z is still Sunday, while 21:00Z is Monday 00:00.
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 6, 20, 59, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 3, 50m));
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 6, 21, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 4, 60m));

        var progress = await GetProgressAsync(client);
        Assert.Equal("2026-11-30", progress.Weeks[6].StartDate);
        Assert.Equal("2026-12-07", progress.Weeks[7].StartDate);
        AssertWeek(progress.Weeks[6], sessions: 1, volumeKg: 150m, bodyweightRepetitions: 0);
        AssertWeek(progress.Weeks[7], sessions: 1, volumeKg: 240m, bodyweightRepetitions: 0);
        AssertMuscles(progress, back: 0, chest: 2, shoulders: 0, arms: 0, core: 0, legs: 0);
        AssertMetric(progress, "barbell-bench-press", bestLoadKg: 60m, bestRepetitions: 4,
            weeklyLoads: [null, null, null, null, null, null, 50m, 60m],
            weeklyRepetitions: [null, null, null, null, null, null, 3, 4]);
    }

    [Fact]
    public async Task ProgressEndpointsFallBackToUtcWhenStoredTimezoneIsInvalid()
    {
        using var app = WithFixtureClock();
        var uid = $"progress-invalid-tz-{Guid.NewGuid():N}";
        using var client = CreateAuthenticatedClient(app, uid);
        using (var session = await client.PostAsync("/api/auth/session", content: null))
        {
            Assert.Equal(HttpStatusCode.OK, session.StatusCode);
        }

        await using (var scope = app.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var account = await db.UserAccounts.SingleAsync(x => x.FirebaseUid == uid);
            account.DisplayTimezone = "Invalid/Timezone_Fixture";
            await db.SaveChangesAsync();
        }

        // Under UTC fallback: 2026-12-06T23:59Z is Sunday (previous week), 2026-12-07T00:00Z is Monday (current week).
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 6, 23, 59, 0, TimeSpan.Zero),
            new FixtureSet("barbell-back-squat", 5, 100m));
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 7, 0, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 6, 80m));

        var progress = await GetProgressAsync(client);
        Assert.Equal("2026-11-30", progress.Weeks[6].StartDate);
        Assert.Equal("2026-12-07", progress.Weeks[7].StartDate);
        AssertWeek(progress.Weeks[6], sessions: 1, volumeKg: 500m, bodyweightRepetitions: 0);
        AssertWeek(progress.Weeks[7], sessions: 1, volumeKg: 480m, bodyweightRepetitions: 0);
        AssertMuscles(progress, back: 0, chest: 1, shoulders: 0, arms: 0, core: 0, legs: 1);

        using var musclesResponse = await client.GetAsync("/api/progress/muscles/current-week");
        Assert.Equal(HttpStatusCode.OK, musclesResponse.StatusCode);
        var muscles = await musclesResponse.Content.ReadFromJsonAsync<List<MuscleCount>>();
        Assert.NotNull(muscles);
        Assert.Equal(1, muscles.Single(x => x.Label == "Chest").Sets);
        Assert.Equal(0, muscles.Single(x => x.Label == "Leg").Sets);

        using var bodyMapResponse = await client.GetAsync("/api/progress/body-map/current-week");
        Assert.Equal(HttpStatusCode.OK, bodyMapResponse.StatusCode);
        var bodyMap = await bodyMapResponse.Content.ReadFromJsonAsync<BodyMapResponse>();
        Assert.NotNull(bodyMap);
        Assert.True(bodyMap.HasWorkoutHistory);
        Assert.Equal(1, bodyMap.Groups.Single(x => x.Label == "Chest").Sets);
        Assert.Equal("low", bodyMap.Groups.Single(x => x.Label == "Chest").Status);
        Assert.Equal(0, bodyMap.Groups.Single(x => x.Label == "Leg").Sets);

        using var homeResponse = await client.GetAsync("/api/progress/home-summary");
        Assert.Equal(HttpStatusCode.OK, homeResponse.StatusCode);
        var home = await homeResponse.Content.ReadFromJsonAsync<HomeSummaryResponse>();
        Assert.NotNull(home);
        Assert.True(home.BodyMap.HasWorkoutHistory);
        Assert.Equal(1, home.WeeklySummary.Sessions);
        Assert.Equal(1, home.WeeklySummary.PreviousSessions);
        Assert.Equal(480m, home.WeeklySummary.VolumeKg);
        Assert.Equal(500m, home.WeeklySummary.PreviousVolumeKg);
    }

    [Fact]
    public async Task CurrentWeekAndHomeSummaryExcludeFutureDatedWorkouts()
    {
        using var app = WithFixtureClock();
        var uid = $"progress-future-excl-{Guid.NewGuid():N}";
        using var client = CreateAuthenticatedClient(app, uid);

        // Two future-dated workouts later in the same Mon-Sun week (FixtureNow is Wed 2026-12-09 12:00Z).
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 10, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 10, 100m),
            new FixtureSet("barbell-bench-press", 10, 100m),
            new FixtureSet("push-up", 20, null));
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 11, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("conventional-deadlift", 5, 140m));

        // Phase 1: Only future workouts exist -> treated as no history / zero sets / zero streaks.
        var musclesFutureOnly = await client.GetFromJsonAsync<List<MuscleCount>>("/api/progress/muscles/current-week");
        Assert.NotNull(musclesFutureOnly);
        Assert.All(musclesFutureOnly, m => Assert.Equal(0, m.Sets));

        var bodyMapFutureOnly = await client.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(bodyMapFutureOnly);
        Assert.False(bodyMapFutureOnly.HasWorkoutHistory);
        Assert.All(bodyMapFutureOnly.Groups, g =>
        {
            Assert.Equal(0, g.Sets);
            Assert.Equal("starting", g.Status);
        });

        var homeFutureOnly = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(homeFutureOnly);
        Assert.False(homeFutureOnly.BodyMap.HasWorkoutHistory);
        Assert.All(homeFutureOnly.BodyMap.Groups, g =>
        {
            Assert.Equal(0, g.Sets);
            Assert.Equal("starting", g.Status);
        });
        Assert.Equal(0, homeFutureOnly.WeeklySummary.Sessions);
        Assert.Equal(0, homeFutureOnly.WeeklySummary.TotalSets);
        Assert.Equal(0, homeFutureOnly.WeeklySummary.TotalReps);
        Assert.Equal(0m, homeFutureOnly.WeeklySummary.VolumeKg);
        Assert.Equal(0, homeFutureOnly.WeeklySummary.BodyweightReps);
        Assert.All(homeFutureOnly.WeeklySummary.WeeklyVolumeTrend, v => Assert.Equal(0m, v));
        Assert.All(homeFutureOnly.WeeklySummary.WeeklyBodyweightTrend, r => Assert.Equal(0, r));
        Assert.Equal(0, homeFutureOnly.Consistency.CurrentStreakDays);
        Assert.Equal(0, homeFutureOnly.Consistency.BestStreakDays);
        Assert.Equal(0, homeFutureOnly.Consistency.SessionsLast30Days);
        Assert.Equal(0, homeFutureOnly.Consistency.SessionsThisWeek);
        Assert.All(homeFutureOnly.Consistency.Last30Days, active => Assert.False(active));

        // Phase 2: Add one real workout before FixtureNow -> only this workout counts; future streak is ignored.
        _ = await CreateWorkoutAsync(client, new DateTimeOffset(2026, 12, 9, 9, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-back-squat", 5, 80m),
            new FixtureSet("barbell-back-squat", 5, 80m));

        var musclesMixed = await client.GetFromJsonAsync<List<MuscleCount>>("/api/progress/muscles/current-week");
        Assert.NotNull(musclesMixed);
        Assert.Equal(2, musclesMixed.Single(x => x.Label == "Leg").Sets);
        Assert.Equal(0, musclesMixed.Single(x => x.Label == "Chest").Sets);
        Assert.Equal(0, musclesMixed.Single(x => x.Label == "Erector Spinae").Sets);

        var bodyMapMixed = await client.GetFromJsonAsync<BodyMapResponse>("/api/progress/body-map/current-week");
        Assert.NotNull(bodyMapMixed);
        Assert.True(bodyMapMixed.HasWorkoutHistory);
        Assert.Equal(2, bodyMapMixed.Groups.Single(x => x.Label == "Leg").Sets);
        Assert.Equal("low", bodyMapMixed.Groups.Single(x => x.Label == "Leg").Status);
        Assert.Equal(0, bodyMapMixed.Groups.Single(x => x.Label == "Chest").Sets);
        Assert.Equal("rest", bodyMapMixed.Groups.Single(x => x.Label == "Chest").Status);

        var homeMixed = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(homeMixed);
        Assert.True(homeMixed.BodyMap.HasWorkoutHistory);
        Assert.Equal(2, homeMixed.BodyMap.Groups.Single(x => x.Label == "Leg").Sets);
        Assert.Equal(0, homeMixed.BodyMap.Groups.Single(x => x.Label == "Chest").Sets);
        Assert.Equal(1, homeMixed.WeeklySummary.Sessions);
        Assert.Equal(2, homeMixed.WeeklySummary.TotalSets);
        Assert.Equal(10, homeMixed.WeeklySummary.TotalReps);
        Assert.Equal(800m, homeMixed.WeeklySummary.VolumeKg);
        Assert.Equal(0, homeMixed.WeeklySummary.BodyweightReps);
        Assert.Equal(1, homeMixed.Consistency.CurrentStreakDays);
        Assert.Equal(1, homeMixed.Consistency.BestStreakDays);
        Assert.Equal(1, homeMixed.Consistency.SessionsLast30Days);
        Assert.Equal(1, homeMixed.Consistency.SessionsThisWeek);
        Assert.Equal(1, homeMixed.Consistency.Last30Days.Count(active => active));
        Assert.True(homeMixed.Consistency.Last30Days[^1]);
    }

    [Fact]
    public async Task HomeSummaryStreakAllowsUpToFourRestDaysAndResetsAfterFive()
    {
        using var app = WithFixtureClock();
        var uid = $"streak-window-{Guid.NewGuid():N}";
        using var client = CreateAuthenticatedClient(app, uid);

        // FixtureNow is 2026-12-09 18:00 UTC.
        // Run 1 (4 active days, gaps of 2 and 4 days -> max 3 rest days): Nov 20, 22, 24, 28
        // 5 consecutive rest days: Nov 29, Nov 30, Dec 1, Dec 2, Dec 3 -> resets!
        // Run 2 (2 active days, 4 rest days between Dec 4 and Dec 9): Dec 4, Dec 9
        foreach (var day in new[]
                 {
                     new DateTimeOffset(2026, 11, 20, 10, 0, 0, TimeSpan.Zero),
                     new DateTimeOffset(2026, 11, 22, 10, 0, 0, TimeSpan.Zero),
                     new DateTimeOffset(2026, 11, 24, 10, 0, 0, TimeSpan.Zero),
                     new DateTimeOffset(2026, 11, 28, 10, 0, 0, TimeSpan.Zero),
                     new DateTimeOffset(2026, 12, 4, 10, 0, 0, TimeSpan.Zero),
                     new DateTimeOffset(2026, 12, 9, 10, 0, 0, TimeSpan.Zero),
                 })
        {
            _ = await CreateWorkoutAsync(client, day, new FixtureSet("barbell-bench-press", 8, 70m));
        }

        var summary = await client.GetFromJsonAsync<HomeSummaryResponse>("/api/progress/home-summary");
        Assert.NotNull(summary);
        Assert.Equal(2, summary.Consistency.CurrentStreakDays);
        Assert.Equal(4, summary.Consistency.BestStreakDays);
    }

    private WebApplicationFactory<Program> WithFixtureClock() => factory.WithWebHostBuilder(builder =>
        builder.ConfigureServices(services => services.AddSingleton<TimeProvider>(new FixtureClock(FixtureNow))));

    private static HttpClient CreateAuthenticatedClient(WebApplicationFactory<Program> app, string uid)
    {
        var client = app.CreateClient();
        var token = PostgresApiFactory.CreateFirebaseJwt(uid, $"{uid}@example.com", expiresAtUtc: FixtureNow.AddHours(1));
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private static async Task<Guid> CreateWorkoutAsync(HttpClient client, DateTimeOffset performedAtUtc,
        params FixtureSet[] sets)
    {
        using var response = await client.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc,
            sets = sets.Select(x => new { exerciseId = x.ExerciseId, repetitions = x.Repetitions, loadKg = x.LoadKg })
        });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var workout = await response.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(workout);
        return workout.Id;
    }

    private static async Task<ProgressPayload> GetProgressAsync(HttpClient client, string query = "")
    {
        using var response = await client.GetAsync($"/api/progress{query}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var progress = await response.Content.ReadFromJsonAsync<ProgressPayload>();
        Assert.NotNull(progress);
        return progress;
    }

    private static void AssertWeek(ProgressWeekPayload actual, int sessions, decimal volumeKg, int bodyweightRepetitions)
    {
        Assert.Equal(sessions, actual.Sessions);
        Assert.Equal(volumeKg, actual.VolumeKg);
        Assert.Equal(bodyweightRepetitions, actual.BodyweightRepetitions);
    }

    private static void AssertMuscles(ProgressPayload progress, int back, int chest, int shoulders,
        int arms, int core, int legs)
    {
        var expected = new Dictionary<string, int>
        {
            ["erector-spinae"] = back,
            ["chest"] = chest,
            ["shoulder"] = shoulders,
            ["biceps"] = arms,
            ["abs-core"] = core,
            ["leg"] = legs
        };
        Assert.Equal(ExerciseTargets.All.Select(target =>
            new MuscleMetric(target.Label, expected.GetValueOrDefault(target.Id), target.Id)), progress.Muscles);
    }

    private static void AssertMetric(ProgressPayload progress, string exerciseId, decimal? bestLoadKg,
        int? bestRepetitions, decimal?[] weeklyLoads, int?[] weeklyRepetitions)
    {
        var metric = Assert.Single(progress.Metrics, x => x.ExerciseId == exerciseId);
        Assert.Equal(bestLoadKg, metric.BestLoadKg);
        Assert.Equal(bestRepetitions, metric.BestRepetitions);
        Assert.Equal(weeklyLoads, metric.WeeklyBestKg);
        Assert.Equal(weeklyRepetitions, metric.WeeklyBestRepetitions);
    }

    private sealed class FixtureClock(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }

    private sealed record FixtureSet(string ExerciseId, int Repetitions, decimal? LoadKg);
    private sealed record MuscleMetric(string Label, int Sets, string TargetId);
    private sealed record ProgressPayload(IReadOnlyList<ProgressWeekPayload> Weeks,
        IReadOnlyList<MuscleMetric> Muscles,
        IReadOnlyList<ProgressMetricPayload> Metrics, IReadOnlyList<WorkoutHistory> History);
    private sealed record ProgressWeekPayload(string StartDate, int Sessions, decimal VolumeKg, int BodyweightRepetitions,
        int WeightedRepetitions);
    private sealed record ProgressMetricPayload(string Label, string ExerciseId, decimal? BestLoadKg,
        int? BestRepetitions, IReadOnlyList<decimal?> WeeklyBestKg, IReadOnlyList<int?> WeeklyBestRepetitions);
}

public sealed class ProgressTimezoneUnitTests
{
    [Fact]
    public void ToUtcStartAdvancesAcross30MinuteMidnightSpringForwardGap()
    {
        // Custom UTC+10 zone that springs forward +30 min at 00:00 on Oct 5 (Monday in 2026).
        var rule = TimeZoneInfo.AdjustmentRule.CreateAdjustmentRule(
            dateStart: new DateTime(2026, 1, 1),
            dateEnd: new DateTime(2026, 12, 31),
            daylightDelta: TimeSpan.FromMinutes(30),
            daylightTransitionStart: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 0, 0, 0), month: 10, day: 5),
            daylightTransitionEnd: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 2, 0, 0), month: 4, day: 5));
        var tz = TimeZoneInfo.CreateCustomTimeZone(
            id: "Custom/SpringForward30",
            baseUtcOffset: TimeSpan.FromHours(10),
            displayName: "Custom +10/+10:30",
            standardDisplayName: "Custom Standard",
            daylightDisplayName: "Custom Daylight",
            adjustmentRules: [rule]);

        var monday = new DateTime(2026, 10, 5, 0, 0, 0, DateTimeKind.Unspecified);
        Assert.True(tz.IsInvalidTime(monday));

        // 00:00..00:29 do not exist; first valid local instant is 00:30+10:30 == 2026-10-04T14:00:00Z.
        var expected = new DateTimeOffset(2026, 10, 4, 14, 0, 0, TimeSpan.Zero);
        var actual = ProgressEndpoints.ToUtcStart(monday, tz);
        Assert.Equal(expected, actual);
        Assert.Equal(TimeSpan.Zero, actual.Offset);

        // A workout at 00:35 local (14:05Z) falls on Monday and must not be dropped.
        var workoutAt0035Local = expected.AddMinutes(5);
        Assert.True(workoutAt0035Local >= actual);
        Assert.Equal(monday.Date, TimeZoneInfo.ConvertTime(workoutAt0035Local, tz).Date);
    }

    [Fact]
    public void ToUtcStartAdvancesAcross60MinuteMidnightSpringForwardGap()
    {
        // Custom UTC-5 zone that springs forward +60 min at 00:00 on Mar 9 (Monday in 2026).
        var rule = TimeZoneInfo.AdjustmentRule.CreateAdjustmentRule(
            dateStart: new DateTime(2026, 1, 1),
            dateEnd: new DateTime(2026, 12, 31),
            daylightDelta: TimeSpan.FromHours(1),
            daylightTransitionStart: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 0, 0, 0), month: 3, day: 9),
            daylightTransitionEnd: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 2, 0, 0), month: 11, day: 2));
        var customTz = TimeZoneInfo.CreateCustomTimeZone(
            id: "Custom/SpringForward60",
            baseUtcOffset: TimeSpan.FromHours(-5),
            displayName: "Custom -5/-4",
            standardDisplayName: "Custom Standard",
            daylightDisplayName: "Custom Daylight",
            adjustmentRules: [rule]);

        var customMonday = new DateTime(2026, 3, 9, 0, 0, 0, DateTimeKind.Unspecified);
        Assert.True(customTz.IsInvalidTime(customMonday));
        Assert.Equal(
            new DateTimeOffset(2026, 3, 9, 5, 0, 0, TimeSpan.Zero),
            ProgressEndpoints.ToUtcStart(customMonday, customTz));

        // Also validate real system IANA timezone America/Havana when host tzdata has a midnight spring-forward.
        if (TimeZoneInfo.TryFindSystemTimeZoneById("America/Havana", out var havana))
        {
            var havanaSpring = new DateTime(2026, 3, 8, 0, 0, 0, DateTimeKind.Unspecified);
            if (havana.IsInvalidTime(havanaSpring))
            {
                var start = ProgressEndpoints.ToUtcStart(havanaSpring, havana);
                Assert.Equal(new DateTimeOffset(2026, 3, 8, 5, 0, 0, TimeSpan.Zero), start);
                Assert.Equal(TimeSpan.Zero, start.Offset);
            }
        }
    }

    [Fact]
    public void ToUtcStartPicksEarliestUtcInstantAtAmbiguousMidnightFallBack()
    {
        // Negative base offset (UTC-5, DST UTC-4): falls back 01:00 DST -> 00:00 STD on Monday 2026-11-02.
        var negRule = TimeZoneInfo.AdjustmentRule.CreateAdjustmentRule(
            dateStart: new DateTime(2026, 1, 1),
            dateEnd: new DateTime(2026, 12, 31),
            daylightDelta: TimeSpan.FromHours(1),
            daylightTransitionStart: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 2, 0, 0), month: 3, day: 9),
            daylightTransitionEnd: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 1, 0, 0), month: 11, day: 2));
        var negTz = TimeZoneInfo.CreateCustomTimeZone(
            id: "Custom/FallBackNeg",
            baseUtcOffset: TimeSpan.FromHours(-5),
            displayName: "Custom -5/-4",
            standardDisplayName: "Custom Standard",
            daylightDisplayName: "Custom Daylight",
            adjustmentRules: [negRule]);

        var negMonday = new DateTime(2026, 11, 2, 0, 0, 0, DateTimeKind.Unspecified);
        Assert.True(negTz.IsAmbiguousTime(negMonday));
        // Earliest midnight is 00:00-04:00 (04:00Z), NOT 00:00-05:00 (05:00Z).
        var negStart = ProgressEndpoints.ToUtcStart(negMonday, negTz);
        Assert.Equal(new DateTimeOffset(2026, 11, 2, 4, 0, 0, TimeSpan.Zero), negStart);
        Assert.Equal(TimeSpan.Zero, negStart.Offset);

        // Workout during first DST hour of Monday (00:30-04:00 == 04:30Z) must be included.
        var firstHourWorkout = new DateTimeOffset(2026, 11, 2, 4, 30, 0, TimeSpan.Zero);
        Assert.True(firstHourWorkout >= negStart);
        Assert.Equal(negMonday.Date, TimeZoneInfo.ConvertTime(firstHourWorkout, negTz).Date);

        // Positive base offset (UTC+2, DST UTC+3): falls back 01:00 DST -> 00:00 STD on Monday 2026-10-26.
        var posRule = TimeZoneInfo.AdjustmentRule.CreateAdjustmentRule(
            dateStart: new DateTime(2026, 1, 1),
            dateEnd: new DateTime(2026, 12, 31),
            daylightDelta: TimeSpan.FromHours(1),
            daylightTransitionStart: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 2, 0, 0), month: 3, day: 30),
            daylightTransitionEnd: TimeZoneInfo.TransitionTime.CreateFixedDateRule(
                new DateTime(1, 1, 1, 1, 0, 0), month: 10, day: 26));
        var posTz = TimeZoneInfo.CreateCustomTimeZone(
            id: "Custom/FallBackPos",
            baseUtcOffset: TimeSpan.FromHours(2),
            displayName: "Custom +2/+3",
            standardDisplayName: "Custom Standard",
            daylightDisplayName: "Custom Daylight",
            adjustmentRules: [posRule]);

        var posMonday = new DateTime(2026, 10, 26, 0, 0, 0, DateTimeKind.Unspecified);
        Assert.True(posTz.IsAmbiguousTime(posMonday));
        // Earliest midnight is 00:00+03:00 (2026-10-25T21:00:00Z), NOT 00:00+02:00 (22:00Z).
        var posStart = ProgressEndpoints.ToUtcStart(posMonday, posTz);
        Assert.Equal(new DateTimeOffset(2026, 10, 25, 21, 0, 0, TimeSpan.Zero), posStart);
        Assert.Equal(TimeSpan.Zero, posStart.Offset);

        // Also validate real system IANA timezone America/Havana when host tzdata has an ambiguous midnight fall-back.
        if (TimeZoneInfo.TryFindSystemTimeZoneById("America/Havana", out var havana))
        {
            var havanaFall = new DateTime(2025, 11, 2, 0, 0, 0, DateTimeKind.Unspecified);
            if (havana.IsAmbiguousTime(havanaFall))
            {
                var start = ProgressEndpoints.ToUtcStart(havanaFall, havana);
                Assert.Equal(new DateTimeOffset(2025, 11, 2, 4, 0, 0, TimeSpan.Zero), start);
                Assert.Equal(TimeSpan.Zero, start.Offset);
            }
        }
    }

    [Fact]
    public void ResolveTimezoneFallsBackToUtcForNullBlankOrInvalidIds()
    {
        Assert.Equal(TimeZoneInfo.Utc, ProgressEndpoints.ResolveTimezone(null));
        Assert.Equal(TimeZoneInfo.Utc, ProgressEndpoints.ResolveTimezone(""));
        Assert.Equal(TimeZoneInfo.Utc, ProgressEndpoints.ResolveTimezone("   "));
        Assert.Equal(TimeZoneInfo.Utc, ProgressEndpoints.ResolveTimezone("Mars/Olympus_Mons"));
        Assert.Equal(TimeZoneInfo.Utc.BaseUtcOffset, ProgressEndpoints.ResolveTimezone("UTC").BaseUtcOffset);
    }
}
