using System.Globalization;
using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Goals;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class SchedulingEndpoints
{
    private const string SessionsPath = "/api/scheduled-sessions";
    private static readonly string[] LocalStartFormats =
        ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss.FFFFFF"];

    public static IEndpointRouteBuilder MapSchedulingEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup(SessionsPath).RequireAuthorization();

        group.MapGet("", ListAsync).WithName("ListScheduledSessions");

        group.MapPost("", CreateAsync)
            .WithName("CreateScheduledSession")
            .WithSummary("Schedule a session using the caller's profile timezone")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized);
        group.MapPut("/{sessionId:guid}", MoveAsync)
            .WithName("MoveScheduledSession")
            .WithSummary("Move an owned active session using the caller's current profile timezone")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);
        group.MapDelete("/{sessionId:guid}", CancelAsync)
            .WithName("CancelScheduledSession")
            .WithSummary("Mark an owned session cancelled and return its saved state")
            .Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)
            .Produces<ApiErrorResponse>(StatusCodes.Status403Forbidden);

        app.MapGet("/api/plan/calendar", CalendarAsync)
            .RequireAuthorization()
            .Produces<PlanCalendarResponse>()
            .Produces<ApiErrorResponse>(StatusCodes.Status400BadRequest)
            .WithName("GetPlanCalendar");
        return app;
    }

    private static async Task<IResult> ListAsync(DateTimeOffset from, DateTimeOffset to,
        ClaimsPrincipal principal, GymTrackerDbContext db, CancellationToken cancellationToken)
    {
        if (to <= from || to - from > TimeSpan.FromDays(366))
            return Results.BadRequest(new ApiErrorResponse("Choose a date range of at most 366 days."));
        var uid = principal.GetFirebaseUid()!;
        var zone = ProgressEndpoints.ResolveTimezone(
            await FindProfileTimezoneAsync(db, uid, cancellationToken));
        var sessions = await db.ScheduledSessions.AsNoTracking()
            .Where(s => s.OwnerUid == uid && s.StartAtUtc >= from && s.StartAtUtc < to)
            .OrderBy(s => s.StartAtUtc).ToListAsync(cancellationToken);
        return Results.Ok(sessions.Select(session => ToResponse(session, zone)).ToList());
    }

    private static async Task<IResult> CalendarAsync(string? fromDate, string? toDate,
        ClaimsPrincipal principal, GymTrackerDbContext db, TimeProvider clock, CancellationToken cancellationToken)
    {
        if (!DateOnly.TryParseExact(fromDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var first)
            || !DateOnly.TryParseExact(toDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var last)
            || last <= first || last.DayNumber - first.DayNumber > 366)
            return Results.BadRequest(new ApiErrorResponse("Choose a local date range of at most 366 days."));

        var uid = principal.GetFirebaseUid()!;
        var zone = ProgressEndpoints.ResolveTimezone(
            await FindProfileTimezoneAsync(db, uid, cancellationToken));
        var from = ProgressEndpoints.ToUtcStart(first.ToDateTime(TimeOnly.MinValue), zone);
        var to = ProgressEndpoints.ToUtcStart(last.ToDateTime(TimeOnly.MinValue), zone);
        var now = clock.GetUtcNow();
        var sessions = await db.ScheduledSessions.AsNoTracking()
            .Where(s => s.OwnerUid == uid && s.StartAtUtc >= from && s.StartAtUtc < to)
            .OrderBy(s => s.StartAtUtc).ThenBy(s => s.Id).ToListAsync(cancellationToken);
        var records = await db.WorkoutRecords.AsNoTracking()
            .Where(w => w.OwnerUid == uid && w.PerformedAtUtc >= from && w.PerformedAtUtc < to && w.PerformedAtUtc <= now)
            .OrderBy(w => w.PerformedAtUtc).ThenBy(w => w.Id)
            .Select(w => new { w.Id, w.PerformedAtUtc, w.ProgramVersionId })
            .ToListAsync(cancellationToken);

        return Results.Ok(new PlanCalendarResponse(
            zone.Id,
            TimeZoneInfo.ConvertTime(now, zone).DateTime,
            sessions.Select(session => ToResponse(session, zone)).ToList(),
            records.Select(record => new PlanWorkoutResponse(record.Id, record.PerformedAtUtc,
                TimeZoneInfo.ConvertTime(record.PerformedAtUtc, zone).DateTime, record.ProgramVersionId)).ToList()));
    }

    private static async Task<Results<Created<ScheduledSessionResponse>, BadRequest<ApiErrorResponse>,
        ForbidHttpResult>> CreateAsync(
        ScheduleSessionRequest request, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        var profileSettings = await FindProfileReminderSettingsAsync(db, uid, cancellationToken);
        if (profileSettings is null)
        {
            var now = timeProvider.GetUtcNow();
            await UserAccountPersistence.EnsureExistsAsync(db, principal, now, cancellationToken);
            profileSettings = await FindProfileReminderSettingsAsync(db, uid, cancellationToken);
        }

        var displayTimezone = profileSettings?.DisplayTimezone ?? "UTC";
        var (startAtUtc, error) = ResolveStart(request.LocalStart, displayTimezone, timeProvider.GetUtcNow());
        if (error is not null)
        {
            return TypedResults.BadRequest(error);
        }
        if (request.ReminderLeadMinutes is < 0 or > 1440)
            return TypedResults.BadRequest(new ApiErrorResponse("Reminder lead must be between 0 and 1440 minutes."));
        if (request.ProgramVersionId is Guid versionId)
        {
            var versionOwner = await db.ProgramVersions.AsNoTracking()
                .Where(v => v.Id == versionId).Select(v => v.Program!.OwnerUid)
                .SingleOrDefaultAsync(cancellationToken);
            if (versionOwner is null)
                return TypedResults.BadRequest(new ApiErrorResponse("Program version not found."));
            if (versionOwner != uid)
                return TypedResults.Forbid();
        }

        var effectiveReminderLeadMinutes = GoalsAndPreferencesValidator.ResolveEffectiveReminderLeadMinutes(
            request.ReminderLeadMinutes,
            profileSettings?.WorkoutRemindersEnabled ?? true,
            profileSettings?.DefaultReminderLeadMinutes ?? 30);

        var session = new ScheduledSession
        {
            Id = Guid.NewGuid(),
            OwnerUid = uid,
            StartAtUtc = startAtUtc,
            DisplayTimezone = displayTimezone,
            ProgramVersionId = request.ProgramVersionId,
            ReminderLeadMinutes = effectiveReminderLeadMinutes
        };
        db.ScheduledSessions.Add(session);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return TypedResults.Created($"{SessionsPath}/{session.Id}", ToResponse(session, ProgressEndpoints.ResolveTimezone(displayTimezone)));
    }

    private static async Task<Results<Ok<ScheduledSessionResponse>, BadRequest<ApiErrorResponse>,
        NotFound<ApiErrorResponse>, Conflict<ApiErrorResponse>, ForbidHttpResult>> MoveAsync(
        Guid sessionId, ScheduleSessionRequest request, ClaimsPrincipal principal,
        GymTrackerDbContext db, TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var session = await FindSessionAsync(db, sessionId, cancellationToken);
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
            return CancelledSessionConflict();
        }
        if (session.CompletedWorkoutId is not null)
            return TypedResults.Conflict(new ApiErrorResponse("A completed session cannot be moved."));

        var displayTimezone = await FindProfileTimezoneAsync(db, session.OwnerUid, cancellationToken);
        if (displayTimezone is null)
        {
            return SessionNotFound();
        }
        var (startAtUtc, error) = ResolveStart(request.LocalStart, displayTimezone, timeProvider.GetUtcNow());
        if (error is not null)
        {
            return TypedResults.BadRequest(error);
        }
        if (request.ReminderLeadMinutes is < 0 or > 1440)
            return TypedResults.BadRequest(new ApiErrorResponse("Reminder lead must be between 0 and 1440 minutes."));
        if (request.ProgramVersionId is Guid movedVersionId)
        {
            var versionOwner = await db.ProgramVersions.AsNoTracking()
                .Where(v => v.Id == movedVersionId).Select(v => v.Program!.OwnerUid)
                .SingleOrDefaultAsync(cancellationToken);
            if (versionOwner is null)
                return TypedResults.BadRequest(new ApiErrorResponse("Program version not found."));
            if (versionOwner != session.OwnerUid)
                return TypedResults.Forbid();
        }

        var moved = await ActiveSession(db, session.Id, session.OwnerUid)
            .ExecuteUpdateAsync(s => s
                .SetProperty(x => x.ReminderSentAtUtc, x => x.StartAtUtc == startAtUtc ? x.ReminderSentAtUtc : null)
                .SetProperty(x => x.StartAtUtc, startAtUtc)
                .SetProperty(x => x.DisplayTimezone, displayTimezone)
                .SetProperty(x => x.ProgramVersionId, x => request.ProgramVersionId ?? x.ProgramVersionId)
                .SetProperty(x => x.ReminderLeadMinutes, x => request.ReminderLeadMinutes ?? x.ReminderLeadMinutes), cancellationToken);
        if (moved == 0)
        {
            // The conditional update prevents a move from overwriting a concurrent cancellation.
            return await FindSessionAsync(db, sessionId, cancellationToken) is null
                ? SessionNotFound()
                : CancelledSessionConflict();
        }

        var saved = await FindSessionAsync(db, session.Id, cancellationToken);
        return saved is null
            ? SessionNotFound()
            : TypedResults.Ok(ToResponse(saved, ProgressEndpoints.ResolveTimezone(displayTimezone)));
    }

    private static async Task<Results<Ok<ScheduledSessionResponse>, NotFound<ApiErrorResponse>, ForbidHttpResult>> CancelAsync(
        Guid sessionId, ClaimsPrincipal principal, GymTrackerDbContext db,
        TimeProvider timeProvider, CancellationToken cancellationToken)
    {
        var uid = principal.GetFirebaseUid()!;
        var cancelledAtUtc = timeProvider.GetUtcNow();
        await ActiveSession(db, sessionId, uid)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.CancelledAtUtc, cancelledAtUtc), cancellationToken);

        // Reload the saved state, including the original timestamp on repeat cancellation.
        var session = await FindSessionAsync(db, sessionId, cancellationToken);
        if (session is null)
        {
            return SessionNotFound();
        }
        if (!principal.IsOwner(session.OwnerUid))
        {
            return TypedResults.Forbid();
        }
        var zone = ProgressEndpoints.ResolveTimezone(
            await FindProfileTimezoneAsync(db, uid, cancellationToken));
        return TypedResults.Ok(ToResponse(session, zone));
    }

    private static Task<string?> FindProfileTimezoneAsync(GymTrackerDbContext db, string uid, CancellationToken cancellationToken) =>
        db.UserAccounts.Where(u => u.FirebaseUid == uid).Select(u => u.DisplayTimezone)
            .SingleOrDefaultAsync(cancellationToken);

    private static Task<ProfileReminderSettings?> FindProfileReminderSettingsAsync(
        GymTrackerDbContext db,
        string uid,
        CancellationToken cancellationToken) =>
        db.UserAccounts.AsNoTracking()
            .Where(u => u.FirebaseUid == uid)
            .Select(u => new ProfileReminderSettings(
                u.DisplayTimezone,
                u.WorkoutRemindersEnabled,
                u.DefaultReminderLeadMinutes))
            .SingleOrDefaultAsync(cancellationToken);

    private sealed record ProfileReminderSettings(
        string DisplayTimezone,
        bool WorkoutRemindersEnabled,
        int DefaultReminderLeadMinutes);

    private static Task<ScheduledSession?> FindSessionAsync(GymTrackerDbContext db, Guid id, CancellationToken cancellationToken) =>
        db.ScheduledSessions.AsNoTracking().SingleOrDefaultAsync(s => s.Id == id, cancellationToken);

    private static IQueryable<ScheduledSession> ActiveSession(GymTrackerDbContext db, Guid id, string ownerUid) =>
        db.ScheduledSessions.Where(s => s.Id == id && s.OwnerUid == ownerUid && s.CancelledAtUtc == null && s.CompletedWorkoutId == null);

    internal static (DateTimeOffset StartAtUtc, ApiErrorResponse? Error) ResolveStart(
        string? input, string timezone, DateTimeOffset now)
    {
        if (!DateTime.TryParseExact(input, LocalStartFormats, CultureInfo.InvariantCulture, DateTimeStyles.None, out var localStart))
        {
            return (default, new ApiErrorResponse("Local start must be an ISO date and time without a UTC offset."));
        }
        if (!TimeZoneInfo.TryFindSystemTimeZoneById(timezone, out var zone))
        {
            return (default, new ApiErrorResponse("The profile display timezone is not recognized."));
        }
        if (zone.IsInvalidTime(localStart))
        {
            localStart = new DateTime(localStart.Year, localStart.Month, localStart.Day,
                localStart.Hour, localStart.Minute, 0);
            for (var minute = 0; minute < 24 * 60 && zone.IsInvalidTime(localStart); minute++)
                localStart = localStart.AddMinutes(1);
        }
        if (zone.IsInvalidTime(localStart))
        {
            return (default, new ApiErrorResponse("Local start is outside the supported timezone range."));
        }

        var utc = zone.IsAmbiguousTime(localStart)
            ? new DateTimeOffset(localStart, zone.GetAmbiguousTimeOffsets(localStart).Max()).UtcDateTime
            : TimeZoneInfo.ConvertTimeToUtc(localStart, zone);
        if (utc == DateTime.MinValue || utc == DateTime.MaxValue)
        {
            return (default, new ApiErrorResponse("Local start is outside the supported UTC range."));
        }
        var start = new DateTimeOffset(utc);
        return start <= now
            ? (default, new ApiErrorResponse("Choose a start time in the future."))
            : (start, null);
    }

    internal static ScheduledSessionResponse ToResponse(ScheduledSession session, TimeZoneInfo timezone)
    {
        var local = TimeZoneInfo.ConvertTime(session.StartAtUtc, timezone).DateTime;
        return new ScheduledSessionResponse(session.Id, local, session.StartAtUtc, timezone.Id,
            session.CancelledAtUtc, session.ProgramVersionId, session.ReminderLeadMinutes, session.CompletedWorkoutId);
    }

    private static NotFound<ApiErrorResponse> SessionNotFound() =>
        TypedResults.NotFound(new ApiErrorResponse("Scheduled session not found."));

    private static Conflict<ApiErrorResponse> CancelledSessionConflict() =>
        TypedResults.Conflict(new ApiErrorResponse("A cancelled session cannot be moved."));
}

public sealed record ScheduleSessionRequest(string? LocalStart, Guid? ProgramVersionId = null, int? ReminderLeadMinutes = null);
public sealed record ScheduledSessionResponse(
    Guid Id, DateTime LocalStart, DateTimeOffset StartAtUtc, string DisplayTimezone, DateTimeOffset? CancelledAtUtc,
    Guid? ProgramVersionId, int ReminderLeadMinutes, Guid? CompletedWorkoutId);
public sealed record PlanCalendarResponse(
    string DisplayTimezone, DateTime LocalNow, IReadOnlyList<ScheduledSessionResponse> Sessions,
    IReadOnlyList<PlanWorkoutResponse> Workouts);
public sealed record PlanWorkoutResponse(
    Guid Id, DateTimeOffset PerformedAtUtc, DateTime LocalPerformedAt, Guid? ProgramVersionId);
