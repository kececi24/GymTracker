using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public enum FriendConnectionStatus { Pending, Accepted, Rejected }

public sealed class FriendConnection
{
    public Guid Id { get; init; }
    public required string FirstUid { get; init; }
    public required string SecondUid { get; init; }
    public bool RequestedByFirst { get; init; }
    public FriendConnectionStatus Status { get; set; }
    public DateTimeOffset RequestedAtUtc { get; init; }
    public UserAccount FirstUser { get; init; } = null!;
    public UserAccount SecondUser { get; init; } = null!;

    internal static (string First, string Second) OrderPair(string left, string right) =>
        string.CompareOrdinal(left, right) < 0 ? (left, right) : (right, left);
}

internal sealed class FriendConnectionConfiguration : IEntityTypeConfiguration<FriendConnection>
{
    public void Configure(EntityTypeBuilder<FriendConnection> connection)
    {
        connection.ToTable("friend_connections", table =>
        {
            table.HasCheckConstraint("ck_friend_connections_distinct_users", "first_uid <> second_uid");
            table.HasCheckConstraint("ck_friend_connections_status", "status IN ('Pending', 'Accepted', 'Rejected')");
        });
        connection.HasKey(x => x.Id);
        connection.Property(x => x.Id).HasColumnName("id");
        connection.Property(x => x.FirstUid).HasColumnName("first_uid").HasMaxLength(128);
        connection.Property(x => x.SecondUid).HasColumnName("second_uid").HasMaxLength(128);
        connection.Property(x => x.RequestedByFirst).HasColumnName("requested_by_first");
        connection.Property(x => x.Status).HasColumnName("status").HasConversion<string>().HasMaxLength(16);
        connection.Property(x => x.RequestedAtUtc).HasColumnName("requested_at_utc");
        connection.HasOne(x => x.FirstUser).WithMany().HasForeignKey(x => x.FirstUid)
            .OnDelete(DeleteBehavior.Cascade);
        connection.HasOne(x => x.SecondUser).WithMany().HasForeignKey(x => x.SecondUid)
            .OnDelete(DeleteBehavior.Cascade);
        connection.HasIndex(x => new { x.FirstUid, x.SecondUid }).IsUnique().HasFilter("status <> 'Rejected'");
    }
}

public sealed class WorkoutShare
{
    public Guid Id { get; init; }
    public Guid WorkoutId { get; init; }
    public Guid FriendConnectionId { get; init; }
    public required string RecipientUid { get; init; }
    public DateTimeOffset SharedAtUtc { get; init; }
    public DateTimeOffset? RevokedAtUtc { get; set; }
    public WorkoutRecord Workout { get; init; } = null!;
    public FriendConnection Connection { get; init; } = null!;
    public UserAccount Recipient { get; init; } = null!;
}

internal sealed class WorkoutShareConfiguration : IEntityTypeConfiguration<WorkoutShare>
{
    public void Configure(EntityTypeBuilder<WorkoutShare> share)
    {
        share.ToTable("workout_shares");
        share.HasKey(x => x.Id);
        share.Property(x => x.Id).HasColumnName("id");
        share.Property(x => x.WorkoutId).HasColumnName("workout_id");
        share.Property(x => x.FriendConnectionId).HasColumnName("friend_connection_id");
        share.Property(x => x.RecipientUid).HasColumnName("recipient_uid").HasMaxLength(128);
        share.Property(x => x.SharedAtUtc).HasColumnName("shared_at_utc");
        share.Property(x => x.RevokedAtUtc).HasColumnName("revoked_at_utc");
        share.HasOne(x => x.Workout).WithMany().HasForeignKey(x => x.WorkoutId).OnDelete(DeleteBehavior.Cascade);
        share.HasOne(x => x.Connection).WithMany().HasForeignKey(x => x.FriendConnectionId)
            .OnDelete(DeleteBehavior.Cascade);
        share.HasOne(x => x.Recipient).WithMany().HasForeignKey(x => x.RecipientUid).OnDelete(DeleteBehavior.Cascade);
        share.HasIndex(x => new { x.WorkoutId, x.RecipientUid }).IsUnique().HasFilter("revoked_at_utc IS NULL");
    }
}
