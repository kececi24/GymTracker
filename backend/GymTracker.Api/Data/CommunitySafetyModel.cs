using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Data;

public sealed class AppUserBlock
{
    public required string BlockerUid { get; init; }
    public required string BlockedUid { get; init; }
    public DateTimeOffset CreatedAtUtc { get; init; }
}

public sealed class CommunityTermsAcceptance
{
    public required string UserUid { get; init; }
    public required string Version { get; set; }
    public DateTimeOffset AcceptedAtUtc { get; set; }
}

internal static class CommunitySafetyModel
{
    // Bump whenever the community posting agreement changes.
    internal const string Version = "2026-12-22";

    internal static void Configure(ModelBuilder model)
    {
        var block = model.Entity<AppUserBlock>();
        block.ToTable("user_blocks", table => table.HasCheckConstraint("ck_user_blocks_distinct", "blocker_uid <> blocked_uid"));
        block.HasKey(x => new { x.BlockerUid, x.BlockedUid });
        block.Property(x => x.BlockerUid).HasColumnName("blocker_uid").HasMaxLength(128);
        block.Property(x => x.BlockedUid).HasColumnName("blocked_uid").HasMaxLength(128);
        block.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        block.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.BlockerUid).OnDelete(DeleteBehavior.Cascade);
        block.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.BlockedUid).OnDelete(DeleteBehavior.Cascade);
        block.HasIndex(x => x.BlockedUid);

        var terms = model.Entity<CommunityTermsAcceptance>();
        terms.ToTable("community_terms_acceptances");
        terms.HasKey(x => x.UserUid);
        terms.Property(x => x.UserUid).HasColumnName("user_uid").HasMaxLength(128);
        terms.Property(x => x.Version).HasColumnName("version").HasMaxLength(32);
        terms.Property(x => x.AcceptedAtUtc).HasColumnName("accepted_at_utc");
        terms.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.UserUid).OnDelete(DeleteBehavior.Cascade);
    }

    // A block is owned by its creator; interaction and content visibility stop in both directions.
    internal static IQueryable<string> HiddenPeers(this GymTrackerDbContext db, string uid) =>
        db.Set<AppUserBlock>().Where(b => b.BlockerUid == uid || b.BlockedUid == uid)
            .Select(b => b.BlockerUid == uid ? b.BlockedUid : b.BlockerUid);

    internal static Task<bool> AcceptedCommunityTermsAsync(this GymTrackerDbContext db, string uid, CancellationToken ct) =>
        db.Set<CommunityTermsAcceptance>().AnyAsync(t => t.UserUid == uid && t.Version == Version, ct);

    // Serialize a block against direct invitations and friend requests; IDs may contain punctuation.
    internal static Task LockCommunityPairAsync(this GymTrackerDbContext db, string a, string b, CancellationToken ct)
    {
        var (first, second) = FriendConnection.OrderPair(a, b);
        var key = $"gymvia:block:{first.Length}:{first}{second}";
        return db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock(hashtextextended({key}, 0))", ct);
    }
}
