using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class JointWorkoutEndpoints
{
    private const string InvitationsPath = "/api/joint-workout-invitations";
    private const string JointWorkoutsPath = "/api/joint-workouts";

    public static IEndpointRouteBuilder MapJointWorkoutEndpoints(this IEndpointRouteBuilder app)
    {
        app.MapPost("/api/scheduled-sessions/{sessionId:guid}/invitations", InviteAsync)
            .RequireAuthorization()
            .WithName("InviteToJointWorkout")
            .WithSummary("Invite a user to an owned scheduled session")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);

        var invitations = app.MapGroup(InvitationsPath).RequireAuthorization();
        invitations.MapGet("", ListAsync)
            .WithName("ListJointWorkoutInvitations")
            .WithSummary("List joint workout invitations visible to the caller")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);
        invitations.MapGet("/{invitationId:guid}", GetInvitationAsync)
            .WithName("GetJointWorkoutInvitation")
            .WithSummary("Read a joint workout invitation visible to the caller")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);
        invitations.MapPut("/{invitationId:guid}/response", RespondAsync)
            .WithName("RespondToJointWorkoutInvitation")
            .WithSummary("Accept or decline an invitation addressed to the caller")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);

        var group = app.MapGroup(JointWorkoutsPath).RequireAuthorization();
        group.MapDelete("/{sessionId:guid}", CancelAsync)
            .WithName("CancelJointWorkout")
            .WithSummary("Cancel a shared scheduled session as its owner or accepted participant")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);

        return app;
    }

    private static async Task<Results<Created<JointWorkoutInvitationResponse>, Ok<JointWorkoutInvitationResponse>,
        BadRequest<ApiErrorResponse>, NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>, ForbidHttpResult>> InviteAsync(
        Guid sessionId, InviteToJointWorkoutRequest request, ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var inviteeUid = request.InviteeUid?.Trim();
        if (string.IsNullOrWhiteSpace(inviteeUid) || inviteeUid.Length > 128)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Invitee UID must contain 1 to 128 characters."));
        }

        var ownerUid = principal.GetFirebaseUid()!;
        if (string.Equals(ownerUid, inviteeUid, StringComparison.Ordinal))
        {
            return TypedResults.BadRequest(new ApiErrorResponse("A user cannot invite themselves to a joint workout."));
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var session = await LockSessionAsync(db, sessionId, cancellationToken);
        if (session is null)
        {
            return SessionNotFound();
        }
        if (!principal.IsOwner(session.OwnerUid))
        {
            return TypedResults.Forbid();
        }
        if (session.CancelledAtUtc is not null)
        {
            return SessionConflict("A cancelled scheduled session cannot be shared.");
        }
        if (session.CompletedWorkoutId is not null)
        {
            return SessionConflict("A completed scheduled session cannot be shared.");
        }
        await db.LockCommunityPairAsync(ownerUid, inviteeUid, cancellationToken);
        if (await db.HiddenPeers(ownerUid).ContainsAsync(inviteeUid, cancellationToken) ||
            !await db.UserAccounts.AnyAsync(user => user.FirebaseUid == inviteeUid, cancellationToken))
        {
            return TypedResults.NotFound(new ApiErrorResponse("Invitee account not found."));
        }

        var existing = await db.JointWorkoutInvitations.SingleOrDefaultAsync(
            invitation => invitation.ScheduledSessionId == sessionId && invitation.InviteeUid == inviteeUid,
            cancellationToken);
        if (existing is not null)
        {
            var current = await Responses(db, ownerUid, existing.Id).SingleAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
            return TypedResults.Ok(current);
        }

        var invitation = new JointWorkoutInvitation
        {
            Id = Guid.NewGuid(),
            ScheduledSessionId = sessionId,
            InviteeUid = inviteeUid,
            Status = JointWorkoutInvitationStatus.Pending,
            CreatedAtUtc = GetDatabaseTimestamp(timeProvider)
        };
        db.JointWorkoutInvitations.Add(invitation);
        await db.SaveChangesAsync(cancellationToken);
        var created = await Responses(db, ownerUid, invitation.Id).SingleAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Created($"{InvitationsPath}/{invitation.Id}", created);
    }

    private static async Task<Ok<IReadOnlyList<JointWorkoutInvitationResponse>>> ListAsync(
        ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var invitations = await Responses(db, uid).ToListAsync(cancellationToken);
        return TypedResults.Ok<IReadOnlyList<JointWorkoutInvitationResponse>>(invitations);
    }

    private static async Task<Results<Ok<JointWorkoutInvitationResponse>, NotFound<ApiErrorResponse>, ForbidHttpResult>>
        GetInvitationAsync(
            Guid invitationId, ClaimsPrincipal principal, GymTrackerDbContext db,
            CancellationToken cancellationToken)
    {
        var invitation = await Responses(db, principal.GetFirebaseUid()!, invitationId)
            .SingleOrDefaultAsync(cancellationToken);
        if (invitation is not null)
        {
            return TypedResults.Ok(invitation);
        }
        return await db.JointWorkoutInvitations.AnyAsync(item => item.Id == invitationId, cancellationToken)
            ? TypedResults.Forbid()
            : InvitationNotFound();
    }

    private static async Task<Results<Ok<JointWorkoutInvitationResponse>, BadRequest<ApiErrorResponse>,
        NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>, ForbidHttpResult>> RespondAsync(
        Guid invitationId, RespondToJointWorkoutInvitationRequest request, ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var targetStatus = request.Decision?.Trim().ToLowerInvariant() switch
        {
            JointWorkoutInvitationStatus.Accepted => JointWorkoutInvitationStatus.Accepted,
            JointWorkoutInvitationStatus.Declined => JointWorkoutInvitationStatus.Declined,
            _ => null
        };
        if (targetStatus is null)
        {
            return TypedResults.BadRequest(new ApiErrorResponse("Decision must be 'accepted' or 'declined'."));
        }

        var invitationReference = await db.JointWorkoutInvitations.AsNoTracking()
            .Where(invitation => invitation.Id == invitationId)
            .Select(invitation => new { invitation.ScheduledSessionId })
            .SingleOrDefaultAsync(cancellationToken);
        if (invitationReference is null)
        {
            return InvitationNotFound();
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var session = await LockSessionAsync(db, invitationReference.ScheduledSessionId, cancellationToken);
        if (session is null)
        {
            return InvitationNotFound();
        }

        var invitation = await db.JointWorkoutInvitations.SingleOrDefaultAsync(
            item => item.Id == invitationId && item.ScheduledSessionId == session.Id,
            cancellationToken);
        if (invitation is null)
        {
            return InvitationNotFound();
        }
        var uid = principal.GetFirebaseUid()!;
        if (!principal.IsOwner(invitation.InviteeUid))
        {
            return TypedResults.Forbid();
        }

        if (invitation.Status == targetStatus)
        {
            var current = await Responses(db, uid, invitationId).SingleAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
            return TypedResults.Ok(current);
        }
        if (invitation.Status != JointWorkoutInvitationStatus.Pending)
        {
            return InvitationStateConflict("The invitation has already received a different response.");
        }
        if (session.CancelledAtUtc is not null)
        {
            return InvitationStateConflict("A cancelled shared session cannot accept a new response.");
        }
        if (session.CompletedWorkoutId is not null)
        {
            return InvitationStateConflict("A completed shared session cannot accept a new response.");
        }

        invitation.Status = targetStatus;
        invitation.RespondedAtUtc = GetDatabaseTimestamp(timeProvider);
        await db.SaveChangesAsync(cancellationToken);
        var saved = await Responses(db, uid, invitationId).SingleAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Ok(saved);
    }

    private static async Task<Results<Ok<JointWorkoutCancellationResponse>, NotFound<ApiErrorResponse>,
        Conflict<ApiErrorResponse>, ForbidHttpResult>> CancelAsync(
        Guid sessionId, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var session = await LockSessionAsync(db, sessionId, cancellationToken);
        if (session is null)
        {
            return SessionNotFound();
        }

        var hasInvitations = await db.JointWorkoutInvitations.AnyAsync(
            invitation => invitation.ScheduledSessionId == sessionId,
            cancellationToken);
        if (!hasInvitations)
        {
            return SessionNotFound();
        }

        var uid = principal.GetFirebaseUid()!;
        if (!principal.IsOwner(session.OwnerUid) &&
            !await db.JointWorkoutInvitations.AnyAsync(invitation =>
                invitation.ScheduledSessionId == sessionId &&
                invitation.InviteeUid == uid &&
                invitation.Status == JointWorkoutInvitationStatus.Accepted,
                cancellationToken))
        {
            return TypedResults.Forbid();
        }

        if (session.CancelledAtUtc is null)
        {
            if (session.CompletedWorkoutId is not null)
            {
                return SessionConflict("A completed shared session cannot be cancelled.");
            }
            session.CancelledAtUtc = GetDatabaseTimestamp(timeProvider);
            await db.SaveChangesAsync(cancellationToken);
        }
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Ok(ToCancellationResponse(session));
    }

    // Lock the same row used by the scheduling endpoints so moves and cancellations serialize with invitation changes.
    private static Task<ScheduledSession?> LockSessionAsync(
        GymTrackerDbContext db, Guid sessionId, CancellationToken cancellationToken) =>
        db.ScheduledSessions
            .FromSqlInterpolated($"SELECT * FROM scheduled_sessions WHERE id = {sessionId} FOR UPDATE")
            .SingleOrDefaultAsync(cancellationToken);

    private static DateTimeOffset GetDatabaseTimestamp(TimeProvider timeProvider)
    {
        // PostgreSQL stores microseconds. Return the same timestamp on the initial response and on retries.
        var ticks = timeProvider.GetUtcNow().UtcTicks;
        return new DateTimeOffset(ticks - ticks % TimeSpan.TicksPerMicrosecond, TimeSpan.Zero);
    }

    /// <summary>Invitations the caller owns or received, described from the caller's side.</summary>
    private static IQueryable<JointWorkoutInvitationResponse> Responses(
        GymTrackerDbContext db, string callerUid, Guid? invitationId = null) =>
        from invitation in db.JointWorkoutInvitations.AsNoTracking()
        join session in db.ScheduledSessions.AsNoTracking()
            on invitation.ScheduledSessionId equals session.Id
        join participant in db.UserAccounts.AsNoTracking()
            on session.OwnerUid == callerUid ? invitation.InviteeUid : session.OwnerUid
            equals participant.FirebaseUid
        join version in db.ProgramVersions.AsNoTracking()
            on session.ProgramVersionId equals (Guid?)version.Id into versions
        from version in versions.DefaultIfEmpty()
        where (session.OwnerUid == callerUid || invitation.InviteeUid == callerUid)
            && (invitationId == null || invitation.Id == invitationId)
        orderby session.StartAtUtc, invitation.CreatedAtUtc, invitation.Id
        select new JointWorkoutInvitationResponse(
            invitation.Id,
            invitation.ScheduledSessionId,
            participant.FirebaseUid,
            session.OwnerUid == callerUid ? "owner" : "invitee",
            invitation.Status,
            session.StartAtUtc,
            session.DisplayTimezone,
            session.CancelledAtUtc,
            invitation.CreatedAtUtc,
            invitation.RespondedAtUtc,
            participant.DisplayName == null || participant.DisplayName.Trim() == ""
                ? "Training partner"
                : participant.DisplayName.Trim(),
            version == null ? null : version.Name,
            session.CompletedWorkoutId != null);

    private static JointWorkoutCancellationResponse ToCancellationResponse(ScheduledSession session) =>
        new(session.Id, session.StartAtUtc, session.DisplayTimezone, session.CancelledAtUtc);

    private static NotFound<ApiErrorResponse> SessionNotFound() =>
        TypedResults.NotFound(new ApiErrorResponse("Scheduled session not found."));

    private static NotFound<ApiErrorResponse> InvitationNotFound() =>
        TypedResults.NotFound(new ApiErrorResponse("Joint workout invitation not found."));

    private static Conflict<ApiErrorResponse> SessionConflict(string message) =>
        TypedResults.Conflict(new ApiErrorResponse(message));

    private static Conflict<ApiErrorResponse> InvitationStateConflict(string message) =>
        TypedResults.Conflict(new ApiErrorResponse(message));
}

public sealed record InviteToJointWorkoutRequest(string? InviteeUid);
public sealed record RespondToJointWorkoutInvitationRequest(string? Decision);
public sealed record JointWorkoutInvitationResponse(
    Guid Id,
    Guid SessionId,
    string ParticipantUid,
    string Role,
    string Status,
    DateTimeOffset StartAtUtc,
    string DisplayTimezone,
    DateTimeOffset? CancelledAtUtc,
    DateTimeOffset CreatedAtUtc,
    DateTimeOffset? RespondedAtUtc,
    string ParticipantDisplayName,
    string? ProgramName,
    bool IsCompleted);
public sealed record JointWorkoutCancellationResponse(
    Guid SessionId,
    DateTimeOffset StartAtUtc,
    string DisplayTimezone,
    DateTimeOffset? CancelledAtUtc);
