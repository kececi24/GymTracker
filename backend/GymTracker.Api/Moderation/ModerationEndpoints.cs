using System.Globalization;
using System.Security.Claims;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Npgsql;

namespace GymTracker.Api.Moderation;

internal static class ModerationEndpoints
{
    private const string UserTarget = "user";
    private const string GroupMessageTarget = "groupMessage";
    private const string CoachTarget = "coachResponse";
    private static readonly string[] ReportReasons = ["harassment", "spam", "inappropriate", "unsafe", "other"];
    private static readonly string[] Sources = ["ugc", "coach"];
    private static readonly string[] Statuses = ["open", "inReview", "resolved", "escalated"];
    private static readonly string[] Dispositions = ["noAction", "contentAction", "userAction", "escalate"];
    private static readonly string[] DecisionReasons =
        ["triage", "assignment", "policyViolation", "noViolation", "duplicate", "insufficientEvidence", "safetyEscalation", "other"];

    public static void MapGymTrackerModeration(this IEndpointRouteBuilder app)
    {
        app.MapPost("/api/moderation/reports", SubmitAsync)
            .RequireAuthorization(ModerationServiceExtensions.SubmitPolicy);

        var staff = app.MapGroup("/api/admin/moderation")
            .RequireAuthorization(ModerationServiceExtensions.ReadPolicy);
        staff.MapGet("/permissions", (ClaimsPrincipal user, HttpResponse response, IOptions<ModerationOptions> options) =>
        {
            NoStore(response);
            return Results.Ok(new { canModerate = options.Value.CanModerate(ModerationServiceExtensions.Uid(user)) });
        });
        staff.MapGet("/assignees", (HttpResponse response, IOptions<ModerationOptions> options) =>
        {
            NoStore(response);
            return Results.Ok(new
            {
                items = options.Value.ModeratorUids.Distinct(StringComparer.Ordinal)
                    .Order(StringComparer.Ordinal).Select(id => new { id })
            });
        }).RequireAuthorization(ModerationServiceExtensions.ModeratePolicy);
        staff.MapGet("/reports", ListAsync);
        staff.MapGet("/reports/{id:guid}", DetailAsync);
        staff.MapGet("/reports/{id:guid}/preview", PreviewAsync)
            .RequireAuthorization(ModerationServiceExtensions.ModeratePolicy);
        staff.MapPatch("/reports/{id:guid}", ChangeAsync)
            .RequireAuthorization(ModerationServiceExtensions.ModeratePolicy);
    }

    private sealed record SubmitReport(string? TargetType, string? TargetId, Guid? GroupId, string? Reason);
    private sealed record PatchReport(
        int Version, string? Status, string? Assignee, bool? Unassign, string? Disposition, string? DecisionReason);
    private sealed record TargetMetadata(string SubjectUid, string TargetId, DateTimeOffset? Time, string? Purpose);

    private static async Task<IResult> SubmitAsync(
        SubmitReport input, ClaimsPrincipal user, HttpResponse response, GymTrackerDbContext db,
        IOptions<ModerationOptions> options, TimeProvider clock, CancellationToken ct)
    {
        NoStore(response);
        var uid = ModerationServiceExtensions.Uid(user);
        if (!ReportReasons.Contains(input.Reason, StringComparer.Ordinal) ||
            input.GroupId == Guid.Empty ||
            input.TargetType is not (GroupMessageTarget or UserTarget or CoachTarget))
            return Bad("Choose a supported report target and reason.");

        var target = await GetTargetAsync(input, uid, db, ct);
        if (target is null)
            return Results.NotFound();

        var now = clock.GetUtcNow();
        var reports = db.Set<ModerationReport>();
        var matching = reports.Where(x => x.ReporterUid == uid && x.TargetType == input.TargetType && x.TargetId == target.TargetId);
        var cutoff = now.AddDays(-options.Value.ReportRetentionDays);
        var previous = await matching.Where(x => x.CreatedAtUtc > cutoff).Select(x => (Guid?)x.Id).SingleOrDefaultAsync(ct);
        if (previous is Guid previousId)
            return Results.Ok(new { id = previousId });
        await matching.Where(x => x.CreatedAtUtc <= cutoff).ExecuteDeleteAsync(ct);

        var report = new ModerationReport
        {
            Id = Guid.NewGuid(),
            ReporterUid = uid,
            SubjectUid = target.SubjectUid,
            Source = input.TargetType == CoachTarget ? "coach" : "ugc",
            TargetType = input.TargetType,
            TargetId = target.TargetId,
            GroupId = input.GroupId,
            Reason = input.Reason!,
            TargetCreatedAtUtc = target.Time,
            CoachPurpose = target.Purpose,
            CreatedAtUtc = now,
            UpdatedAtUtc = now
        };
        db.Add(report);
        try
        {
            await db.SaveChangesAsync(ct);
        }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException
        { SqlState: PostgresErrorCodes.UniqueViolation, ConstraintName: ModerationModel.UniqueReportIndex })
        {
            var concurrent = await matching.Select(x => (Guid?)x.Id).SingleOrDefaultAsync(ct);
            return concurrent is Guid id ? Results.Ok(new { id }) : Results.Conflict();
        }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException
        { SqlState: PostgresErrorCodes.ForeignKeyViolation, TableName: "moderation_reports" })
        {
            // The reporter or subject may have been erased after the read.
            return Results.NotFound();
        }
        return Results.Json(new { id = report.Id }, statusCode: StatusCodes.Status201Created);
    }

    private static async Task<TargetMetadata?> GetTargetAsync(
        SubmitReport input, string uid, GymTrackerDbContext db, CancellationToken ct)
    {
        // Match the visibility boundary for group messages, not merely existence in the database.
        var hidden = db.HiddenPeers(uid);
        var visible = db.Set<FriendGroup>()
            .Where(g => g.Members.Any(m => m.UserUid == uid) && !hidden.Contains(g.CreatorUid));
        if (input.TargetType == GroupMessageTarget && input.GroupId is Guid groupId &&
            long.TryParse(input.TargetId, NumberStyles.None, CultureInfo.InvariantCulture, out var messageId) && messageId > 0)
        {
            var groupMessage = await db.Set<GroupMessage>().AsNoTracking()
                .Where(m => m.Id == messageId && m.GroupId == groupId && m.SenderUid != uid &&
                    !hidden.Contains(m.SenderUid) && visible.Any(g => g.Id == m.GroupId))
                .Select(m => new { m.SenderUid, m.SentAtUtc }).SingleOrDefaultAsync(ct);
            return groupMessage is null ? null :
                new TargetMetadata(groupMessage.SenderUid, messageId.ToString(CultureInfo.InvariantCulture), groupMessage.SentAtUtc, null);
        }
        if (input.TargetType == UserTarget && ModerationServiceExtensions.IsValidUid(input.TargetId) && input.TargetId != uid)
        {
            var subject = input.TargetId!;
            var eligible = input.GroupId is Guid contextGroup
                ? await visible.AnyAsync(g => g.Id == contextGroup && !hidden.Contains(subject) &&
                    g.Members.Any(m => m.UserUid == subject), ct)
                : await db.FriendConnections.AnyAsync(f =>
                    ((f.FirstUid == uid && f.SecondUid == subject) || (f.SecondUid == uid && f.FirstUid == subject)) &&
                    (f.Status == FriendConnectionStatus.Pending || f.Status == FriendConnectionStatus.Accepted), ct) ||
                  await db.Set<AppUserBlock>().AnyAsync(b => b.BlockerUid == uid && b.BlockedUid == subject, ct);
            return eligible ? new TargetMetadata(subject, subject, null, null) : null;
        }
        if (input.TargetType == CoachTarget && input.GroupId is null &&
            Guid.TryParseExact(input.TargetId, "D", out var replyId) && replyId != Guid.Empty)
        {
            var reply = await (from message in db.CoachMessages.AsNoTracking()
                               join conversation in db.CoachConversations.AsNoTracking() on message.ConversationId equals conversation.Id
                               where message.Id == replyId && message.Role == "assistant" && conversation.OwnerUid == uid
                               select new { message.CreatedAtUtc, conversation.Purpose }).SingleOrDefaultAsync(ct);
            return reply is null ? null : new TargetMetadata(uid, replyId.ToString("D"), reply.CreatedAtUtc, reply.Purpose);
        }
        return null;
    }

    private static async Task<IResult> ListAsync(
        string? source, string? status, string? assignee, int? limit, int? offset,
        ClaimsPrincipal user, HttpResponse response, GymTrackerDbContext db,
        IOptions<ModerationOptions> options, TimeProvider clock, CancellationToken ct)
    {
        NoStore(response);
        if ((source is not null && !Sources.Contains(source, StringComparer.Ordinal)) ||
            (status is not null && !Statuses.Contains(status, StringComparer.Ordinal)) ||
            (assignee is not null && !ModerationServiceExtensions.IsValidUid(assignee)) ||
            limit is < 1 or > 100 || offset is < 0 or > 10000)
            return Bad("Use a supported queue filter, limit (1–100), and offset (0–10000).");
        var now = clock.GetUtcNow();
        var query = Active(db, now, options.Value).AsNoTracking();
        if (source is not null) query = query.Where(x => x.Source == source);
        if (status is not null) query = query.Where(x => x.Status == status);
        if (assignee is not null) query = query.Where(x => x.Assignee == assignee);
        var total = await query.CountAsync(ct);
        var items = await query.OrderByDescending(x => x.CreatedAtUtc).ThenBy(x => x.Id)
            .Skip(offset ?? 0).Take(limit ?? 30).ToListAsync(ct);
        AddReadAudit(db, user, now, "queueRead", null);
        await db.SaveChangesAsync(ct);
        return Results.Ok(new { items = items.Select(ToView), total });
    }

    private static async Task<IResult> DetailAsync(
        Guid id, ClaimsPrincipal user, HttpResponse response, GymTrackerDbContext db,
        IOptions<ModerationOptions> options, TimeProvider clock, CancellationToken ct)
    {
        NoStore(response);
        var now = clock.GetUtcNow();
        var report = await Active(db, now, options.Value).AsNoTracking().SingleOrDefaultAsync(x => x.Id == id, ct);
        if (report is null) return Results.NotFound();
        AddReadAudit(db, user, now, "caseRead", id);
        await db.SaveChangesAsync(ct);
        return Results.Ok(ToView(report));
    }

    private static async Task<IResult> PreviewAsync(
        Guid id, ClaimsPrincipal user, HttpResponse response, GymTrackerDbContext db,
        IOptions<ModerationOptions> options, TimeProvider clock, CancellationToken ct)
    {
        NoStore(response);
        var now = clock.GetUtcNow();
        var target = await Active(db, now, options.Value).AsNoTracking()
            .Where(x => x.Id == id && x.TargetType == GroupMessageTarget)
            .Select(x => new { x.TargetId, x.GroupId, x.SubjectUid }).SingleOrDefaultAsync(ct);
        if (target is null || !long.TryParse(target.TargetId, NumberStyles.None, CultureInfo.InvariantCulture, out var messageId))
            return Results.NotFound();
        var selectedText = await db.Set<GroupMessage>().AsNoTracking()
            .Where(m => m.Id == messageId && m.GroupId == target.GroupId && m.SenderUid == target.SubjectUid)
            .Select(m => m.Text).SingleOrDefaultAsync(ct);
        if (selectedText is null) return Results.NotFound();
        AddReadAudit(db, user, now, "previewRead", id);
        await db.SaveChangesAsync(ct);
        return Results.Ok(ModerationPreview.Redact(selectedText));
    }

    private static async Task<IResult> ChangeAsync(
        Guid id, PatchReport input, ClaimsPrincipal user, HttpResponse response, GymTrackerDbContext db,
        IOptions<ModerationOptions> options, TimeProvider clock, CancellationToken ct)
    {
        NoStore(response);
        if (input.Version < 1 ||
            (input.Status is not null && !Statuses.Contains(input.Status, StringComparer.Ordinal)) ||
            (input.Assignee is not null && (input.Unassign == true || !options.Value.CanModerate(input.Assignee))) ||
            (input.Disposition is not null && !Dispositions.Contains(input.Disposition, StringComparer.Ordinal)) ||
            !DecisionReasons.Contains(input.DecisionReason, StringComparer.Ordinal))
            return Bad("Provide a valid version and supported status, assignee, disposition, and decision reason.");
        var now = clock.GetUtcNow();
        var report = await Active(db, now, options.Value).SingleOrDefaultAsync(x => x.Id == id, ct);
        if (report is null) return Results.NotFound();
        if (report.Version != input.Version)
            return Results.Conflict(new { message = "Reload this report before changing it." });
        var status = input.Status ?? report.Status;
        var assignee = input.Unassign == true ? null : input.Assignee ?? report.Assignee;
        var statusChanged = status != report.Status;
        if (report.Status == "resolved" ||
            (!statusChanged && assignee == report.Assignee) ||
            (statusChanged && !CanTransition(report.Status, status)))
            return Bad("This case has no supported change in its current state.");
        if (!statusChanged && input.Disposition is not null)
            return Bad("Change the status to record a disposition.");
        if (statusChanged && (status switch
        {
            "escalated" => input.Disposition != "escalate",
            "resolved" => input.Disposition is null or "escalate",
            _ => input.Disposition is not null
        }))
            return Bad("Resolution and escalation require a corresponding disposition.");
        if (statusChanged && (status is "resolved" or "escalated") && (input.DecisionReason is "triage" or "assignment"))
            return Bad("Choose a reason for the decision.");
        // A disposition is an auditable staff decision, not an automatic ban, content takedown, or provider call.
        var newDisposition = statusChanged ? input.Disposition : report.Disposition;
        db.Add(new ModerationAudit
        {
            Id = Guid.NewGuid(),
            ReportId = id,
            ActorUid = ModerationServiceExtensions.Uid(user),
            Action = "caseUpdated",
            PreviousStatus = report.Status,
            Status = status,
            PreviousAssignee = report.Assignee,
            Assignee = assignee,
            Disposition = newDisposition,
            Reason = input.DecisionReason!,
            OccurredAtUtc = now
        });
        report.Status = status;
        report.Assignee = assignee;
        report.Disposition = newDisposition;
        if (statusChanged) report.DecisionReason = input.DecisionReason;
        report.Version++;
        report.UpdatedAtUtc = now;
        try
        {
            await db.SaveChangesAsync(ct);
        }
        catch (DbUpdateConcurrencyException)
        {
            return Results.Conflict(new { message = "Reload this report before changing it." });
        }
        return Results.Ok(ToView(report));
    }

    private static bool CanTransition(string from, string to) => (from, to) is
        ("open", "inReview") or ("inReview", "resolved") or ("inReview", "escalated") or ("escalated", "inReview");

    private static IQueryable<ModerationReport> Active(
        GymTrackerDbContext db, DateTimeOffset now, ModerationOptions options)
    {
        var cutoff = now.AddDays(-options.ReportRetentionDays);
        return db.Set<ModerationReport>().Where(x => x.CreatedAtUtc > cutoff);
    }

    private static object ToView(ModerationReport x) => new
    {
        x.Id,
        x.Source,
        x.TargetType,
        x.TargetId,
        x.GroupId,
        x.Reason,
        x.CreatedAtUtc,
        x.TargetCreatedAtUtc,
        x.CoachPurpose,
        x.Status,
        x.Assignee,
        x.Disposition,
        x.DecisionReason,
        x.UpdatedAtUtc,
        x.Version
    };

    private static void AddReadAudit(
        GymTrackerDbContext db, ClaimsPrincipal user, DateTimeOffset utcNow, string action, Guid? reportId) =>
        db.Add(new ModerationAudit
        {
            Id = Guid.NewGuid(),
            ReportId = reportId,
            ActorUid = ModerationServiceExtensions.Uid(user),
            Action = action,
            Reason = "caseReview",
            OccurredAtUtc = utcNow
        });

    private static void NoStore(HttpResponse response) => response.Headers.CacheControl = "no-store";
    private static IResult Bad(string message) => Results.BadRequest(new { message });
}
