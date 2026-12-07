using System.Net;
using System.Net.Http.Json;
using GymTracker.Api.Data;
using GymTracker.Api.Notifications;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace GymTracker.Api.Tests;

public sealed class DeviceTokenLifecycleUnitTests
{
    [Fact]
    public void ModelSnapshotHasNoPendingModelChanges()
    {
        var options = new DbContextOptionsBuilder<GymTrackerDbContext>()
            .UseNpgsql("Host=localhost;Database=gymtracker;Username=gymtracker;Password=unused")
            .Options;
        using var db = new GymTrackerDbContext(options);

        Assert.False(db.Database.HasPendingModelChanges());
    }

    [Theory]
    [InlineData(HttpStatusCode.NotFound, "{\"error\":{\"status\":\"NOT_FOUND\"}}", true)]
    [InlineData(
        HttpStatusCode.BadRequest,
        "{\"error\":{\"status\":\"INVALID_ARGUMENT\",\"details\":[{\"errorCode\":\"UNREGISTERED\"}]}}",
        true)]
    [InlineData(
        HttpStatusCode.BadRequest,
        "{\"error\":{\"status\":\"INVALID_ARGUMENT\",\"message\":\"The registration token is not a valid FCM registration token\"}}",
        true)]
    [InlineData(HttpStatusCode.BadRequest, "", false)]
    [InlineData(HttpStatusCode.TooManyRequests, "{\"error\":{\"status\":\"RESOURCE_EXHAUSTED\"}}", false)]
    [InlineData(HttpStatusCode.InternalServerError, "{\"error\":{\"status\":\"INTERNAL\"}}", false)]
    [InlineData(HttpStatusCode.ServiceUnavailable, "{\"error\":{\"status\":\"UNAVAILABLE\"}}", false)]
    [InlineData(HttpStatusCode.Unauthorized, "{\"error\":{\"status\":\"UNAUTHENTICATED\"}}", false)]
    public void PermanentTokenFailureClassificationMatchesFcmSemantics(
        HttpStatusCode statusCode,
        string body,
        bool expectedPermanent)
    {
        Assert.Equal(expectedPermanent, FcmReminderService.IsPermanentTokenFailure(statusCode, body));
    }
}

[Collection(PostgresApiCollection.Name)]
public sealed class DeviceTokenEndpointsTests(PostgresApiFactory factory)
{
    [Fact]
    public async Task DeviceEndpointsRequireAuthentication()
    {
        using var anonymous = factory.CreateClient();
        var deviceId = Guid.NewGuid();

        using var put = await anonymous.PutAsJsonAsync($"/api/devices/{deviceId}", new { token = "fcm-token" });
        Assert.Equal(HttpStatusCode.Unauthorized, put.StatusCode);

        using var delete = await anonymous.DeleteAsync($"/api/devices/{deviceId}");
        Assert.Equal(HttpStatusCode.Unauthorized, delete.StatusCode);
    }

    [Fact]
    public async Task DeviceRegistrationHandlesUpsertRotationReinstallAccountSwitchAndIsolatedDelete()
    {
        var ownerUid = $"device-owner-{Guid.NewGuid():N}";
        var otherUid = $"device-other-{Guid.NewGuid():N}";
        using var owner = factory.CreateAuthenticatedClient(ownerUid);
        using var other = factory.CreateAuthenticatedClient(otherUid);

        var deviceId = Guid.NewGuid();
        var initialToken = $"token-initial-{Guid.NewGuid():N}";
        var rotatedToken = $"token-rotated-{Guid.NewGuid():N}";

        // 1. Register new device for brand-new user (ensures user_accounts row exists).
        using var firstPut = await owner.PutAsJsonAsync(
            $"/api/devices/{deviceId}",
            new { token = initialToken, platform = "android" });
        Assert.Equal(HttpStatusCode.NoContent, firstPut.StatusCode);

        // 2. Rotate token on the same deviceId -> updates single row in place.
        using var rotatePut = await owner.PutAsJsonAsync(
            $"/api/devices/{deviceId}",
            new { token = rotatedToken, platform = "android" });
        Assert.Equal(HttpStatusCode.NoContent, rotatePut.StatusCode);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            var rows = await db.DeviceTokens.AsNoTracking()
                .Where(x => x.OwnerUid == ownerUid)
                .ToListAsync();
            var saved = Assert.Single(rows);
            Assert.Equal(deviceId, saved.Id);
            Assert.Equal(rotatedToken, saved.Token);
            Assert.Equal("android", saved.Platform);
        }

        // 3. Another user cannot delete owner's device.
        using var unauthorizedDelete = await other.DeleteAsync($"/api/devices/{deviceId}");
        Assert.Equal(HttpStatusCode.NoContent, unauthorizedDelete.StatusCode);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.True(await db.DeviceTokens.AsNoTracking().AnyAsync(x => x.Id == deviceId && x.OwnerUid == ownerUid));
        }

        // 4. Reinstall / new deviceId with the same FCM token replaces the old row cleanly.
        var reinstalledDeviceId = Guid.NewGuid();
        using var reinstallPut = await other.PutAsJsonAsync(
            $"/api/devices/{reinstalledDeviceId}",
            new { token = rotatedToken, platform = "ios" });
        Assert.Equal(HttpStatusCode.NoContent, reinstallPut.StatusCode);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.False(await db.DeviceTokens.AsNoTracking().AnyAsync(x => x.Id == deviceId));
            var reassigned = await db.DeviceTokens.AsNoTracking().SingleAsync(x => x.Id == reinstalledDeviceId);
            Assert.Equal(otherUid, reassigned.OwnerUid);
            Assert.Equal(rotatedToken, reassigned.Token);
            Assert.Equal("ios", reassigned.Platform);
        }

        // 5. Owner deletes their device without a request body; repeat delete is idempotent.
        using var delete = await other.DeleteAsync($"/api/devices/{reinstalledDeviceId}");
        Assert.Equal(HttpStatusCode.NoContent, delete.StatusCode);

        using var repeatDelete = await other.DeleteAsync($"/api/devices/{reinstalledDeviceId}");
        Assert.Equal(HttpStatusCode.NoContent, repeatDelete.StatusCode);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.False(await db.DeviceTokens.AsNoTracking().AnyAsync(x => x.Id == reinstalledDeviceId));
        }
    }

    [Fact]
    public async Task StaleTokensOlderThanTtlArePrunedWhileFreshTokensRemain()
    {
        var uid = $"device-ttl-{Guid.NewGuid():N}";
        using var client = factory.CreateAuthenticatedClient(uid);

        var staleDeviceId = Guid.NewGuid();
        var freshDeviceId = Guid.NewGuid();

        using var stalePut = await client.PutAsJsonAsync(
            $"/api/devices/{staleDeviceId}",
            new { token = $"stale-{Guid.NewGuid():N}" });
        Assert.Equal(HttpStatusCode.NoContent, stalePut.StatusCode);

        using var freshPut = await client.PutAsJsonAsync(
            $"/api/devices/{freshDeviceId}",
            new { token = $"fresh-{Guid.NewGuid():N}" });
        Assert.Equal(HttpStatusCode.NoContent, freshPut.StatusCode);

        var now = DateTimeOffset.UtcNow;
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            await db.DeviceTokens
                .Where(x => x.Id == staleDeviceId)
                .ExecuteUpdateAsync(x => x.SetProperty(d => d.UpdatedAtUtc, now - FcmReminderService.StaleTokenTtl - TimeSpan.FromDays(1)));

            var removed = await FcmReminderService.PruneStaleTokensAsync(db, now, CancellationToken.None);
            Assert.True(removed >= 1);

            Assert.False(await db.DeviceTokens.AsNoTracking().AnyAsync(x => x.Id == staleDeviceId));
            Assert.True(await db.DeviceTokens.AsNoTracking().AnyAsync(x => x.Id == freshDeviceId));
        }
    }
}
