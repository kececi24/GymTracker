using GymTracker.Api.Moderation;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Data;

public sealed class GymTrackerDbContext(DbContextOptions<GymTrackerDbContext> options)
    : DbContext(options)
{
    public DbSet<UserAccount> UserAccounts => Set<UserAccount>();
    public DbSet<WeightMeasurement> WeightMeasurements => Set<WeightMeasurement>();
    public DbSet<UserGoal> UserGoals => Set<UserGoal>();
    public DbSet<Exercise> Exercises => Set<Exercise>();
    public DbSet<ProgramTemplate> ProgramTemplates => Set<ProgramTemplate>();
    public DbSet<ProgramTemplateExercise> ProgramTemplateExercises => Set<ProgramTemplateExercise>();
    public DbSet<TrainingProgram> TrainingPrograms => Set<TrainingProgram>();
    public DbSet<ProgramVersion> ProgramVersions => Set<ProgramVersion>();
    public DbSet<ProgramVersionExercise> ProgramVersionExercises => Set<ProgramVersionExercise>();
    public DbSet<ProgramImportOperation> ProgramImportOperations => Set<ProgramImportOperation>();
    public DbSet<WorkoutRecord> WorkoutRecords => Set<WorkoutRecord>();
    public DbSet<WorkoutSet> WorkoutSets => Set<WorkoutSet>();
    public DbSet<WorkoutSyncOperation> WorkoutSyncOperations => Set<WorkoutSyncOperation>();
    public DbSet<TransformationPhotoRecord> TransformationPhotos => Set<TransformationPhotoRecord>();
    public DbSet<ScheduledSession> ScheduledSessions => Set<ScheduledSession>();
    public DbSet<JointWorkoutInvitation> JointWorkoutInvitations => Set<JointWorkoutInvitation>();
    public DbSet<FriendConnection> FriendConnections => Set<FriendConnection>();
    public DbSet<WorkoutShare> WorkoutShares => Set<WorkoutShare>();
    public DbSet<CoachConversation> CoachConversations => Set<CoachConversation>();
    public DbSet<CoachProgramDraft> CoachProgramDrafts => Set<CoachProgramDraft>();
    public DbSet<CoachMessage> CoachMessages => Set<CoachMessage>();
    public DbSet<CoachPurposePermission> CoachPurposePermissions => Set<CoachPurposePermission>();
    public DbSet<DeviceToken> DeviceTokens => Set<DeviceToken>();
    public DbSet<AuthEmailRateLimit> AuthEmailRateLimits => Set<AuthEmailRateLimit>();
    public DbSet<AccountDeletionAuditLog> AccountDeletionAuditLogs => Set<AccountDeletionAuditLog>();
    public DbSet<DeletedAccountTombstone> DeletedAccountTombstones => Set<DeletedAccountTombstone>();
    public DbSet<PendingFirebaseDeletion> PendingFirebaseDeletions => Set<PendingFirebaseDeletion>();

    // Acquire this lock within the write transaction shared by program editing and publication operations.
    internal Task<TrainingProgram?> LockTrainingProgramAsync(Guid programId, CancellationToken cancellationToken) =>
        TrainingPrograms
            .FromSqlInterpolated($"SELECT * FROM training_programs WHERE id = {programId} FOR UPDATE")
            .SingleOrDefaultAsync(cancellationToken);

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.ApplyConfiguration(new WorkoutRecordConfiguration());
        modelBuilder.ApplyConfiguration(new WorkoutSetConfiguration());
        modelBuilder.ApplyConfiguration(new WorkoutSyncOperationConfiguration());
        modelBuilder.ApplyConfiguration(new TransformationPhotoRecordConfiguration());
        modelBuilder.ApplyConfiguration(new ScheduledSessionConfiguration());
        modelBuilder.ApplyConfiguration(new JointWorkoutInvitationConfiguration());
        modelBuilder.ApplyConfiguration(new FriendConnectionConfiguration());
        FriendGroup.Configure(modelBuilder);
        CommunitySafetyModel.Configure(modelBuilder);
        ModerationModel.Configure(modelBuilder);
        modelBuilder.ApplyConfiguration(new WorkoutShareConfiguration());
        modelBuilder.ApplyConfiguration(new CoachConversationConfiguration());
        modelBuilder.ApplyConfiguration(new CoachMessageConfiguration());
        modelBuilder.ApplyConfiguration(new CoachProgramDraftConfiguration());
        modelBuilder.ApplyConfiguration(new CoachPurposePermissionConfiguration());
        modelBuilder.ApplyConfiguration(new DeviceTokenConfiguration());
        modelBuilder.ApplyConfiguration(new AuthEmailRateLimitConfiguration());
        modelBuilder.ApplyConfiguration(new AccountDeletionAuditLogConfiguration());
        modelBuilder.ApplyConfiguration(new DeletedAccountTombstoneConfiguration());
        modelBuilder.ApplyConfiguration(new PendingFirebaseDeletionConfiguration());
        modelBuilder.ApplyConfiguration(new UserGoalConfiguration());
        modelBuilder.ApplyConfiguration(new WeightMeasurementConfiguration());
        modelBuilder.Entity<UserAccount>(account =>
        {
            account.ToTable("user_accounts", table =>
            {
                table.HasCheckConstraint(
                    "chk_user_accounts_reminder_lead",
                    "default_reminder_lead_minutes >= 0 AND default_reminder_lead_minutes <= 1440");
            });
            account.HasKey(user => user.FirebaseUid);
            account.Property(user => user.FirebaseUid).HasColumnName("firebase_uid").HasMaxLength(128);
            account.Property(user => user.Email).HasColumnName("email").HasMaxLength(256);
            account.Property(user => user.AuthProvider).HasColumnName("auth_provider").HasMaxLength(64).HasDefaultValue("password");
            account.Property(user => user.DisplayName).HasColumnName("display_name").HasMaxLength(120).HasDefaultValue(string.Empty);
            account.Property(user => user.Age).HasColumnName("age");
            account.Property(user => user.Sex).HasColumnName("sex").HasMaxLength(16);
            account.Property(user => user.HeightCm).HasColumnName("height_cm").HasPrecision(5, 2);
            account.Property(user => user.WeightKg).HasColumnName("weight_kg").HasPrecision(5, 2);
            account.Property(user => user.ExperienceLevel).HasColumnName("experience_level").HasMaxLength(32);
            account.Property(user => user.PrimaryGoal).HasColumnName("primary_goal").HasMaxLength(64);
            account.Property(user => user.PreferredTrainingStyles).HasColumnName("preferred_training_styles").HasMaxLength(256);
            account.Property(user => user.AvailableEquipment).HasColumnName("available_equipment").HasMaxLength(512);
            account.Property(user => user.ThemePreference).HasColumnName("theme_preference").HasMaxLength(16).HasDefaultValue("dark");
            account.Property(user => user.MeasurementUnitPreference).HasColumnName("measurement_unit_preference").HasMaxLength(8).HasDefaultValue("auto");
            account.Property(user => user.WorkoutRemindersEnabled).HasColumnName("workout_reminders_enabled").HasDefaultValue(true).ValueGeneratedNever();
            account.Property(user => user.DefaultReminderLeadMinutes).HasColumnName("default_reminder_lead_minutes").HasDefaultValue(30).ValueGeneratedNever();
            account.Property(user => user.AllowFriendRequests).HasColumnName("allow_friend_requests").HasDefaultValue(false).ValueGeneratedNever();
            account.Property(user => user.AllowWorkoutSharing).HasColumnName("allow_workout_sharing").HasDefaultValue(false).ValueGeneratedNever();
            account.Property(user => user.FriendRequestsPromptAnswered).HasColumnName("friend_requests_prompt_answered").HasDefaultValue(false).ValueGeneratedNever();
            account.Property(user => user.WorkoutSharingPromptDismissed).HasColumnName("workout_sharing_prompt_dismissed").HasDefaultValue(false).ValueGeneratedNever();
            account.Property(user => user.AvatarBytes).HasColumnName("avatar_bytes");
            account.Property(user => user.GymStory).HasColumnName("gym_story").HasMaxLength(1500);
            account.Property(user => user.GymStoryProfileViewed).HasColumnName("gym_story_profile_viewed").HasDefaultValue(false).ValueGeneratedNever();
            account.Property(user => user.AiInternalReview).HasColumnName("ai_internal_review").HasMaxLength(2000);
            account.Property(user => user.AiInternalReviewUpdatedAtUtc).HasColumnName("ai_internal_review_updated_at_utc");
            account.Property(user => user.DisplayTimezone).HasColumnName("display_timezone").HasMaxLength(64).HasDefaultValue("UTC");
            account.Property(user => user.ProgressExerciseRecordIds).HasColumnName("progress_exercise_record_ids").HasDefaultValueSql("ARRAY[]::text[]");
            account.Property(user => user.ProfilePersonalRecordIds).HasColumnName("profile_personal_record_ids").HasDefaultValueSql("ARRAY[]::text[]");
            account.Property(user => user.OnboardingCompleted).HasColumnName("onboarding_completed").HasDefaultValue(false);
            account.Property(user => user.CreatedAtUtc).HasColumnName("created_at_utc");
            account.Property(user => user.UpdatedAtUtc).HasColumnName("updated_at_utc");
        });

        modelBuilder.Entity<Exercise>(exercise =>
        {
            exercise.ToTable("exercises");
            exercise.HasKey(e => e.Id);
            exercise.Property(e => e.Id).HasColumnName("id").HasMaxLength(64);
            exercise.Property(e => e.Name).HasColumnName("name").HasMaxLength(120).IsRequired();
            exercise.Property(e => e.PrimaryMuscleGroup).HasColumnName("primary_muscle_group").HasMaxLength(64).IsRequired();
            exercise.Property(e => e.Category).HasColumnName("category").HasMaxLength(32).IsRequired();
            exercise.Property(e => e.DefaultEquipment).HasColumnName("default_equipment").HasMaxLength(64).IsRequired();
            exercise.Property(e => e.Description).HasColumnName("description").HasMaxLength(512).IsRequired();
            exercise.Property(e => e.PrimaryMuscles).HasColumnName("primary_muscles").HasDefaultValueSql("ARRAY[]::text[]");
            exercise.Property(e => e.SecondaryMuscles).HasColumnName("secondary_muscles").HasDefaultValueSql("ARRAY[]::text[]");
            exercise.Property(e => e.Instructions).HasColumnName("instructions").HasDefaultValueSql("ARRAY[]::text[]");
            exercise.Property(e => e.Difficulty).HasColumnName("difficulty").HasMaxLength(32);
            exercise.Property(e => e.Force).HasColumnName("force").HasMaxLength(32);
            exercise.Property(e => e.Mechanic).HasColumnName("mechanic").HasMaxLength(32);
            exercise.Property(e => e.SourceId).HasColumnName("source_id").HasMaxLength(120);
            exercise.Property(e => e.PrimaryTargetId).HasColumnName("primary_target_id").HasMaxLength(24)
                .HasDefaultValue("full-body");
            exercise.Property(e => e.SecondaryTargetIds).HasColumnName("secondary_target_ids")
                .HasDefaultValueSql("ARRAY[]::text[]");
            exercise.Property(e => e.IsSelectable).HasColumnName("is_selectable").HasDefaultValue(true);
            exercise.Property(e => e.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
            exercise.HasOne<UserAccount>()
                .WithMany()
                .HasForeignKey(e => e.OwnerUid)
                .OnDelete(DeleteBehavior.Restrict);
            exercise.HasIndex(e => e.PrimaryTargetId);
            exercise.HasIndex(e => e.PrimaryMuscleGroup);
            exercise.HasIndex(e => e.SourceId).IsUnique();
            exercise.HasIndex(e => e.OwnerUid)
                .HasDatabaseName("ix_exercises_owner_uid")
                .HasFilter("owner_uid IS NOT NULL");
            exercise.HasData(CatalogSeedData.Exercises);
        });

        modelBuilder.Entity<ProgramTemplate>(template =>
        {
            template.ToTable("program_templates");
            template.HasKey(t => t.Id);
            template.Property(t => t.Id).HasColumnName("id").HasMaxLength(64);
            template.Property(t => t.Name).HasColumnName("name").HasMaxLength(120).IsRequired();
            template.Property(t => t.Description).HasColumnName("description").HasMaxLength(512).IsRequired();
            template.Property(t => t.RecommendedExperienceLevel).HasColumnName("recommended_experience_level").HasMaxLength(32).IsRequired();
            template.HasData(CatalogSeedData.Templates);
        });

        modelBuilder.Entity<ProgramTemplateExercise>(item =>
        {
            item.ToTable("program_template_exercises");
            item.HasKey(x => x.Id);
            item.Property(x => x.Id).HasColumnName("id");
            item.Property(x => x.TemplateId).HasColumnName("template_id").HasMaxLength(64).IsRequired();
            item.Property(x => x.ExerciseId).HasColumnName("exercise_id").HasMaxLength(64).IsRequired();
            item.Property(x => x.DisplayOrder).HasColumnName("display_order");
            item.Property(x => x.TargetSets).HasColumnName("target_sets");
            item.Property(x => x.TargetReps).HasColumnName("target_reps");
            item.Property(x => x.TargetLoadKg).HasColumnName("target_load_kg").HasPrecision(6, 2);
            item.Property(x => x.RestSeconds).HasColumnName("rest_seconds");

            item.HasOne(x => x.Template)
                .WithMany(t => t.Exercises)
                .HasForeignKey(x => x.TemplateId)
                .OnDelete(DeleteBehavior.Cascade);

            item.HasOne(x => x.Exercise)
                .WithMany()
                .HasForeignKey(x => x.ExerciseId)
                .OnDelete(DeleteBehavior.Restrict);

            item.HasIndex(x => new { x.TemplateId, x.DisplayOrder }).IsUnique();
            item.HasData(CatalogSeedData.TemplateExercises);
        });

        modelBuilder.Entity<TrainingProgram>(program =>
        {
            program.ToTable("training_programs");
            program.HasKey(p => p.Id);
            program.Property(p => p.Id).HasColumnName("id");
            program.Property(p => p.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128).IsRequired();
            program.Property(p => p.Name).HasColumnName("name").HasMaxLength(120).IsRequired();
            program.Property(p => p.Description).HasColumnName("description").HasMaxLength(512);
            program.Property(p => p.SourceTemplateId).HasColumnName("source_template_id").HasMaxLength(64);
            program.Property(p => p.CurrentVersionNumber).HasColumnName("current_version_number");
            program.Property(p => p.CurrentVersionId).HasColumnName("current_version_id");
            program.Property(p => p.PublishedVersionId).HasColumnName("published_version_id");
            program.Property(p => p.IsArchived).HasColumnName("is_archived").HasDefaultValue(false);
            program.Property(p => p.CreatedAtUtc).HasColumnName("created_at_utc");
            program.Property(p => p.UpdatedAtUtc).HasColumnName("updated_at_utc");

            program.HasOne<UserAccount>()
                .WithMany()
                .HasForeignKey(p => p.OwnerUid)
                .OnDelete(DeleteBehavior.Cascade);

            program.HasIndex(p => p.OwnerUid);
            program.HasIndex(p => p.Id)
                .HasDatabaseName("IX_training_programs_publication_page")
                .HasFilter("published_version_id IS NOT NULL AND is_archived = FALSE");
        });

        modelBuilder.Entity<ProgramVersion>(version =>
        {
            version.ToTable("program_versions");
            version.HasKey(v => v.Id);
            version.Property(v => v.Id).HasColumnName("id");
            version.Property(v => v.ProgramId).HasColumnName("program_id");
            version.Property(v => v.VersionNumber).HasColumnName("version_number");
            version.Property(v => v.Name).HasColumnName("name").HasMaxLength(120).IsRequired();
            version.Property(v => v.Description).HasColumnName("description").HasMaxLength(512);
            version.Property(v => v.CreatedAtUtc).HasColumnName("created_at_utc");

            version.HasOne(v => v.Program)
                .WithMany(p => p.Versions)
                .HasForeignKey(v => v.ProgramId)
                .OnDelete(DeleteBehavior.Cascade);

            version.HasIndex(v => new { v.ProgramId, v.VersionNumber }).IsUnique();
        });

        modelBuilder.Entity<ProgramVersionExercise>(item =>
        {
            item.ToTable("program_version_exercises");
            item.HasKey(x => x.Id);
            item.Property(x => x.Id).HasColumnName("id");
            item.Property(x => x.ProgramVersionId).HasColumnName("program_version_id");
            item.Property(x => x.ExerciseId).HasColumnName("exercise_id").HasMaxLength(64).IsRequired();
            item.Property(x => x.DisplayOrder).HasColumnName("display_order");
            item.Property(x => x.TargetSets).HasColumnName("target_sets");
            item.Property(x => x.TargetReps).HasColumnName("target_reps");
            item.Property(x => x.TargetLoadKg).HasColumnName("target_load_kg").HasPrecision(6, 2);
            item.Property(x => x.RestSeconds).HasColumnName("rest_seconds");

            item.HasOne(x => x.ProgramVersion)
                .WithMany(v => v.Exercises)
                .HasForeignKey(x => x.ProgramVersionId)
                .OnDelete(DeleteBehavior.Cascade);

            item.HasOne(x => x.Exercise)
                .WithMany()
                .HasForeignKey(x => x.ExerciseId)
                .OnDelete(DeleteBehavior.Restrict);

            item.HasIndex(x => new { x.ProgramVersionId, x.DisplayOrder }).IsUnique();
        });

        modelBuilder.Entity<ProgramImportOperation>(operation =>
        {
            operation.ToTable("program_import_operations");
            operation.HasKey(x => new { x.OwnerUid, x.IdempotencyKey });
            operation.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
            operation.Property(x => x.IdempotencyKey).HasColumnName("idempotency_key").HasMaxLength(64);
            operation.Property(x => x.SourceProgramId).HasColumnName("source_program_id");
            operation.Property(x => x.ImportedProgramId).HasColumnName("imported_program_id");
            operation.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");

            operation.HasOne<UserAccount>()
                .WithMany()
                .HasForeignKey(x => x.OwnerUid)
                .OnDelete(DeleteBehavior.Cascade);

            operation.HasOne<TrainingProgram>()
                .WithMany()
                .HasForeignKey(x => x.ImportedProgramId)
                .OnDelete(DeleteBehavior.Cascade);

            operation.HasIndex(x => x.ImportedProgramId).IsUnique();
        });
    }
}

public sealed class UserAccount
{
    public required string FirebaseUid { get; init; }
    public string? Email { get; set; }
    public string AuthProvider { get; set; } = "password";
    public string DisplayName { get; set; } = string.Empty;
    public int? Age { get; set; }
    public string? Sex { get; set; }
    public decimal? HeightCm { get; set; }
    public decimal? WeightKg { get; set; }
    public string? ExperienceLevel { get; set; }
    public string? PrimaryGoal { get; set; }
    public string? PreferredTrainingStyles { get; set; }
    public string? AvailableEquipment { get; set; }
    public string ThemePreference { get; set; } = "dark";
    public string MeasurementUnitPreference { get; set; } = "auto";
    public bool WorkoutRemindersEnabled { get; set; } = true;
    public int DefaultReminderLeadMinutes { get; set; } = 30;
    public bool AllowFriendRequests { get; set; }
    public bool AllowWorkoutSharing { get; set; }
    public bool FriendRequestsPromptAnswered { get; set; }
    public bool WorkoutSharingPromptDismissed { get; set; }
    public byte[]? AvatarBytes { get; set; }
    public string? GymStory { get; set; }
    public bool GymStoryProfileViewed { get; set; }
    public string? AiInternalReview { get; set; }
    public DateTimeOffset? AiInternalReviewUpdatedAtUtc { get; set; }
    public string DisplayTimezone { get; set; } = "UTC";
    public string[] ProgressExerciseRecordIds { get; set; } = [];
    public string[] ProfilePersonalRecordIds { get; set; } = [];
    public bool OnboardingCompleted { get; set; }
    public DateTimeOffset CreatedAtUtc { get; set; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
}

public sealed class Exercise
{
    public required string Id { get; init; }
    public required string Name { get; set; }
    public required string PrimaryMuscleGroup { get; set; }
    public required string Category { get; set; }
    public required string DefaultEquipment { get; set; }
    public required string Description { get; set; }
    public string[] PrimaryMuscles { get; set; } = [];
    public string[] SecondaryMuscles { get; set; } = [];
    public string[] Instructions { get; set; } = [];
    public string? Difficulty { get; set; }
    public string? Force { get; set; }
    public string? Mechanic { get; set; }
    public string? SourceId { get; set; }
    public string PrimaryTargetId { get; set; } = "full-body";
    public string[] SecondaryTargetIds { get; set; } = [];
    public bool IsSelectable { get; set; } = true;
    public string? OwnerUid { get; set; }
}

public sealed class ProgramTemplate
{
    public required string Id { get; init; }
    public required string Name { get; set; }
    public required string Description { get; set; }
    public required string RecommendedExperienceLevel { get; set; }
    public List<ProgramTemplateExercise> Exercises { get; set; } = [];
}

public sealed class ProgramTemplateExercise
{
    public int Id { get; init; }
    public required string TemplateId { get; init; }
    public required string ExerciseId { get; init; }
    public int DisplayOrder { get; set; }
    public int TargetSets { get; set; }
    public int TargetReps { get; set; }
    public decimal? TargetLoadKg { get; set; }
    public int? RestSeconds { get; set; }

    public ProgramTemplate? Template { get; set; }
    public Exercise? Exercise { get; set; }
}

public sealed class TrainingProgram
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; init; }
    public required string Name { get; set; }
    public string? Description { get; set; }
    public string? SourceTemplateId { get; set; }
    public int CurrentVersionNumber { get; set; }
    public Guid CurrentVersionId { get; set; }
    public Guid? PublishedVersionId { get; set; }
    public bool IsArchived { get; set; }
    public DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
    public List<ProgramVersion> Versions { get; set; } = [];
}

public sealed class ProgramVersion
{
    public Guid Id { get; init; }
    public Guid ProgramId { get; init; }
    public int VersionNumber { get; init; }
    public required string Name { get; init; }
    public string? Description { get; init; }
    public DateTimeOffset CreatedAtUtc { get; init; }
    public TrainingProgram? Program { get; set; }
    public List<ProgramVersionExercise> Exercises { get; set; } = [];
}

public sealed class ProgramVersionExercise
{
    public Guid Id { get; init; }
    public Guid ProgramVersionId { get; init; }
    public required string ExerciseId { get; init; }
    public int DisplayOrder { get; init; }
    public int TargetSets { get; init; }
    public int TargetReps { get; init; }
    public decimal? TargetLoadKg { get; init; }
    public int? RestSeconds { get; init; }

    public ProgramVersion? ProgramVersion { get; set; }
    public Exercise? Exercise { get; set; }
}

public sealed class ProgramImportOperation
{
    public required string OwnerUid { get; init; }
    public required string IdempotencyKey { get; init; }
    public Guid SourceProgramId { get; init; }
    public Guid ImportedProgramId { get; init; }
    public DateTimeOffset CreatedAtUtc { get; init; }
}
