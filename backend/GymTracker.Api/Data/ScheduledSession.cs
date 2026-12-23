using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class ScheduledSession
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; init; }
    public DateTimeOffset StartAtUtc { get; set; }
    public required string DisplayTimezone { get; set; }
    public DateTimeOffset? CancelledAtUtc { get; set; }
    public Guid? ProgramVersionId { get; set; }
    public int ReminderLeadMinutes { get; set; } = 30;
    public Guid? CompletedWorkoutId { get; set; }
    public DateTimeOffset? ReminderSentAtUtc { get; set; }
}

internal sealed class ScheduledSessionConfiguration : IEntityTypeConfiguration<ScheduledSession>
{
    public void Configure(EntityTypeBuilder<ScheduledSession> session)
    {
        session.ToTable("scheduled_sessions");
        session.HasKey(s => s.Id);
        session.Property(s => s.Id).HasColumnName("id");
        session.Property(s => s.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        session.Property(s => s.StartAtUtc).HasColumnName("start_at_utc");
        session.Property(s => s.DisplayTimezone).HasColumnName("display_timezone").HasMaxLength(64);
        session.Property(s => s.CancelledAtUtc).HasColumnName("cancelled_at_utc");
        session.Property(s => s.ProgramVersionId).HasColumnName("program_version_id");
        session.Property(s => s.ReminderLeadMinutes).HasColumnName("reminder_lead_minutes").HasDefaultValue(30).ValueGeneratedNever();
        session.Property(s => s.CompletedWorkoutId).HasColumnName("completed_workout_id");
        session.Property(s => s.ReminderSentAtUtc).HasColumnName("reminder_sent_at_utc");
        session.HasOne<ProgramVersion>().WithMany().HasForeignKey(s => s.ProgramVersionId).OnDelete(DeleteBehavior.Restrict);
        session.HasOne<WorkoutRecord>().WithMany().HasForeignKey(s => s.CompletedWorkoutId).OnDelete(DeleteBehavior.Restrict);
        session.HasOne<UserAccount>().WithMany().HasForeignKey(s => s.OwnerUid)
            .OnDelete(DeleteBehavior.Cascade);
        session.HasIndex(s => new { s.OwnerUid, s.StartAtUtc });
    }
}
