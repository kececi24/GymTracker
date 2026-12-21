using System.Security.Claims;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Endpoints;

public static class GroupChatEndpoints
{
    public sealed record CreateGroup(string? Name);
    public sealed record ChangeMember(string? UserUid, bool? Include);
    public sealed record SendMessage(string? Text);

    public static void MapGroupChatEndpoints(this IEndpointRouteBuilder app)
    {
        var groups = app.MapGroup("/api/friend-groups").RequireAuthorization();
        groups.MapGet("", ListAsync);
        groups.MapPost("", CreateAsync);
        groups.MapPut("/{id:guid}/members", UpdateAsync);
        groups.MapGet("/{id:guid}/messages", ReadAsync);
        groups.MapPost("/{id:guid}/messages", PostAsync);
    }

    private static IQueryable<FriendGroup> Visible(GymTrackerDbContext db, string uid)
    {
        var hidden = db.HiddenPeers(uid);
        return db.Set<FriendGroup>().Where(g => g.Members.Any(m => m.UserUid == uid) && !hidden.Contains(g.CreatorUid));
    }

    private static async Task<IResult> ListAsync(ClaimsPrincipal user, GymTrackerDbContext db, CancellationToken ct)
    {
        var uid = user.GetFirebaseUid()!;
        var hidden = db.HiddenPeers(uid);
        return Results.Ok(await Visible(db, uid).OrderBy(g => g.Name).ThenBy(g => g.Id)
            .Select(g => new
            {
                g.Id,
                g.Name,
                g.CreatorUid,
                Members = g.Members.Where(m => !hidden.Contains(m.UserUid)).OrderBy(m => m.User.DisplayName)
                    .Select(m => new { m.UserUid, m.User.DisplayName }).ToList()
            }).ToListAsync(ct));
    }

    private static async Task<IResult> CreateAsync(CreateGroup input, ClaimsPrincipal user,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken ct)
    {
        var name = input.Name?.Trim();
        if (string.IsNullOrEmpty(name) || name.Length > 80 || name.Any(char.IsControl))
            return Results.BadRequest(new ApiErrorResponse("Enter a group name up to 80 characters."));
        var uid = user.GetFirebaseUid()!;
        if (!await db.AcceptedCommunityTermsAsync(uid, ct)) return TermsRequired();
        await UserAccountPersistence.EnsureExistsAsync(db, user, clock.GetUtcNow(), ct);
        var group = new FriendGroup { Id = Guid.NewGuid(), CreatorUid = uid, Name = name };
        group.Members.Add(new GroupMember { UserUid = uid });
        db.Add(group);
        await db.SaveChangesAsync(ct);
        return Results.Ok(new { group.Id });
    }

    // Serialize membership changes and sends so a removal cannot race a checked write.
    private static Task<FriendGroup?> LockAsync(Guid id, GymTrackerDbContext db, CancellationToken ct) =>
        db.Set<FriendGroup>().FromSqlInterpolated($"""
            SELECT * FROM friend_groups WHERE "Id" = {id} FOR UPDATE
            """).SingleOrDefaultAsync(ct);

    private static async Task<IResult> UpdateAsync(Guid id, ChangeMember input, ClaimsPrincipal user,
        GymTrackerDbContext db, CancellationToken ct)
    {
        var uid = user.GetFirebaseUid()!;
        var target = input.UserUid;
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        var group = await LockAsync(id, db, ct);
        if (group?.CreatorUid != uid) return Results.NotFound();
        if (string.IsNullOrWhiteSpace(target) || target.Length > 128 || target.Any(char.IsControl)
            || target == uid || input.Include is null)
            return Results.BadRequest(new ApiErrorResponse("Select another member."));

        var member = db.Set<GroupMember>().Where(m => m.GroupId == id && m.UserUid == target);
        if (!input.Include.Value)
        {
            await member.ExecuteDeleteAsync(ct);
        }
        else if (!await member.AnyAsync(ct))
        {
            await db.LockCommunityPairAsync(uid, target, ct);
            if (await db.HiddenPeers(uid).ContainsAsync(target, ct))
                return Results.BadRequest(new ApiErrorResponse("Only available friends can join."));
            var (first, second) = FriendConnection.OrderPair(uid, target);
            if (!await db.FriendConnections.AnyAsync(f => f.FirstUid == first && f.SecondUid == second
                && f.Status == FriendConnectionStatus.Accepted, ct))
                return Results.BadRequest(new ApiErrorResponse("Only accepted friends can join."));
            db.Add(new GroupMember { GroupId = id, UserUid = target });
            await db.SaveChangesAsync(ct);
        }
        await transaction.CommitAsync(ct);
        return Results.NoContent();
    }

    private static async Task<IResult> ReadAsync(Guid id, long? before, long? after, int? limit,
        ClaimsPrincipal user, GymTrackerDbContext db, HttpResponse response, CancellationToken ct)
    {
        response.Headers.CacheControl = "no-store";
        if (limit is < 1 or > 100 || before is <= 0 || after is <= 0 || (after != null && before != null))
            return Results.BadRequest(new ApiErrorResponse("Provide one cursor and a page size from 1 to 100."));
        var uid = user.GetFirebaseUid()!;
        var visible = Visible(db, uid).Where(g => g.Id == id);
        if (!await visible.AnyAsync(ct)) return Results.NotFound();

        var hidden = db.HiddenPeers(uid);
        var messages = db.Set<GroupMessage>().Where(m => m.GroupId == id && visible.Any() && !hidden.Contains(m.SenderUid));
        if (before.HasValue) messages = messages.Where(m => m.Id < before.Value);
        if (after.HasValue) messages = messages.Where(m => m.Id > after.Value);
        var ordered = after.HasValue ? messages.OrderBy(m => m.Id) : messages.OrderByDescending(m => m.Id);
        var page = await ordered.Take(limit ?? 30)
            .Select(m => new { m.Id, m.Text, m.SenderUid, m.Sender.DisplayName, m.SentAtUtc })
            .ToListAsync(ct);
        return Results.Ok(page);
    }

    private static async Task<IResult> PostAsync(Guid id, SendMessage input, ClaimsPrincipal user,
        GymTrackerDbContext db, TimeProvider clock, CancellationToken ct)
    {
        var uid = user.GetFirebaseUid()!;
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        if (await LockAsync(id, db, ct) is null || !await Visible(db, uid).AnyAsync(g => g.Id == id, ct))
            return Results.NotFound();
        if (!await db.AcceptedCommunityTermsAsync(uid, ct)) return TermsRequired();
        var text = input.Text?.Trim();
        if (string.IsNullOrEmpty(text) || text.Length > 2000 || text.Contains('\0'))
            return Results.BadRequest(new ApiErrorResponse("Enter a message up to 2000 characters."));
        var message = new GroupMessage
        {
            GroupId = id,
            SenderUid = uid,
            Text = text,
            SentAtUtc = clock.GetUtcNow()
        };
        db.Add(message);
        await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return Results.Ok(new { message.Id });
    }

    private static IResult TermsRequired() => Results.Json(
        new ApiErrorResponse("Accept the current community terms before posting."),
        statusCode: StatusCodes.Status428PreconditionRequired);
}
