using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Endpoints;
using Xunit;

namespace GymTracker.Api.Tests;

// WBS-11.3: ownership and friendship checks must fail closed on every integrated
// surface. Positive-path coverage lives with each feature's own test class; this
// matrix fills the anonymous and cross-account gaps those suites leave open.
[Collection(PostgresApiCollection.Name)]
public sealed class AuthorizationNegativeMatrixTests(PostgresApiFactory factory)
{
    private const string SessionsPath = "/api/scheduled-sessions";
    private const string ConversationsPath = "/api/coach/conversations";

    [Theory]
    [InlineData("GET", "/api/exercises")]
    [InlineData("GET", "/api/program-templates")]
    [InlineData("GET", "/api/scheduled-sessions?from=2026-01-01T00:00:00Z&to=2026-02-01T00:00:00Z")]
    [InlineData("PUT", "/api/users/wbs113-anonymous/onboarding")]
    [InlineData("GET", "/api/progress")]
    [InlineData("GET", "/api/progress/muscles/current-week")]
    [InlineData("GET", "/api/progress/photos")]
    [InlineData("PUT", "/api/progress/photos/Front/0")]
    [InlineData("DELETE", "/api/progress/photos/Front/0")]
    [InlineData("GET", "/api/coach/conversations/status")]
    [InlineData("GET", "/api/coach/conversations")]
    [InlineData("POST", "/api/coach/conversations")]
    [InlineData("GET", "/api/coach/conversations/00000000-0000-0000-0000-000000000001")]
    [InlineData("POST", "/api/coach/conversations/00000000-0000-0000-0000-000000000001/messages")]
    [InlineData("GET", "/api/devices/reminders/available")]
    public async Task RemainingProtectedRoutes_RejectAnonymousRequests(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        using var response = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task Scheduling_RejectsAnotherOwnersProgramVersion_AndUnknownVersions()
    {
        using var owner = await CreateSchedulingClientAsync("UTC");
        using var other = await CreateSchedulingClientAsync("UTC");
        var program = await CreateProgramAsync(owner);

        using var create = await other.PostAsJsonAsync(SessionsPath, new
        {
            localStart = "2028-03-27T18:30:00",
            programVersionId = program.CurrentVersionId
        });
        Assert.Equal(HttpStatusCode.Forbidden, create.StatusCode);

        var session = await CreateSessionAsync(other);
        using var move = await other.PutAsJsonAsync($"{SessionsPath}/{session}", new
        {
            localStart = "2028-03-28T18:30:00",
            programVersionId = program.CurrentVersionId
        });
        Assert.Equal(HttpStatusCode.Forbidden, move.StatusCode);

        using var unknownCreate = await other.PostAsJsonAsync(SessionsPath, new
        {
            localStart = "2028-03-27T18:30:00",
            programVersionId = Guid.NewGuid()
        });
        Assert.Equal(HttpStatusCode.BadRequest, unknownCreate.StatusCode);
        using var unknownMove = await other.PutAsJsonAsync($"{SessionsPath}/{session}", new
        {
            localStart = "2028-03-28T18:30:00",
            programVersionId = Guid.NewGuid()
        });
        Assert.Equal(HttpStatusCode.BadRequest, unknownMove.StatusCode);

        // The rejected moves left the caller's own session intact.
        var listed = await ListSessionsAsync(other);
        Assert.Contains(listed, item => item.GetProperty("id").GetGuid() == session);
    }

    [Fact]
    public async Task Workouts_CannotClaimAnotherOwnersScheduledSession()
    {
        using var owner = await CreateSchedulingClientAsync("UTC");
        using var other = await CreateSchedulingClientAsync("UTC");
        var foreignSession = await CreateSessionAsync(owner);

        using var create = await other.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            scheduledSessionId = foreignSession,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80 } }
        });
        Assert.Equal(HttpStatusCode.Forbidden, create.StatusCode);

        using var own = await other.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80 } }
        });
        Assert.Equal(HttpStatusCode.Created, own.StatusCode);
        var workout = await own.Content.ReadFromJsonAsync<WorkoutHistory>();
        Assert.NotNull(workout);

        using var update = await other.PutAsJsonAsync($"/api/workouts/{workout.Id}", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = DateTimeOffset.UtcNow,
            scheduledSessionId = foreignSession,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 5, loadKg = 80 } }
        });
        Assert.Equal(HttpStatusCode.Forbidden, update.StatusCode);

        // The rejected writes left the owner's session uncompleted.
        var ownerSessions = await ListSessionsAsync(owner);
        var session = ownerSessions.Single(item => item.GetProperty("id").GetGuid() == foreignSession);
        Assert.Equal(System.Text.Json.JsonValueKind.Null,
            session.GetProperty("completedWorkoutId").ValueKind);
    }

    [Fact]
    public async Task CoachConversations_AreInvisibleToAnotherAccount()
    {
        using var owner = factory.CreateAuthenticatedClient($"coach-owner-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"coach-other-{Guid.NewGuid():N}");
        using (var ownerSession = await owner.PostAsync("/api/auth/session", null))
        {
            Assert.Equal(HttpStatusCode.OK, ownerSession.StatusCode);
        }
        using (var otherSession = await other.PostAsync("/api/auth/session", null))
        {
            Assert.Equal(HttpStatusCode.OK, otherSession.StatusCode);
        }
        using var created = await owner.PostAsync(ConversationsPath, null);
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var location = created.Headers.Location?.OriginalString;
        Assert.False(string.IsNullOrWhiteSpace(location));

        using var foreignRead = await other.GetAsync(location);
        Assert.Equal(HttpStatusCode.NotFound, foreignRead.StatusCode);

        var otherList = await other.GetFromJsonAsync<List<System.Text.Json.JsonElement>>(ConversationsPath);
        Assert.Empty(otherList!);

        using var foreignSend = await other.PostAsJsonAsync($"{location}/messages",
            new { text = "Read another user's conversation" });
        Assert.Equal(HttpStatusCode.NotFound, foreignSend.StatusCode);

        using var ownerRead = await owner.GetAsync(location);
        Assert.Equal(HttpStatusCode.OK, ownerRead.StatusCode);
    }

    [Fact]
    public async Task TransformationPhotos_CannotBeDeletedByAnotherAccount()
    {
        using var owner = factory.CreateAuthenticatedClient($"photo-owner-{Guid.NewGuid():N}");
        using var other = factory.CreateAuthenticatedClient($"photo-other-{Guid.NewGuid():N}");
        var input = new PhotoInput(DateTimeOffset.UtcNow, 80, 20, 50, null);
        using var saved = await owner.PutAsJsonAsync("/api/progress/photos/Front/0", input);
        Assert.Equal(HttpStatusCode.OK, saved.StatusCode);

        using var foreignDelete = await other.DeleteAsync("/api/progress/photos/Front/0");
        Assert.Equal(HttpStatusCode.NotFound, foreignDelete.StatusCode);

        var ownerPhotos = await owner.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos");
        Assert.Single(ownerPhotos!);

        // The stranger may create their own Front/0 record, but it stays separate.
        using var foreignSave = await other.PutAsJsonAsync("/api/progress/photos/Front/0", input with
        {
            WeightKg = 90
        });
        Assert.Equal(HttpStatusCode.OK, foreignSave.StatusCode);
        ownerPhotos = await owner.GetFromJsonAsync<List<PhotoResponse>>("/api/progress/photos");
        Assert.Equal(80, Assert.Single(ownerPhotos!).WeightKg);
    }

    [Fact]
    public async Task ArchivedProgram_HidesOwnerCrudButKeepsVersionHistory()
    {
        using var owner = factory.CreateAuthenticatedClient($"archive-owner-{Guid.NewGuid():N}");
        var program = await CreateProgramAsync(owner);

        using var archived = await owner.DeleteAsync($"/api/programs/{program.Id}");
        Assert.Equal(HttpStatusCode.NoContent, archived.StatusCode);

        using var detail = await owner.GetAsync($"/api/programs/{program.Id}");
        Assert.Equal(HttpStatusCode.NotFound, detail.StatusCode);
        using var update = await owner.PutAsJsonAsync($"/api/programs/{program.Id}",
            new UpsertProgramRequest("Renamed", null, null,
                [new ProgramExerciseInput("barbell-back-squat", 3, 10, 40m, 90)]));
        Assert.Equal(HttpStatusCode.NotFound, update.StatusCode);
        using var secondArchive = await owner.DeleteAsync($"/api/programs/{program.Id}");
        Assert.Equal(HttpStatusCode.NotFound, secondArchive.StatusCode);

        using var byNumber = await owner.GetAsync($"/api/programs/{program.Id}/versions/1");
        Assert.Equal(HttpStatusCode.OK, byNumber.StatusCode);
        using var byId = await owner.GetAsync($"/api/program-versions/{program.CurrentVersionId}");
        Assert.Equal(HttpStatusCode.OK, byId.StatusCode);
    }

    [Fact]
    public async Task JointInvitation_ForMissingSessionReturnsNotFound()
    {
        using var client = await CreateSchedulingClientAsync("UTC");

        using var response = await client.PostAsJsonAsync(
            $"{SessionsPath}/{Guid.NewGuid()}/invitations",
            new { inviteeUid = $"missing-invitee-{Guid.NewGuid():N}" });

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }

    [Fact]
    public async Task ScheduledSessionList_ReturnsOnlyTheCallersRange()
    {
        using var owner = await CreateSchedulingClientAsync("UTC");
        using var other = await CreateSchedulingClientAsync("UTC");
        var ownerSession = await CreateSessionAsync(owner);

        var ownerList = await ListSessionsAsync(owner);
        Assert.Contains(ownerList, item => item.GetProperty("id").GetGuid() == ownerSession);

        var otherList = await ListSessionsAsync(other);
        Assert.DoesNotContain(otherList, item => item.GetProperty("id").GetGuid() == ownerSession);
        Assert.Empty(otherList);

        using var invalidRange = await other.GetAsync(
            $"{SessionsPath}?from=2028-03-28T00:00:00Z&to=2028-03-27T00:00:00Z");
        Assert.Equal(HttpStatusCode.BadRequest, invalidRange.StatusCode);
    }

    private async Task<HttpClient> CreateSchedulingClientAsync(string timezone)
    {
        var uid = $"authz-schedule-{Guid.NewGuid():N}";
        var client = factory.CreateAuthenticatedClient(uid);
        try
        {
            using var response = await client.PutAsJsonAsync($"/api/users/{uid}/profile",
                new UpdateProfileRequest("Authorization Tester", null, null, null, null, null, null, timezone));
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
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
            new UpsertProgramRequest("Authorization Program", null, "full-body-foundation", null));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var program = await response.Content.ReadFromJsonAsync<ProgramDetailResponse>();
        Assert.NotNull(program);
        return program;
    }

    private static async Task<Guid> CreateSessionAsync(HttpClient client)
    {
        using var response = await client.PostAsJsonAsync(SessionsPath,
            new { localStart = "2028-03-27T18:30:00" });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var session = await response.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
        return session.GetProperty("id").GetGuid();
    }

    private static async Task<List<System.Text.Json.JsonElement>> ListSessionsAsync(HttpClient client)
    {
        var items = await client.GetFromJsonAsync<List<System.Text.Json.JsonElement>>(
            $"{SessionsPath}?from=2028-03-27T00:00:00Z&to=2028-03-29T00:00:00Z");
        Assert.NotNull(items);
        return items;
    }
}
