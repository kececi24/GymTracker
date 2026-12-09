using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Mvc.Testing;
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
        AssertWeek(recorded.Weeks[0], sessions: 2, volumeKg: 1_650m, bodyweightRepetitions: 19);
        AssertWeek(recorded.Weeks[1], sessions: 1, volumeKg: 480m, bodyweightRepetitions: 10);
        AssertWeek(recorded.Weeks[4], sessions: 1, volumeKg: 150m, bodyweightRepetitions: 5);
        Assert.All(recorded.Weeks.Skip(2).Take(2).Concat(recorded.Weeks.Skip(5)), week =>
            AssertWeek(week, sessions: 0, volumeKg: 0m, bodyweightRepetitions: 0));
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
        AssertMetric(recent, "barbell-bench-press", bestLoadKg: 75m, bestRepetitions: 2,
            weeklyLoads: [75m, null, null, null], weeklyRepetitions: [2, null, null, null]);
        using var invalidWeeks = await owner.GetAsync("/api/progress?weeks=5");
        Assert.Equal(HttpStatusCode.BadRequest, invalidWeeks.StatusCode);

        _ = await CreateWorkoutAsync(owner, new DateTimeOffset(2026, 12, 10, 18, 0, 0, TimeSpan.Zero),
            new FixtureSet("barbell-bench-press", 500, 1_000m));
        var futureExcluded = await GetProgressAsync(owner);
        AssertWeek(futureExcluded.Weeks[7], sessions: 0, volumeKg: 0m, bodyweightRepetitions: 0);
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
        AssertMetric(progress, "barbell-bench-press", bestLoadKg: 60m, bestRepetitions: 4,
            weeklyLoads: [null, null, null, null, null, null, 50m, 60m],
            weeklyRepetitions: [null, null, null, null, null, null, 3, 4]);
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
    private sealed record ProgressPayload(IReadOnlyList<ProgressWeekPayload> Weeks,
        IReadOnlyList<ProgressMetricPayload> Metrics, IReadOnlyList<WorkoutHistory> History);
    private sealed record ProgressWeekPayload(string StartDate, int Sessions, decimal VolumeKg, int BodyweightRepetitions);
    private sealed record ProgressMetricPayload(string Label, string ExerciseId, decimal? BestLoadKg,
        int? BestRepetitions, IReadOnlyList<decimal?> WeeklyBestKg, IReadOnlyList<int?> WeeklyBestRepetitions);
}
