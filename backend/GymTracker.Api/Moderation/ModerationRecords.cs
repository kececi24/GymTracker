using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Moderation;

// Evidence is deliberately metadata-only. Never copy source text, pictures, prompts, or reason notes.
internal sealed class ModerationReport
{
    public Guid Id { get; init; }
    public required string ReporterUid { get; init; }
    public required string SubjectUid { get; init; }
    public required string Source { get; init; }
    public required string TargetType { get; init; }
    public required string TargetId { get; init; }
    public Guid? GroupId { get; init; }
    public required string Reason { get; init; }
    public DateTimeOffset? TargetCreatedAtUtc { get; init; }
    public string? CoachPurpose { get; init; }
    public required DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
    public string Status { get; set; } = "open";
    public string? Assignee { get; set; }
    public string? Disposition { get; set; }
    public string? DecisionReason { get; set; }
    public int Version { get; set; } = 1;
}

internal sealed class ModerationAudit
{
    public Guid Id { get; init; }
    public Guid? ReportId { get; init; }
    public required string ActorUid { get; init; }
    public required string Action { get; init; }
    public required DateTimeOffset OccurredAtUtc { get; init; }
    public string? PreviousStatus { get; init; }
    public string? Status { get; init; }
    public string? PreviousAssignee { get; init; }
    public string? Assignee { get; init; }
    public string? Disposition { get; init; }
    public required string Reason { get; init; }
}

internal static class ModerationModel
{
    internal const string UniqueReportIndex = "ux_moderation_reports_reporter_target";

    internal static void Configure(ModelBuilder model)
    {
        var report = model.Entity<ModerationReport>();
        report.ToTable("moderation_reports");
        report.HasKey(x => x.Id);
        report.Property(x => x.ReporterUid).HasMaxLength(128);
        report.Property(x => x.SubjectUid).HasMaxLength(128);
        report.Property(x => x.Source).HasMaxLength(8);
        report.Property(x => x.TargetType).HasMaxLength(16);
        report.Property(x => x.TargetId).HasMaxLength(128);
        report.Property(x => x.Reason).HasMaxLength(20);
        report.Property(x => x.CoachPurpose).HasMaxLength(32);
        report.Property(x => x.Status).HasMaxLength(16);
        report.Property(x => x.Assignee).HasMaxLength(128);
        report.Property(x => x.Disposition).HasMaxLength(16);
        report.Property(x => x.DecisionReason).HasMaxLength(24);
        report.Property(x => x.Version).IsConcurrencyToken();
        report.HasIndex(x => new { x.ReporterUid, x.TargetType, x.TargetId })
            .IsUnique().HasDatabaseName(UniqueReportIndex);
        report.HasIndex(x => x.CreatedAtUtc);
        report.HasIndex(x => new { x.Status, x.Source, x.CreatedAtUtc });
        report.HasIndex(x => x.Assignee);
        // Delete cases containing a reference to a deleted user's data. The operational
        // audit stands separately and deliberately has no target or reporter identities.
        report.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.ReporterUid).OnDelete(DeleteBehavior.Cascade);
        report.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.SubjectUid).OnDelete(DeleteBehavior.Cascade);

        var audit = model.Entity<ModerationAudit>();
        audit.ToTable("moderation_audits");
        audit.HasKey(x => x.Id);
        audit.Property(x => x.ActorUid).HasMaxLength(128);
        audit.Property(x => x.Action).HasMaxLength(24);
        audit.Property(x => x.PreviousStatus).HasMaxLength(16);
        audit.Property(x => x.Status).HasMaxLength(16);
        audit.Property(x => x.PreviousAssignee).HasMaxLength(128);
        audit.Property(x => x.Assignee).HasMaxLength(128);
        audit.Property(x => x.Disposition).HasMaxLength(16);
        audit.Property(x => x.Reason).HasMaxLength(24);
        audit.HasIndex(x => x.OccurredAtUtc);
        audit.HasIndex(x => new { x.ReportId, x.OccurredAtUtc });
    }
}
