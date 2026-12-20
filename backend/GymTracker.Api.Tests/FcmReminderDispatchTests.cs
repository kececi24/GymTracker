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
            Token = $"reminder-token-{Guid.NewGuid():N}",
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

        protected override async Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request,
            CancellationToken cancellationToken)
        {
            if (request.RequestUri?.AbsolutePath.EndsWith("messages:send", StringComparison.Ordinal) == true)
            {
                MessageCount++;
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
