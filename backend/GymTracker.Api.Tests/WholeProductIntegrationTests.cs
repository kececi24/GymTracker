using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

// WBS-11.4: one two-account journey that crosses scheduling, logging, progress,
// private sharing, revocation, unfriending and recalculation. Per-feature suites
// cover each endpoint in isolation; this test proves the seams between them.
[Collection(PostgresApiCollection.Name)]
public sealed class WholeProductIntegrationTests(PostgresApiFactory factory)
{
    [Fact]
    public async Task ScheduleLogShareRevokeAndRecalculateAcrossFeatures()
    {
        var ownerUid = NewUid("owner");
        var friendUid = NewUid("friend");
        var strangerUid = NewUid("stranger");
        using var owner = await AccountAsync(ownerUid, "Integration Owner", "UTC");
        using var friend = await AccountAsync(friendUid, "Integration Friend", "UTC");
        using var stranger = await AccountAsync(strangerUid, "Integration Stranger", "UTC");
        var program = await CreateProgramAsync(owner);
        var performedAtUtc = DateTimeOffset.UtcNow.AddMinutes(-5);

        // 1. Schedule a session from the owner's program.
        var sessionId = await ScheduleAsync(owner, performedAtUtc.AddMinutes(-30), program.CurrentVersionId);
        Assert.Contains(await SessionsAsync(owner, performedAtUtc),
            item => item.GetProperty("id").GetGuid() == sessionId);

        // 2. Log a workout linked to that session.
        var workout = await CreateWorkoutAsync(owner, performedAtUtc, program.CurrentVersionId, sessionId,
            new object[]
            {
                new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80m },
                new { exerciseId = "barbell-back-squat", repetitions = 8, loadKg = 50m }
            });
        var completedSession = (await SessionsAsync(owner, performedAtUtc))
            .Single(item => item.GetProperty("id").GetGuid() == sessionId);
        Assert.Equal(workout.Id, completedSession.GetProperty("completedWorkoutId").GetGuid());

        // 3. Progress recalculates from the logged sets, and stays private.
        var progress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(progress);
        Assert.Equal(workout.Id, Assert.Single(progress.History).Id);
        Assert.Contains(progress.Weeks, week => week.VolumeKg == 800m && week.Sessions == 1);
        Assert.Equal(2, progress.Muscles.Single(item => item.Label == "Chest").Sets +
            progress.Muscles.Single(item => item.Label == "Legs").Sets);
        Assert.Empty((await stranger.GetFromJsonAsync<ProgressResponse>("/api/progress"))!.History);

        // 4. Accept a friendship explicitly, enable sharing and share the summary.
        await ConnectAsync(owner, friend, friendUid);
        await SetPreferencesAsync(owner, ownerUid, new { allowWorkoutSharing = true });
        var sharesPath = $"/api/workouts/{workout.Id}/shares";
        var share = await ShareAsync(owner, sharesPath, friendUid);
        var shareId = share.GetProperty("id").GetGuid();

        var received = await friend.GetFromJsonAsync<ReceivedWorkoutResponse>($"/api/shared-workouts/{shareId}");
        Assert.NotNull(received);
        Assert.Equal(("Integration Owner", 2, 2, 13),
            (received.OwnerName, received.ExerciseCount, received.SetCount, received.TotalRepetitions));
        Assert.Equal(shareId,
            Assert.Single((await friend.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!).Id);
        using (var strangerRead = await stranger.GetAsync($"/api/shared-workouts/{shareId}"))
        {
            Assert.Equal(HttpStatusCode.NotFound, strangerRead.StatusCode);
        }
        Assert.Empty((await stranger.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);

        // 5. Revocation removes access immediately.
        using (var revoke = await owner.DeleteAsync($"{sharesPath}/{shareId}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, revoke.StatusCode);
        }
        using (var afterRevoke = await friend.GetAsync($"/api/shared-workouts/{shareId}"))
        {
            Assert.Equal(HttpStatusCode.NotFound, afterRevoke.StatusCode);
        }
        Assert.Empty((await friend.GetFromJsonAsync<List<ReceivedWorkoutResponse>>("/api/shared-workouts"))!);

        // 6. Editing the workout recalculates progress; deleting it clears history and the link.
        var updated = await owner.PutAsJsonAsync($"/api/workouts/{workout.Id}", new UpsertWorkoutRequest(
            performedAtUtc, program.CurrentVersionId,
            [new("barbell-bench-press", 5, 100m)], Guid.NewGuid()));
        Assert.Equal(HttpStatusCode.OK, updated.StatusCode);
        progress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(progress);
        Assert.Contains(progress.Weeks, week => week.VolumeKg == 500m && week.Sessions == 1);

        using (var deleted = await owner.DeleteAsync($"/api/workouts/{workout.Id}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        }
        progress = await owner.GetFromJsonAsync<ProgressResponse>("/api/progress");
        Assert.NotNull(progress);
        Assert.Empty(progress.History);
        var afterDelete = (await SessionsAsync(owner, performedAtUtc))
            .Single(item => item.GetProperty("id").GetGuid() == sessionId);
        Assert.Equal(JsonValueKind.Null, afterDelete.GetProperty("completedWorkoutId").ValueKind);

        // 7. Unfriending removes the remaining friendship state without touching history.
        var pending = await owner.GetFromJsonAsync<List<FriendConnectionResponse>>("/api/friends");
        Assert.NotNull(pending);
        using (var unfriend = await owner.DeleteAsync($"/api/friends/{pending.Single().Id}"))
        {
            Assert.Equal(HttpStatusCode.NoContent, unfriend.StatusCode);
        }
        Assert.Empty((await owner.GetFromJsonAsync<List<FriendConnectionResponse>>("/api/friends"))!);
        Assert.Empty((await friend.GetFromJsonAsync<List<FriendConnectionResponse>>("/api/friends"))!);
    }

    private static string NewUid(string role) => $"integration-{role}-{Guid.NewGuid():N}";

    private async Task<HttpClient> AccountAsync(string uid, string displayName, string timezone)
    {
        var client = factory.CreateAuthenticatedClient(uid);
        try
        {
            using var session = await client.PostAsync("/api/auth/session", null);
            Assert.Equal(HttpStatusCode.OK, session.StatusCode);
            using var profile = await client.PutAsJsonAsync($"/api/users/{uid}/profile",
                new UpdateProfileRequest(displayName, null, null, null, null, null, null, timezone));
            Assert.Equal(HttpStatusCode.OK, profile.StatusCode);
            return client;
        }
        catch
        {
            client.Dispose();
            throw;
        }
    }

    private static async Task<ProgramDetailResponse> CreateProgramAsync(HttpClient client)
    {
        using var response = await client.PostAsJsonAsync("/api/programs",
            new UpsertProgramRequest("Integration Program", null, "full-body-foundation", null));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var program = await response.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(program);
        return program;
    }

    private static async Task<Guid> ScheduleAsync(HttpClient client, DateTimeOffset localStart, Guid programVersionId)
    {
        using var response = await client.PostAsJsonAsync("/api/scheduled-sessions", new
        {
            localStart = localStart.UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss"),
            programVersionId
        });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var session = await response.Content.ReadFromJsonAsync<JsonElement>();
        return session.GetProperty("id").GetGuid();
    }

    private static async Task<WorkoutResponse> CreateWorkoutAsync(
        HttpClient client, DateTimeOffset performedAtUtc, Guid programVersionId, Guid sessionId, object[] sets)
    {
        using var response = await client.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc,
            programVersionId,
            scheduledSessionId = sessionId,
            sets
        });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var workout = await response.Content.ReadFromJsonAsync<WorkoutResponse>();
        Assert.NotNull(workout);
        return workout;
    }

    private static async Task<List<JsonElement>> SessionsAsync(HttpClient client, DateTimeOffset around)
    {
        var from = around.AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ");
        var to = around.AddDays(1).ToString("yyyy-MM-ddTHH:mm:ssZ");
        var items = await client.GetFromJsonAsync<List<JsonElement>>(
            $"/api/scheduled-sessions?from={from}&to={to}");
        Assert.NotNull(items);
        return items;
    }

    private static async Task ConnectAsync(HttpClient owner, HttpClient recipient, string recipientUid)
    {
        // Incoming requests became opt-in with the point-of-use privacy change:
        // the recipient must allow requests before a request can be delivered.
        await SetPreferencesAsync(recipient, recipientUid, new { allowFriendRequests = true });
        using (var request = await owner.PostAsJsonAsync("/api/friend-requests", new { friendCode = recipientUid }))
        {
            Assert.Equal(HttpStatusCode.OK, request.StatusCode);
        }
        var incoming = Assert.Single(
            (await recipient.GetFromJsonAsync<List<FriendConnectionResponse>>("/api/friends"))!,
            item => item.Status == "incoming");
        using var accepted = await recipient.PutAsJsonAsync(
            $"/api/friend-requests/{incoming.Id}/response", new { accept = true });
        Assert.Equal(HttpStatusCode.NoContent, accepted.StatusCode);
    }

    private static async Task SetPreferencesAsync(HttpClient client, string uid, object preferences)
    {
        using var response = await client.PutAsJsonAsync($"/api/users/{uid}/preferences", preferences);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    private static async Task<JsonElement> ShareAsync(HttpClient client, string path, string recipientUid)
    {
        using var response = await client.PostAsJsonAsync(path, new { recipientUid });
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }
}
