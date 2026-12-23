using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class SchedulingEndpointsTests(PostgresApiFactory factory)
{
    // WBS-4.2 contract: POST creates, PUT moves, and DELETE marks the session cancelled.
    // Write requests use a local wall-clock time without an offset. The owner's profile
    // supplies the display timezone. Responses expose both the UTC instant and local time.
    private const string SessionsPath = "/api/scheduled-sessions";
    private const string ValidLocalStart = "2028-03-27T18:30:00";

    [Theory]
    [InlineData("POST", SessionsPath)]
    [InlineData("PUT", SessionsPath + "/00000000-0000-0000-0000-000000000001")]
    [InlineData("DELETE", SessionsPath + "/00000000-0000-0000-0000-000000000001")]
    public async Task SchedulingRoutes_RequireAuthentication(string method, string path)
    {
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(new HttpMethod(method), path);
        if (method != "DELETE")
        {
            request.Content = JsonContent.Create(new { localStart = ValidLocalStart });
        }

        using var response = await client.SendAsync(request);

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Theory]
    [InlineData("UTC", "2028-03-27T18:30:00", "2028-03-27T18:30:00Z")]
    [InlineData("Europe/Istanbul", "2028-03-27T00:30:00", "2028-03-26T21:30:00Z")]
    [InlineData("Europe/Berlin", "2028-03-25T18:30:00", "2028-03-25T17:30:00Z")]
    [InlineData("Europe/Berlin", "2028-03-27T18:30:00", "2028-03-27T16:30:00Z")]
    public async Task Create_ConvertsLocalStartToUtcUsingOwnersDisplayTimezone(
        string timezone, string localStart, string expectedUtc)
    {
        using var client = await CreateClientWithTimezoneAsync(timezone);

        var session = await CreateSessionAsync(client, localStart);

        AssertStart(session, timezone, localStart, expectedUtc);
        Assert.Null(session.CancelledAtUtc);
    }

    [Fact]
    public async Task Move_RecomputesUtcAcrossDaylightSaving_AndCancelReturnsSavedSession()
    {
        using var client = await CreateClientWithTimezoneAsync("Europe/Berlin");
        var created = await CreateSessionAsync(client, "2028-03-25T18:30:00");
        AssertStart(created, "Europe/Berlin", "2028-03-25T18:30:00", "2028-03-25T17:30:00Z");
        var path = $"{SessionsPath}/{created.Id}";

        using var move = await client.PutAsJsonAsync(path, new { localStart = ValidLocalStart });
        var moved = await ReadSessionAsync(move, HttpStatusCode.OK);
        Assert.Equal(created.Id, moved.Id);
        AssertStart(moved, "Europe/Berlin", ValidLocalStart, "2028-03-27T16:30:00Z");
        Assert.Null(moved.CancelledAtUtc);

        using var cancel = await client.DeleteAsync(path);
        var cancelled = await ReadSessionAsync(cancel, HttpStatusCode.OK);
        Assert.Equal(moved.Id, cancelled.Id);
        AssertStart(cancelled, "Europe/Berlin", ValidLocalStart, "2028-03-27T16:30:00Z");
        Assert.NotNull(cancelled.CancelledAtUtc);
        Assert.Equal(TimeSpan.Zero, cancelled.CancelledAtUtc.Value.Offset);

        using var moveCancelled = await client.PutAsJsonAsync(path, new { localStart = "2028-03-28T18:30:00" });
        Assert.Equal(HttpStatusCode.Conflict, moveCancelled.StatusCode);

        using var cancelAgain = await client.DeleteAsync(path);
        var stillCancelled = await ReadSessionAsync(cancelAgain, HttpStatusCode.OK);
        Assert.Equal(cancelled, stillCancelled);
    }

    [Theory]
    [InlineData("2028-02-30T18:30:00")]
    [InlineData("2028-03-27T18:30:00+02:00")]
    [InlineData("")]
    public async Task InvalidLocalStart_IsRejectedOnCreateAndMove_AndKeepsOriginalStart(string localStart)
    {
        using var client = await CreateClientWithTimezoneAsync("Europe/Berlin");
        var created = await CreateSessionAsync(client, ValidLocalStart);
        var path = $"{SessionsPath}/{created.Id}";

        using var invalidCreate = await client.PostAsJsonAsync(SessionsPath, new { localStart });
        Assert.Equal(HttpStatusCode.BadRequest, invalidCreate.StatusCode);
        using var invalidMove = await client.PutAsJsonAsync(path, new { localStart });
        Assert.Equal(HttpStatusCode.BadRequest, invalidMove.StatusCode);

        using var cancel = await client.DeleteAsync(path);
        var cancelled = await ReadSessionAsync(cancel, HttpStatusCode.OK);
        AssertStart(cancelled, "Europe/Berlin", ValidLocalStart, "2028-03-27T16:30:00Z");
    }

    [Fact]
    public async Task Create_RejectsUnrecognizedDisplayTimezone()
    {
        // Seed a legacy/corrupted unrecognized timezone directly in PostgreSQL to verify
        // SchedulingEndpoints defense-in-depth even when profile validation rejects invalid timezones.
        var uid = $"schedule-badtz-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);
        using var init = await client.PostAsync("/api/auth/session", null);
        Assert.Equal(HttpStatusCode.OK, init.StatusCode);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            await db.UserAccounts
                .Where(u => u.FirebaseUid == uid)
                .ExecuteUpdateAsync(s => s.SetProperty(u => u.DisplayTimezone, "Invalid/Timezone"));
        }

        using var response = await client.PostAsJsonAsync(SessionsPath, new { localStart = ValidLocalStart });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task NonOwnerCannotMoveOrCancelSession()
    {
        using var owner = await CreateClientWithTimezoneAsync("Europe/Istanbul");
        using var other = await CreateClientWithTimezoneAsync("UTC");
        var created = await CreateSessionAsync(owner, ValidLocalStart);
        var path = $"{SessionsPath}/{created.Id}";

        using var move = await other.PutAsJsonAsync(path, new { localStart = "2028-03-28T18:30:00" });
        Assert.Equal(HttpStatusCode.Forbidden, move.StatusCode);
        using var cancel = await other.DeleteAsync(path);
        Assert.Equal(HttpStatusCode.Forbidden, cancel.StatusCode);

        using var ownerCancel = await owner.DeleteAsync(path);
        var cancelled = await ReadSessionAsync(ownerCancel, HttpStatusCode.OK);
        Assert.Equal(created.Id, cancelled.Id);
        AssertStart(cancelled, "Europe/Istanbul", ValidLocalStart, "2028-03-27T15:30:00Z");
    }

    [Fact]
    public async Task MissingSession_ReturnsNotFoundOnMoveAndCancel()
    {
        using var client = await CreateClientWithTimezoneAsync("UTC");
        var path = $"{SessionsPath}/{Guid.NewGuid()}";

        using var move = await client.PutAsJsonAsync(path, new { localStart = ValidLocalStart });
        await AssertSessionNotFoundAsync(move);
        using var cancel = await client.DeleteAsync(path);
        await AssertSessionNotFoundAsync(cancel);
    }

    [Fact]
    public async Task CalendarReprojectsSavedSessionAndShowsOwnedUnplannedWorkout()
    {
        var uid = $"schedule-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);
        using var stranger = factory.CreateAuthenticatedClient($"schedule-{Guid.NewGuid():N}");
        var profileUrl = $"/api/users/{uid}/profile";
        using var istanbul = await client.PutAsJsonAsync(profileUrl,
            new UpdateProfileRequest("Schedule Tester", null, null, null, null, null, null, "Europe/Istanbul"));
        Assert.Equal(HttpStatusCode.OK, istanbul.StatusCode);
        var january = new DateTime(DateTime.UtcNow.Year + 1, 1, 8);
        var date = january.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        var created = await CreateSessionAsync(client, $"{date}T18:00:00");
        AssertStart(created, "Europe/Istanbul", $"{date}T18:00:00", $"{date}T15:00:00Z");

        using var london = await client.PutAsJsonAsync(profileUrl,
            new UpdateProfileRequest("Schedule Tester", null, null, null, null, null, null, "Europe/London"));
        Assert.Equal(HttpStatusCode.OK, london.StatusCode);
        var nextDay = january.AddDays(1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        var url = $"/api/plan/calendar?fromDate={date}&toDate={nextDay}";
        var calendar = await client.GetFromJsonAsync<PlanCalendarResponse>(url);
        Assert.NotNull(calendar);
        var listed = Assert.Single(calendar.Sessions);
        Assert.Equal("Europe/London", calendar.DisplayTimezone);
        Assert.Equal(created.Id, listed.Id);
        Assert.Equal(january.AddHours(15), listed.LocalStart);
        Assert.Equal(created.StartAtUtc, listed.StartAtUtc);
        Assert.Empty((await stranger.GetFromJsonAsync<PlanCalendarResponse>(url))!.Sessions);

        var performedAt = DateTimeOffset.UtcNow.AddDays(-1);
        using var logged = await client.PostAsJsonAsync("/api/workouts", new
        {
            operationId = Guid.NewGuid(),
            performedAtUtc = performedAt,
            sets = new[] { new { exerciseId = "barbell-bench-press", repetitions = 8, loadKg = 40 } }
        });
        Assert.Equal(HttpStatusCode.Created, logged.StatusCode);
        var workout = await logged.Content.ReadFromJsonAsync<WorkoutResponse>();
        var localDate = TimeZoneInfo.ConvertTimeBySystemTimeZoneId(performedAt, "Europe/London").Date;
        var historyUrl = $"/api/plan/calendar?fromDate={localDate:yyyy-MM-dd}&toDate={localDate.AddDays(1):yyyy-MM-dd}";
        var history = await client.GetFromJsonAsync<PlanCalendarResponse>(historyUrl);
        Assert.Equal(workout!.Id, Assert.Single(history!.Workouts).Id);
        Assert.Empty((await stranger.GetFromJsonAsync<PlanCalendarResponse>(historyUrl))!.Workouts);
    }

    [Fact]
    public async Task PastWritesAreRejectedAndAFutureMoveRearmsTheSavedReminder()
    {
        using var client = await CreateClientWithTimezoneAsync("UTC");
        var future = DateTimeOffset.UtcNow.AddDays(1);
        var created = await CreateSessionAsync(client, future.ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture));
        var past = DateTimeOffset.UtcNow.AddMinutes(-1).ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture);
        using var pastCreate = await client.PostAsJsonAsync(SessionsPath, new { localStart = past });
        Assert.Equal(HttpStatusCode.BadRequest, pastCreate.StatusCode);
        var path = $"{SessionsPath}/{created.Id}";
        using var pastMove = await client.PutAsJsonAsync(path, new { localStart = past });
        Assert.Equal(HttpStatusCode.BadRequest, pastMove.StatusCode);

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var session = await db.ScheduledSessions.SingleAsync(s => s.Id == created.Id);
        Assert.Equal(created.StartAtUtc, session.StartAtUtc);
        session.ReminderLeadMinutes = 15;
        session.ReminderSentAtUtc = DateTimeOffset.UtcNow;
        await db.SaveChangesAsync();
        using var moved = await client.PutAsJsonAsync(path, new
        {
            localStart = future.AddDays(1).ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture)
        });
        Assert.Equal(HttpStatusCode.OK, moved.StatusCode);
        await db.Entry(session).ReloadAsync();
        Assert.Equal(15, session.ReminderLeadMinutes);
        Assert.Null(session.ReminderSentAtUtc);
    }

    private async Task<HttpClient> CreateClientWithTimezoneAsync(string timezone)
    {
        var uid = $"schedule-{Guid.NewGuid():N}";
        var client = factory.CreateAuthenticatedClient(uid);
        try
        {
            using var response = await client.PutAsJsonAsync($"/api/users/{uid}/profile",
                new UpdateProfileRequest("Schedule Tester", null, null, null, null, null, null, timezone));
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            return client;
        }
        catch
        {
            client.Dispose();
            throw;
        }
    }

    private static async Task<SessionResponse> CreateSessionAsync(HttpClient client, string localStart)
    {
        using var response = await client.PostAsJsonAsync(SessionsPath, new { localStart });
        var session = await ReadSessionAsync(response, HttpStatusCode.Created);
        Assert.NotEqual(Guid.Empty, session.Id);
        Assert.Equal($"{SessionsPath}/{session.Id}", response.Headers.Location?.OriginalString);
        return session;
    }

    private static async Task<SessionResponse> ReadSessionAsync(HttpResponseMessage response, HttpStatusCode status)
    {
        Assert.Equal(status, response.StatusCode);
        var session = await response.Content.ReadFromJsonAsync<SessionResponse>();
        Assert.NotNull(session);
        return session;
    }

    private static async Task AssertSessionNotFoundAsync(HttpResponseMessage response)
    {
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("application/json", response.Content.Headers.ContentType?.MediaType);
        var error = await response.Content.ReadFromJsonAsync<ApiErrorResponse>();
        Assert.False(string.IsNullOrWhiteSpace(error?.Error));
    }

    private static void AssertStart(SessionResponse session, string timezone, string localStart, string utcStart)
    {
        Assert.Equal(timezone, session.DisplayTimezone);
        Assert.Equal(DateTime.ParseExact(localStart, "yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture), session.LocalStart);
        Assert.Equal(DateTimeKind.Unspecified, session.LocalStart.Kind);
        Assert.Equal(DateTimeOffset.Parse(utcStart, CultureInfo.InvariantCulture), session.StartAtUtc);
        Assert.Equal(TimeSpan.Zero, session.StartAtUtc.Offset);
    }

    private sealed record SessionResponse(
        Guid Id, DateTime LocalStart, DateTimeOffset StartAtUtc, string DisplayTimezone, DateTimeOffset? CancelledAtUtc);
}
