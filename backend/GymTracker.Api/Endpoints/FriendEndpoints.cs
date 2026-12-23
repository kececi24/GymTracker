using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class FriendEndpoints
{
    public static IEndpointRouteBuilder MapFriendEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api").RequireAuthorization();
        api.MapGet("/friends", ListAsync).WithName("ListFriendConnections")
            .WithSummary("List the caller's friends and pending requests");
        api.MapPost("/friend-requests", SendAsync).WithName("SendFriendRequest")
            .WithSummary("Send a friend request to an eligible account by friend code");
        api.MapPut("/friend-requests/{connectionId:guid}/response", RespondAsync).WithName("RespondToFriendRequest")
            .WithSummary("Accept or reject a request addressed to the caller");
        api.MapDelete("/friends/{connectionId:guid}", RemoveAsync).WithName("RemoveFriendConnection")
            .WithSummary("Remove a friendship or cancel an outgoing request");
        return app;
    }

    private static async Task<Ok<List<FriendConnectionResponse>>> ListAsync(
        ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var hidden = db.HiddenPeers(uid);
        var items = await db.FriendConnections
            .Where(x => x.Status != FriendConnectionStatus.Rejected && (x.FirstUid == uid || x.SecondUid == uid))
            .Where(x => !hidden.Contains(x.FirstUid == uid ? x.SecondUid : x.FirstUid))
            .OrderByDescending(x => x.RequestedAtUtc).ThenBy(x => x.Id)
            .Select(x => new FriendConnectionResponse(
                x.Id,
                x.FirstUid == uid ? x.SecondUid : x.FirstUid,
                x.FirstUid == uid ? x.SecondUser.DisplayName : x.FirstUser.DisplayName,
                x.Status == FriendConnectionStatus.Accepted ? "friend"
                    : (x.FirstUid == uid) == x.RequestedByFirst ? "outgoing" : "incoming"))
            .ToListAsync(cancellationToken);
        return TypedResults.Ok(items);
    }

    private static async Task<Results<Ok, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>,
        Conflict<ApiErrorResponse>>> SendAsync(
        SendFriendRequest request, ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock,
        CancellationToken cancellationToken)
    {
        var recipientUid = request.FriendCode?.Trim();
        if (string.IsNullOrEmpty(recipientUid) || recipientUid.Length > 128 || recipientUid.Any(char.IsControl))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Enter your friend's code."));
        }

        var uid = principal.GetFirebaseUid()!;
        if (recipientUid == uid)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("You cannot send a friend request to yourself."));
        }
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockCommunityPairAsync(uid, recipientUid, cancellationToken);
        if (await db.HiddenPeers(uid).ContainsAsync(recipientUid, cancellationToken) ||
            !await db.UserAccounts.AnyAsync(x => x.FirebaseUid == recipientUid && x.AllowFriendRequests, cancellationToken))
        {
            return RecipientUnavailable();
        }

        var now = clock.GetUtcNow();
        await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
        var (first, second) = FriendConnection.OrderPair(uid, recipientUid);
        var requestedByFirst = uid == first;

        // The partial unique index serializes duplicate and crossed requests for the same pair.
        // Recheck the recipient's eligibility in the write statement.
        var inserted = await db.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO friend_connections (id, first_uid, second_uid, requested_by_first, status, requested_at_utc)
            SELECT {Guid.NewGuid()}, {first}, {second}, {requestedByFirst}, 'Pending', {now}
            FROM user_accounts
            WHERE firebase_uid = {recipientUid} AND allow_friend_requests
            ON CONFLICT (first_uid, second_uid) WHERE status <> 'Rejected' DO NOTHING
            """, cancellationToken);
        if (inserted != 0)
        {
            await transaction.CommitAsync(cancellationToken);
            return TypedResults.Ok();
        }

        var existing = await db.FriendConnections.AsNoTracking().SingleOrDefaultAsync(
            x => x.FirstUid == first && x.SecondUid == second && x.Status != FriendConnectionStatus.Rejected,
            cancellationToken);
        if (existing is null)
        {
            return RecipientUnavailable();
        }
        if (existing.Status == FriendConnectionStatus.Accepted)
        {
            return TypedResults.Conflict(new ApiErrorResponse("You are already connected."));
        }
        return existing.RequestedByFirst == requestedByFirst
            ? TypedResults.Ok()
            : TypedResults.Conflict(new ApiErrorResponse("This person already sent you a request. Open your inbox to respond."));
    }

    private static async Task<Results<NoContent, BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>,
        Conflict<ApiErrorResponse>>> RespondAsync(
        Guid connectionId, RespondToFriendRequest request, ClaimsPrincipal principal, GymTrackerDbContext db,
        CancellationToken cancellationToken)
    {
        if (request.Accept is null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Choose whether to accept the request."));
        }
        var uid = principal.GetFirebaseUid()!;
        var addressedToCaller = db.FriendConnections.Where(x => x.Id == connectionId &&
            (x.RequestedByFirst ? x.SecondUid : x.FirstUid) == uid);
        var status = request.Accept.Value ? FriendConnectionStatus.Accepted : FriendConnectionStatus.Rejected;
        var affected = await addressedToCaller.Where(x => x.Status == FriendConnectionStatus.Pending)
            .ExecuteUpdateAsync(update => update.SetProperty(x => x.Status, status), cancellationToken);
        if (affected != 0)
        {
            return TypedResults.NoContent();
        }
        var current = await addressedToCaller.Select(x => (FriendConnectionStatus?)x.Status)
            .SingleOrDefaultAsync(cancellationToken);
        if (current == status)
        {
            return TypedResults.NoContent();
        }
        return current is null
            ? TypedResults.NotFound(new ApiErrorResponse("Friend request not found."))
            : TypedResults.Conflict(new ApiErrorResponse("This request has already been answered."));
    }

    private static async Task<NoContent> RemoveAsync(
        Guid connectionId, ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        await db.FriendConnections.Where(x => x.Id == connectionId &&
            (x.Status == FriendConnectionStatus.Accepted && (x.FirstUid == uid || x.SecondUid == uid) ||
             x.Status == FriendConnectionStatus.Pending && (x.RequestedByFirst ? x.FirstUid : x.SecondUid) == uid))
            .ExecuteDeleteAsync(cancellationToken);
        return TypedResults.NoContent();
    }

    private static NotFound<ApiErrorResponse> RecipientUnavailable() =>
        TypedResults.NotFound(new ApiErrorResponse("No account with that code can receive a friend request."));
}

public sealed record SendFriendRequest(string? FriendCode);
public sealed record RespondToFriendRequest(bool? Accept);
public sealed record FriendConnectionResponse(Guid Id, string UserUid, string DisplayName, string Status);
