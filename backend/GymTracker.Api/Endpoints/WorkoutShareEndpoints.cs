using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class WorkoutShareEndpoints
{
    public static IEndpointRouteBuilder MapWorkoutShareEndpoints(this IEndpointRouteBuilder app)
    {
        var owned = app.MapGroup("/api/workouts/{workoutId:guid}/shares").RequireAuthorization();
        owned.MapGet("", ListOwnedAsync).WithName("ListWorkoutShares")
            .WithSummary("List active shares for a workout owned by the caller");
        owned.MapPost("", CreateAsync).WithName("ShareWorkoutSummary")
            .WithSummary("Share an owned completed-workout summary with a friend");
        owned.MapDelete("/{shareId:guid}", RevokeAsync).WithName("RevokeWorkoutShare")
            .WithSummary("Revoke a workout summary share owned by the caller");

        var received = app.MapGroup("/api/shared-workouts").RequireAuthorization();
        received.AddEndpointFilter(async (context, next) =>
        {
            context.HttpContext.Response.Headers.CacheControl = "no-store";
            return await next(context);
        });
        received.MapGet("", ListReceivedAsync).WithName("ListReceivedWorkoutShares")
            .WithSummary("List currently accessible workout summaries shared with the caller");
        received.MapGet("/{shareId:guid}", GetReceivedAsync).WithName("GetReceivedWorkoutShare")
            .WithSummary("Read an authorized shared workout summary");
        return app;
    }

    private static async Task<Results<Ok<WorkoutSharingResponse>, NotFound<ApiErrorResponse>>> ListOwnedAsync(
        Guid workoutId, ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var sharingEnabled = await (
            from workout in db.WorkoutRecords
            join owner in db.UserAccounts on workout.OwnerUid equals owner.FirebaseUid
            where workout.Id == workoutId && workout.OwnerUid == uid
            select (bool?)owner.AllowWorkoutSharing).SingleOrDefaultAsync(cancellationToken);
        if (sharingEnabled is null)
        {
            return WorkoutNotFound();
        }
        var items = await db.WorkoutShares
            .Where(x => x.WorkoutId == workoutId && x.Workout.OwnerUid == uid && x.RevokedAtUtc == null)
            .OrderByDescending(x => x.SharedAtUtc).ThenBy(x => x.Id)
            .Select(x => new WorkoutShareRecipientResponse(x.Id, x.RecipientUid, x.Recipient.DisplayName))
            .ToListAsync(cancellationToken);
        var hasUnrevokedShares = items.Count > 0 ||
            await db.WorkoutShares.AnyAsync(x => x.Workout.OwnerUid == uid && x.RevokedAtUtc == null, cancellationToken);
        return TypedResults.Ok(new WorkoutSharingResponse(sharingEnabled.Value, items, hasUnrevokedShares));
    }

    private static async Task<Results<Ok<WorkoutShareRecipientResponse>, BadRequest<ApiErrorResponse>,
        NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>>> CreateAsync(
        Guid workoutId, ShareWorkoutRequest request, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider clock, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var recipientUid = request.RecipientUid?.Trim();
        if (string.IsNullOrEmpty(recipientUid) || recipientUid.Length > 128 ||
            recipientUid == uid || recipientUid.Any(char.IsControl))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Choose a friend to share with."));
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        // Serialize share creation with other shares and with workout deletion or edits.
        var workout = await db.WorkoutRecords.FromSqlInterpolated($"""
            SELECT * FROM workout_records WHERE id = {workoutId} AND owner_uid = {uid} FOR UPDATE
            """).SingleOrDefaultAsync(cancellationToken);
        if (workout is null)
        {
            return WorkoutNotFound();
        }
        var now = clock.GetUtcNow();
        if (workout.PerformedAtUtc > now)
        {
            return TypedResults.Conflict(new ApiErrorResponse("Only completed workouts can be shared."));
        }
        if (!await db.UserAccounts.AnyAsync(x => x.FirebaseUid == uid && x.AllowWorkoutSharing, cancellationToken))
        {
            return TypedResults.Conflict(new ApiErrorResponse("Workout sharing is currently off. Enable sharing to share a workout summary."));
        }

        await db.LockCommunityPairAsync(uid, recipientUid, cancellationToken);
        if (await db.HiddenPeers(uid).ContainsAsync(recipientUid, cancellationToken))
            return TypedResults.Conflict(new ApiErrorResponse("You can only share with a current friend."));
        var (first, second) = FriendConnection.OrderPair(uid, recipientUid);
        // Holding the connection lock prevents a concurrent removal from leaving an orphaned grant.
        var connection = await db.FriendConnections.FromSqlInterpolated($"""
            SELECT * FROM friend_connections
            WHERE first_uid = {first} AND second_uid = {second} AND status = 'Accepted' FOR UPDATE
            """).SingleOrDefaultAsync(cancellationToken);
        if (connection is null)
        {
            return TypedResults.Conflict(new ApiErrorResponse("You can only share with a current friend."));
        }

        var displayName = await db.UserAccounts.Where(x => x.FirebaseUid == recipientUid)
            .Select(x => x.DisplayName).SingleAsync(cancellationToken);
        var share = await db.WorkoutShares.AsNoTracking().SingleOrDefaultAsync(
            x => x.WorkoutId == workoutId && x.RecipientUid == recipientUid && x.RevokedAtUtc == null,
            cancellationToken);
        if (share is null)
        {
            share = new WorkoutShare
            {
                Id = Guid.NewGuid(),
                WorkoutId = workoutId,
                FriendConnectionId = connection.Id,
                RecipientUid = recipientUid,
                SharedAtUtc = now
            };
            db.WorkoutShares.Add(share);
            await db.SaveChangesAsync(cancellationToken);
        }

        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Ok(new WorkoutShareRecipientResponse(share.Id, recipientUid, displayName));
    }

    private static async Task<NoContent> RevokeAsync(
        Guid workoutId, Guid shareId, ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock,
        CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var now = clock.GetUtcNow();
        await db.WorkoutShares.Where(x => x.WorkoutId == workoutId && x.Id == shareId &&
                x.Workout.OwnerUid == uid && x.RevokedAtUtc == null)
            .ExecuteUpdateAsync(update => update.SetProperty(x => x.RevokedAtUtc, now), cancellationToken);
        return TypedResults.NoContent();
    }

    private static async Task<Ok<List<ReceivedWorkoutResponse>>> ListReceivedAsync(
        ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        var shares = await VisibleShares(db, principal.GetFirebaseUid()!, clock.GetUtcNow())
            .ToListAsync(cancellationToken);
        return TypedResults.Ok(shares);
    }

    private static async Task<Results<Ok<ReceivedWorkoutResponse>, NotFound<ApiErrorResponse>>> GetReceivedAsync(
        Guid shareId, ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock,
        CancellationToken cancellationToken)
    {
        var share = await VisibleShares(db, principal.GetFirebaseUid()!, clock.GetUtcNow(), shareId)
            .SingleOrDefaultAsync(cancellationToken);
        return share is null
            ? TypedResults.NotFound(new ApiErrorResponse("Shared workout is unavailable."))
            : TypedResults.Ok(share);
    }

    // Reapply all access conditions on both list and detail reads and project only the summary.
    private static IQueryable<ReceivedWorkoutResponse> VisibleShares(
        GymTrackerDbContext db, string uid, DateTimeOffset now, Guid? shareId = null)
    {
        var hidden = db.HiddenPeers(uid);
        return from share in db.WorkoutShares
               join owner in db.UserAccounts on share.Workout.OwnerUid equals owner.FirebaseUid
               where (shareId == null || share.Id == shareId) && !hidden.Contains(owner.FirebaseUid) &&
                     share.RecipientUid == uid && share.RevokedAtUtc == null && owner.AllowWorkoutSharing &&
                     share.Workout.PerformedAtUtc <= now && share.Connection.Status == FriendConnectionStatus.Accepted &&
                     (share.Connection.FirstUid == owner.FirebaseUid && share.Connection.SecondUid == uid ||
                      share.Connection.SecondUid == owner.FirebaseUid && share.Connection.FirstUid == uid)
               orderby share.SharedAtUtc descending, share.Id
               select new ReceivedWorkoutResponse(
                   share.Id, owner.DisplayName, share.Workout.PerformedAtUtc, share.SharedAtUtc,
                   share.Workout.Sets.Select(x => x.ExerciseId).Distinct().Count(),
                   share.Workout.Sets.Count, share.Workout.Sets.Sum(x => x.Repetitions));
    }

    private static NotFound<ApiErrorResponse> WorkoutNotFound() =>
        TypedResults.NotFound(new ApiErrorResponse("Workout not found."));
}

public sealed record ShareWorkoutRequest(string? RecipientUid);
public sealed record WorkoutShareRecipientResponse(Guid Id, string RecipientUid, string DisplayName);
public sealed record WorkoutSharingResponse(
    bool SharingEnabled,
    List<WorkoutShareRecipientResponse> Shares,
    bool HasUnrevokedShares = false);
public sealed record ReceivedWorkoutResponse(
    Guid Id, string OwnerName, DateTimeOffset PerformedAtUtc, DateTimeOffset SharedAtUtc,
    int ExerciseCount, int SetCount, int TotalRepetitions);
