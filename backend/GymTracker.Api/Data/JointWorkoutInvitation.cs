using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class JointWorkoutInvitation
{
    public Guid Id { get; init; }
    public Guid ScheduledSessionId { get; init; }
    public required string InviteeUid { get; init; }
    public string Status { get; set; } = JointWorkoutInvitationStatus.Pending;
    public DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset? RespondedAtUtc { get; set; }

    /// <summary>
    /// Start time the invitee was last reminded about. A moved session no longer matches it, so the invitee
    /// is reminded again without the scheduling endpoints having to reset anything.
    /// </summary>
    public DateTimeOffset? RemindedForStartAtUtc { get; set; }
}

public static class JointWorkoutInvitationStatus
{
    public const string Pending = "pending";
    public const string Accepted = "accepted";
    public const string Declined = "declined";
}

internal sealed class JointWorkoutInvitationConfiguration : IEntityTypeConfiguration<JointWorkoutInvitation>
{
    public void Configure(EntityTypeBuilder<JointWorkoutInvitation> invitation)
    {
        invitation.ToTable("joint_workout_invitations", table =>
            table.HasCheckConstraint(
                "ck_joint_workout_invitations_status",
                "status IN ('pending', 'accepted', 'declined')"));
        invitation.HasKey(x => x.Id);
        invitation.Property(x => x.Id).HasColumnName("id");
        invitation.Property(x => x.ScheduledSessionId).HasColumnName("scheduled_session_id");
        invitation.Property(x => x.InviteeUid).HasColumnName("invitee_uid").HasMaxLength(128).IsRequired();
        invitation.Property(x => x.Status).HasColumnName("status").HasMaxLength(16).IsRequired();
        invitation.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        invitation.Property(x => x.RespondedAtUtc).HasColumnName("responded_at_utc");
        invitation.Property(x => x.RemindedForStartAtUtc).HasColumnName("reminded_for_start_at_utc");
        invitation.HasOne<ScheduledSession>().WithMany().HasForeignKey(x => x.ScheduledSessionId)
            .OnDelete(DeleteBehavior.Cascade);
        invitation.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.InviteeUid)
            .OnDelete(DeleteBehavior.Cascade);
        invitation.HasIndex(x => new { x.ScheduledSessionId, x.InviteeUid }).IsUnique();
        invitation.HasIndex(x => new { x.InviteeUid, x.CreatedAtUtc });
    }
}
