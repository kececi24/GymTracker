using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class CommunitySafetyEndpoints
{
    public sealed record AcceptTerms(string? Version);
    public sealed record BlockRequest(string? UserUid);

    public static void MapCommunitySafetyEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/community").RequireAuthorization();
        group.AddEndpointFilter(async (context, next) =>
        {
            context.HttpContext.Response.Headers.CacheControl = "no-store";
            return await next(context);
        });
        group.MapGet("/terms", async (ClaimsPrincipal user, GymTrackerDbContext db, CancellationToken ct) =>
            Results.Ok(new
            {
                version = CommunitySafetyModel.Version,
                accepted = await db.AcceptedCommunityTermsAsync(user.GetFirebaseUid()!, ct)
            }));
        group.MapPut("/terms", AcceptAsync);
        group.MapGet("/blocks", async (ClaimsPrincipal user, GymTrackerDbContext db, CancellationToken ct) =>
        {
            var uid = user.GetFirebaseUid()!;
            return Results.Ok(await (from block in db.Set<AppUserBlock>()
                                     join target in db.UserAccounts on block.BlockedUid equals target.FirebaseUid
                                     where block.BlockerUid == uid
                                     orderby target.DisplayName, target.FirebaseUid
                                     select new { userUid = target.FirebaseUid, target.DisplayName }).ToListAsync(ct));
        });
        group.MapPost("/blocks", BlockAsync);
        group.MapDelete("/blocks/{targetUid}", async (string targetUid, ClaimsPrincipal user,
            GymTrackerDbContext db, CancellationToken ct) =>
        {
            var uid = user.GetFirebaseUid()!;
            await using var tx = await db.Database.BeginTransactionAsync(ct);
            await db.LockCommunityPairAsync(uid, targetUid, ct);
            await db.Set<AppUserBlock>().Where(b => b.BlockerUid == uid && b.BlockedUid == targetUid).ExecuteDeleteAsync(ct);
            await tx.CommitAsync(ct);
            return Results.NoContent();
        });
    }

    private static async Task<IResult> AcceptAsync(AcceptTerms input, ClaimsPrincipal user,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken ct)
    {
        if (input.Version != CommunitySafetyModel.Version)
            return Results.Conflict(new ApiErrorResponse("Review the current community terms before accepting."));
        var uid = user.GetFirebaseUid()!;
        var now = clock.GetUtcNow();
        await UserAccountPersistence.EnsureExistsAsync(db, user, now, ct);
        await db.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO community_terms_acceptances (user_uid, version, accepted_at_utc)
            VALUES ({uid}, {CommunitySafetyModel.Version}, {now})
            ON CONFLICT (user_uid) DO UPDATE SET version = EXCLUDED.version, accepted_at_utc = EXCLUDED.accepted_at_utc
            WHERE community_terms_acceptances.version <> EXCLUDED.version
            """, ct);
        return Results.NoContent();
    }

    private static async Task<IResult> BlockAsync(BlockRequest input, ClaimsPrincipal user, GymTrackerDbContext db,
        TimeProvider clock, CancellationToken ct)
    {
        var uid = user.GetFirebaseUid()!;
        var target = input.UserUid;
        if (string.IsNullOrWhiteSpace(target) || target == uid || target.Length > 128 || target.Any(char.IsControl))
            return Results.BadRequest(new ApiErrorResponse("Choose another user."));
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        await db.LockCommunityPairAsync(uid, target, ct);
        if (await db.Set<AppUserBlock>().AnyAsync(b => b.BlockerUid == uid && b.BlockedUid == target, ct))
            return Results.NoContent();
        var (a, b) = FriendConnection.OrderPair(uid, target);
        var connections = db.FriendConnections.Where(f => f.FirstUid == a && f.SecondUid == b);
        // Only people already visible through a social surface are eligible; do not expose an account directory.
        var invitations = from invitation in db.JointWorkoutInvitations
                          join session in db.ScheduledSessions on invitation.ScheduledSessionId equals session.Id
                          where (session.OwnerUid == uid && invitation.InviteeUid == target) ||
                                (session.OwnerUid == target && invitation.InviteeUid == uid)
                          select invitation;
        // The first block removes a friendship. Each party can still independently
        // maintain their own block, including when both acted from the same old friend list.
        if (!await db.Set<AppUserBlock>().AnyAsync(edge => edge.BlockerUid == target && edge.BlockedUid == uid, ct) &&
            !await connections.AnyAsync(f => f.Status != FriendConnectionStatus.Rejected, ct) &&
            !await db.Set<FriendGroup>().AnyAsync(g => g.Members.Any(m => m.UserUid == uid) &&
                g.Members.Any(m => m.UserUid == target), ct) && !await invitations.AnyAsync(ct))
            return Results.NotFound(new ApiErrorResponse("This user is unavailable."));
        db.Add(new AppUserBlock { BlockerUid = uid, BlockedUid = target, CreatedAtUtc = clock.GetUtcNow() });
        await db.SaveChangesAsync(ct);
        // Remove the connection and its cascading workout shares. Unblock never silently restores grants.
        await connections.ExecuteDeleteAsync(ct);
        var inviteIds = invitations.Select(i => i.Id);
        await db.JointWorkoutInvitations.Where(i => inviteIds.Contains(i.Id)).ExecuteDeleteAsync(ct);
        await tx.CommitAsync(ct);
        return Results.NoContent();
    }
}
