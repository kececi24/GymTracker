using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class DeviceTokenEndpoints
{
    public static IEndpointRouteBuilder MapDeviceTokenEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/devices").RequireAuthorization();
        group.MapPut("/{deviceId:guid}", UpsertAsync)
            .WithName("UpsertDevice")
            .WithSummary("Register or refresh an authenticated user's device push token by stable device ID");
        group.MapDelete("/{deviceId:guid}", RemoveAsync)
            .WithName("RemoveDevice")
            .WithSummary("Unregister an owned device by stable device ID");
        group.MapGet("/reminders/available", (IConfiguration configuration) =>
            Results.Ok(new
            {
                available = !string.IsNullOrWhiteSpace(configuration["Fcm:ServiceAccountJson"])
            }))
            .WithName("GetReminderAvailability")
            .WithSummary("Check whether FCM reminder credentials are configured");
        return app;
    }

    private static async Task<IResult> UpsertAsync(
        Guid deviceId,
        DeviceRegistrationRequest request,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        TimeProvider clock,
        CancellationToken token)
    {
        if (deviceId == Guid.Empty)
        {
            return Results.BadRequest(new { error = "A non-empty deviceId is required." });
        }

        var pushToken = request.Token?.Trim();
        if (string.IsNullOrWhiteSpace(pushToken) || pushToken.Length > 512)
        {
            return Results.BadRequest(new { error = "Invalid device token." });
        }

        var platform = string.IsNullOrWhiteSpace(request.Platform)
            ? "android"
            : request.Platform.Trim().ToLowerInvariant();
        if (platform is not ("android" or "ios" or "web"))
        {
            return Results.BadRequest(new { error = "Unsupported device platform." });
        }

        var uid = principal.GetFirebaseUid()!;
        var now = clock.GetUtcNow();

        await using var transaction = await db.Database.BeginTransactionAsync(token);
        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, token);

        // If the same FCM token was previously registered under a different device ID
        // (for example, after an app reinstall or account switch), remove the stale row first.
        await db.DeviceTokens
            .Where(x => x.Token == pushToken && x.Id != deviceId)
            .ExecuteDeleteAsync(token);

        var existing = await db.DeviceTokens.SingleOrDefaultAsync(x => x.Id == deviceId, token);
        if (existing is null)
        {
            db.DeviceTokens.Add(new DeviceToken
            {
                Id = deviceId,
                OwnerUid = uid,
                Token = pushToken,
                Platform = platform,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
        }
        else
        {
            existing.OwnerUid = uid;
            existing.Token = pushToken;
            existing.Platform = platform;
            existing.UpdatedAtUtc = now;
        }

        await db.SaveChangesAsync(token);
        await transaction.CommitAsync(token);
        return Results.NoContent();
    }

    private static async Task<IResult> RemoveAsync(
        Guid deviceId,
        ClaimsPrincipal principal,
        GymTrackerDbContext db,
        CancellationToken token)
    {
        await db.DeviceTokens
            .Where(x => x.Id == deviceId && x.OwnerUid == principal.GetFirebaseUid())
            .ExecuteDeleteAsync(token);
        return Results.NoContent();
    }
}

public sealed record DeviceRegistrationRequest(string? Token, string? Platform = null);
