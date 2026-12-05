using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class DeviceTokenEndpoints
{
    public static IEndpointRouteBuilder MapDeviceTokenEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/devices/tokens").RequireAuthorization();
        group.MapPost("", RegisterAsync);
        group.MapDelete("", RemoveAsync);
        app.MapGet("/api/devices/reminders/available", (IConfiguration configuration) =>
            Results.Ok(new { available = !string.IsNullOrWhiteSpace(configuration["Fcm:ServiceAccountJson"]) }))
            .RequireAuthorization();
        return app;
    }

    private static async Task<IResult> RegisterAsync(DeviceTokenRequest request, ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(request.Token) || request.Token.Length > 512)
            return Results.BadRequest(new { error = "Invalid device token." });
        var uid = principal.GetFirebaseUid()!;
        var existing = await db.DeviceTokens.SingleOrDefaultAsync(x => x.Token == request.Token, token);
        if (existing is null)
            db.DeviceTokens.Add(new DeviceToken { Token = request.Token, OwnerUid = uid, UpdatedAtUtc = clock.GetUtcNow() });
        else { existing.OwnerUid = uid; existing.UpdatedAtUtc = clock.GetUtcNow(); }
        await db.SaveChangesAsync(token);
        return Results.NoContent();
    }

    private static async Task<IResult> RemoveAsync(DeviceTokenRequest request, ClaimsPrincipal principal,
        GymTrackerDbContext db, CancellationToken token)
    {
        await db.DeviceTokens.Where(x => x.Token == request.Token && x.OwnerUid == principal.GetFirebaseUid())
            .ExecuteDeleteAsync(token);
        return Results.NoContent();
    }
}

public sealed record DeviceTokenRequest(string? Token);
