using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Notifications;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed class FcmReminderDispatchTests(PostgresApiFactory factory)
{
    private const string TokenUri = "https://oauth.example.test/token";

    [Fact]
    public async Task Dispatch_SendsDueReminderAndRecordsSuccessfulDelivery()
    {
        var (ownerUid, sessionId) = await SeedDueSessionAsync();
        var handler = new FcmTestHandler();
        var service = CreateService(handler);

        await service.DispatchAsync(CancellationToken.None);

        Assert.Equal(1, handler.MessageCount);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var session = await db.ScheduledSessions.AsNoTracking().SingleAsync(x => x.Id == sessionId);
        Assert.Equal(ownerUid, session.OwnerUid);
        Assert.NotNull(session.ReminderSentAtUtc);
    }

    [Theory]
    [InlineData(15)]
    [InlineData(30)]
    [InlineData(60)]
    public async Task Dispatch_SendsOnceAtTheConfiguredLeadTime(int leadMinutes)
    {
        var start = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds()).AddHours(2);
        var reminderAt = start.AddMinutes(-leadMinutes);
        var clock = new TestClock(reminderAt.AddSeconds(-1));
        var (_, sessionId) = await SeedDueSessionAsync(start, leadMinutes);
        var handler = new FcmTestHandler();
        var service = CreateService(handler, clock);

        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal(0, handler.MessageCount);

        clock.Now = reminderAt;
        await service.DispatchAsync(CancellationToken.None);
        await service.DispatchAsync(CancellationToken.None);

        Assert.Equal(1, handler.MessageCount);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var session = await db.ScheduledSessions.AsNoTracking().SingleAsync(x => x.Id == sessionId);
        Assert.Equal(reminderAt, session.ReminderSentAtUtc);
    }

    [Fact]
    public async Task Dispatch_RechecksCancellationAfterAccessTokenRefreshBeforeSending()
    {
        var (ownerUid, sessionId) = await SeedDueSessionAsync();
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        var handler = new FcmTestHandler(async (request, token) =>
        {
            if (request.RequestUri?.AbsoluteUri == TokenUri)
            {
                using var cancellation = await owner.DeleteAsync($"/api/scheduled-sessions/{sessionId}", token);
                Assert.Equal(HttpStatusCode.OK, cancellation.StatusCode);
            }

            return FcmTestHandler.SuccessResponse(request.RequestUri?.AbsoluteUri == TokenUri);
        });
        var service = CreateService(handler);

        await service.DispatchAsync(CancellationToken.None);

        Assert.Equal(0, handler.MessageCount);
        await using var resultScope = factory.Services.CreateAsyncScope();
        var resultDb = resultScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var session = await resultDb.ScheduledSessions.AsNoTracking().SingleAsync(x => x.Id == sessionId);
        Assert.NotNull(session.CancelledAtUtc);
        Assert.Null(session.ReminderSentAtUtc);
    }

    [Fact]
    public async Task Dispatch_SuppressesTheOldTimeAndSendsAtTheMovedTime()
    {
        var now = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());
        var start = now.AddMinutes(10);
        var movedStart = now.AddHours(2);
        var clock = new TestClock(now);
        var (ownerUid, sessionId) = await SeedDueSessionAsync(start, 15);
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        var moved = false;
        var handler = new FcmTestHandler(async (request, token) =>
        {
            if (!moved && request.RequestUri?.AbsoluteUri == TokenUri)
            {
                moved = true;
                using var move = await owner.PutAsJsonAsync($"/api/scheduled-sessions/{sessionId}", new
                {
                    localStart = movedStart.ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture)
                }, token);
                Assert.Equal(HttpStatusCode.OK, move.StatusCode);
            }
            return FcmTestHandler.SuccessResponse(request.RequestUri?.AbsoluteUri == TokenUri);
        });
        var service = CreateService(handler, clock);

        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal(0, handler.MessageCount);
        clock.Now = movedStart.AddMinutes(-15).AddSeconds(-1);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal(0, handler.MessageCount);
        clock.Now = movedStart.AddMinutes(-15);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal(1, handler.MessageCount);
    }

    [Fact]
    public async Task Dispatch_RemindsOwnerAndAcceptedInviteesOnce_WithTheirOwnPreferences()
    {
        var now = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());
        var start = now.AddHours(2);
        var clock = new TestClock(start.AddMinutes(-60));
        var (ownerUid, sessionId) = await SeedDueSessionAsync(start, leadMinutes: 15);
        var early = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted, leadMinutes: 60);
        var muted = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted, remindersEnabled: false);
        var noLead = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted, leadMinutes: 0);
        var pending = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Pending);
        var declined = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Declined);
        var handler = new FcmTestHandler();
        var service = CreateService(handler, clock);

        await service.DispatchAsync(CancellationToken.None);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal([early], handler.Recipients);

        clock.Now = start.AddMinutes(-15);
        await service.DispatchAsync(CancellationToken.None);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal([early, ownerUid], handler.Recipients);
        Assert.DoesNotContain(handler.Recipients, uid => uid == muted || uid == noLead || uid == pending || uid == declined);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Dispatch_CancellingASharedSessionSuppressesEveryReminder(bool cancelledByInvitee)
    {
        var (ownerUid, sessionId) = await SeedDueSessionAsync();
        var inviteeUid = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted);
        using var client = factory.CreateAuthenticatedClient(cancelledByInvitee ? inviteeUid : ownerUid);
        using var cancellation = await client.DeleteAsync($"/api/joint-workouts/{sessionId}");
        Assert.Equal(HttpStatusCode.OK, cancellation.StatusCode);
        var handler = new FcmTestHandler();

        await CreateService(handler).DispatchAsync(CancellationToken.None);

        Assert.Empty(handler.Recipients);
    }

    [Fact]
    public async Task Dispatch_CancellationBetweenParticipantsStopsTheRemainingReminder()
    {
        var (ownerUid, sessionId) = await SeedDueSessionAsync();
        await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted);
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        var handler = new FcmTestHandler(async (request, token) =>
        {
            var isTokenRequest = request.RequestUri?.AbsoluteUri == TokenUri;
            if (!isTokenRequest)
            {
                using var cancellation = await owner.DeleteAsync($"/api/joint-workouts/{sessionId}", token);
                Assert.Equal(HttpStatusCode.OK, cancellation.StatusCode);
            }
            return FcmTestHandler.SuccessResponse(isTokenRequest);
        });

        await CreateService(handler).DispatchAsync(CancellationToken.None);

        Assert.Single(handler.Recipients);
    }

    [Fact]
    public async Task Dispatch_RemindsInviteesAgainAfterTheOwnerMovesTheSession()
    {
        var now = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());
        var clock = new TestClock(now);
        var (ownerUid, sessionId) = await SeedDueSessionAsync(now.AddMinutes(10), leadMinutes: 0);
        var inviteeUid = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted);
        var handler = new FcmTestHandler();
        var service = CreateService(handler, clock);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal([inviteeUid], handler.Recipients);

        var movedStart = now.AddHours(3);
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var move = await owner.PutAsJsonAsync($"/api/scheduled-sessions/{sessionId}", new
        {
            localStart = movedStart.ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture)
        });
        Assert.Equal(HttpStatusCode.OK, move.StatusCode);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Single(handler.Recipients);

        clock.Now = movedStart.AddMinutes(-30);
        await service.DispatchAsync(CancellationToken.None);
        await service.DispatchAsync(CancellationToken.None);
        Assert.Equal([inviteeUid, inviteeUid], handler.Recipients);
    }

    [Fact]
    public async Task Dispatch_OverlappingInstancesSendEachReminderOnce()
    {
        var (ownerUid, sessionId) = await SeedDueSessionAsync();
        var inviteeUid = await SeedInviteeAsync(sessionId, JointWorkoutInvitationStatus.Accepted);
        var sending = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var finishSending = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var firstHandler = new FcmTestHandler(async (request, token) =>
        {
            var isTokenRequest = request.RequestUri?.AbsoluteUri == TokenUri;
            if (!isTokenRequest)
            {
                sending.TrySetResult();
                await finishSending.Task.WaitAsync(token);
            }
            return FcmTestHandler.SuccessResponse(isTokenRequest);
        });
        var secondHandler = new FcmTestHandler();
        var second = CreateService(secondHandler);

        // The second instance runs while the first has sent a reminder but not recorded it yet.
        var first = CreateService(firstHandler).DispatchAsync(CancellationToken.None);
        try
        {
            await sending.Task.WaitAsync(TimeSpan.FromSeconds(30));
            await second.DispatchAsync(CancellationToken.None);
        }
        finally
        {
            finishSending.TrySetResult();
            await first;
        }

        // The lock is released afterwards, and the second instance sees what was already sent.
        await second.DispatchAsync(CancellationToken.None);
        Assert.Empty(secondHandler.Recipients);
        Assert.Equal(new[] { inviteeUid, ownerUid }.Order(), firstHandler.Recipients.Order());

        var (laterOwnerUid, _) = await SeedDueSessionAsync();
        await second.DispatchAsync(CancellationToken.None);
        Assert.Equal([laterOwnerUid], secondHandler.Recipients);
    }

    private async Task<string> SeedInviteeAsync(
        Guid sessionId, string status, int leadMinutes = 30, bool remindersEnabled = true)
    {
        var uid = $"reminder-invitee-{Guid.NewGuid():N}";
        var now = DateTimeOffset.UtcNow;
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.UserAccounts.Add(new UserAccount
        {
            FirebaseUid = uid,
            Email = $"{uid}@example.test",
            WorkoutRemindersEnabled = remindersEnabled,
            DefaultReminderLeadMinutes = leadMinutes,
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        });
        db.DeviceTokens.Add(new DeviceToken
        {
            Id = Guid.NewGuid(),
            OwnerUid = uid,
            Token = $"{uid}/device",
            Platform = "android",
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        });
        db.JointWorkoutInvitations.Add(new JointWorkoutInvitation
        {
            Id = Guid.NewGuid(),
            ScheduledSessionId = sessionId,
            InviteeUid = uid,
            Status = status,
            CreatedAtUtc = now,
            RespondedAtUtc = status == JointWorkoutInvitationStatus.Pending ? null : now
        });
        await db.SaveChangesAsync();
        return uid;
    }

    private async Task<(string OwnerUid, Guid SessionId)> SeedDueSessionAsync(
        DateTimeOffset? start = null,
        int leadMinutes = 30)
    {
        var ownerUid = $"reminder-test-{Guid.NewGuid():N}";
        var sessionId = Guid.NewGuid();
        var now = DateTimeOffset.UtcNow;

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        db.UserAccounts.Add(new UserAccount
        {
            FirebaseUid = ownerUid,
            Email = $"{ownerUid}@example.test",
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        });
        db.ScheduledSessions.Add(new ScheduledSession
        {
            Id = sessionId,
            OwnerUid = ownerUid,
            StartAtUtc = start ?? now.AddMinutes(10),
            DisplayTimezone = "UTC",
            ReminderLeadMinutes = leadMinutes
        });
        db.DeviceTokens.Add(new DeviceToken
        {
            Id = Guid.NewGuid(),
            OwnerUid = ownerUid,
            Token = $"{ownerUid}/device",
            Platform = "android",
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        });
        await db.SaveChangesAsync();
        return (ownerUid, sessionId);
    }

    private FcmReminderService CreateService(FcmTestHandler handler, TimeProvider? clock = null)
    {
        using var rsa = RSA.Create(2048);
        var credentials = JsonSerializer.Serialize(new
        {
            project_id = "gymtracker-test",
            client_email = "reminders@example.test",
            private_key = rsa.ExportPkcs8PrivateKeyPem(),
            token_uri = TokenUri
        });
        var configuration = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["Fcm:ServiceAccountJson"] = credentials
            })
            .Build();

        return new FcmReminderService(
            factory.Services.GetRequiredService<IServiceScopeFactory>(),
            new FcmTestHttpClientFactory(handler),
            configuration,
            NullLogger<FcmReminderService>.Instance,
            clock ?? TimeProvider.System);
    }

    private sealed class TestClock(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;

        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class FcmTestHttpClientFactory(HttpMessageHandler handler) : IHttpClientFactory
    {
        public HttpClient CreateClient(string name) => new(handler, disposeHandler: false);
    }

    private sealed class FcmTestHandler(
        Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>>? onRequest = null) : HttpMessageHandler
    {
        public int MessageCount { get; private set; }

        /// <summary>Account UIDs in send order; seeded device tokens are "{uid}/device".</summary>
        public List<string> Recipients { get; } = [];

        protected override async Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            if (request.RequestUri?.AbsolutePath.EndsWith("messages:send", StringComparison.Ordinal) == true)
            {
                MessageCount++;
                var body = await request.Content!.ReadFromJsonAsync<JsonElement>(cancellationToken);
                Recipients.Add(body.GetProperty("message").GetProperty("token").GetString()!.Split('/')[0]);
            }

            return onRequest is null
                ? SuccessResponse(request.RequestUri?.AbsoluteUri == TokenUri)
                : await onRequest(request, cancellationToken);
        }

        public static HttpResponseMessage SuccessResponse(bool isTokenRequest) => new(HttpStatusCode.OK)
        {
            Content = new StringContent(isTokenRequest
                ? "{\"access_token\":\"test-access-token\",\"expires_in\":3600}"
                : "{\"name\":\"projects/gymtracker-test/messages/test-message\"}")
        };
    }
}
