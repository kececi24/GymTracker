using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class UserGoal
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; init; }
    public required string GoalType { get; set; }
    public required string Title { get; set; }
    public string? TargetMetric { get; set; }
    public DateOnly? TargetDate { get; set; }
    public bool IsPrimary { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
}

public sealed class UserGoalConfiguration : IEntityTypeConfiguration<UserGoal>
{
    public void Configure(EntityTypeBuilder<UserGoal> builder)
    {
        builder.ToTable("user_goals", table =>
        {
            table.HasCheckConstraint(
                "chk_user_goals_goal_type",
                "goal_type IN ('Strength', 'Hypertrophy', 'Endurance', 'FatLoss', 'OverallFitness')");
        });

        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).HasColumnName("id");
        builder.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128).IsRequired();
        builder.Property(x => x.GoalType).HasColumnName("goal_type").HasMaxLength(32).IsRequired();
        builder.Property(x => x.Title).HasColumnName("title").HasMaxLength(64).IsRequired();
        builder.Property(x => x.TargetMetric).HasColumnName("target_metric").HasMaxLength(120);
        builder.Property(x => x.TargetDate).HasColumnName("target_date");
        builder.Property(x => x.IsPrimary).HasColumnName("is_primary").HasDefaultValue(false).ValueGeneratedNever();
        builder.Property(x => x.IsActive).HasColumnName("is_active").HasDefaultValue(true).ValueGeneratedNever();
        builder.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        builder.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");

        builder.HasOne<UserAccount>()
            .WithMany()
            .HasForeignKey(x => x.OwnerUid)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(x => new { x.OwnerUid, x.IsActive, x.UpdatedAtUtc });
        builder.HasIndex(x => x.OwnerUid)
            .HasDatabaseName("IX_user_goals_owner_primary")
            .IsUnique()
            .HasFilter("is_primary = TRUE");
    }
}
