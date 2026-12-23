using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public static class AccountDeletionStatuses
{
    public const string InProgress = "in_progress";
    public const string DbErased = "db_erased";
    public const string Completed = "completed";
    public const string PartialFailure = "partial_failure";
}

/// <summary>
/// Zero-PII, detached legal audit record proving complete account erasure
/// for GDPR Art. 17, KVKK Art. 7/3 (3-year retention), and CCPA compliance.
/// Never stores raw email, UID, health metrics, photos, or workout content.
/// </summary>
public sealed class AccountDeletionAuditLog
{
    public Guid DeletionId { get; init; }
    public long SequenceNumber { get; init; }
    public required string SubjectUidHash { get; init; }
    public string? EmailHash { get; init; }
    public required string AuthProvider { get; init; }
    public required string RequestChannel { get; init; }
    public required string ActorType { get; init; }
    public required string LegalBasis { get; init; }
    public required string PolicyVersion { get; init; }
    public DateTimeOffset? ReauthenticatedAtUtc { get; init; }
    public DateTimeOffset RequestedAtUtc { get; init; }
    public DateTimeOffset? DbErasedAtUtc { get; set; }
    public DateTimeOffset? FirebaseDeletedAtUtc { get; set; }
    public DateTimeOffset? CompletedAtUtc { get; set; }
    public required string Status { get; set; }
    public string? FailureCode { get; set; }
    public string ErasureManifestJson { get; set; } = "{}";
    public DateTimeOffset RetentionExpiresAtUtc { get; set; }
    public string PrevRecordHash { get; set; } = string.Empty;
    public string RecordHash { get; set; } = string.Empty;
}

/// <summary>
/// Short-lived HMAC-keyed tombstone preventing in-flight or replayed tokens from
/// re-provisioning a deleted account during the remaining JWT lifetime window.
/// </summary>
public sealed class DeletedAccountTombstone
{
    public required string SubjectUidHash { get; init; }
    public DateTimeOffset DeletedAtUtc { get; set; }
    public DateTimeOffset ExpiresAtUtc { get; set; }
}

/// <summary>
/// Transient retry record created only if Firebase Admin user deletion fails after
/// PostgreSQL erasure commits. Hard-deleted immediately upon reconciliation success.
/// </summary>
public sealed class PendingFirebaseDeletion
{
    public Guid DeletionId { get; init; }
    public required string FirebaseUid { get; init; }
    public int AttemptCount { get; set; }
    public DateTimeOffset NextAttemptAtUtc { get; set; }
    public string? LastErrorCode { get; set; }
    public DateTimeOffset CreatedAtUtc { get; init; }
}

internal sealed class AccountDeletionAuditLogConfiguration : IEntityTypeConfiguration<AccountDeletionAuditLog>
{
    public void Configure(EntityTypeBuilder<AccountDeletionAuditLog> entity)
    {
        entity.ToTable("account_deletion_audit_logs");
        entity.HasKey(x => x.DeletionId);
        entity.Property(x => x.DeletionId).HasColumnName("deletion_id");
        entity.Property(x => x.SequenceNumber).HasColumnName("sequence_number").ValueGeneratedOnAdd();
        entity.Property(x => x.SubjectUidHash).HasColumnName("subject_uid_hash").HasMaxLength(64).IsRequired();
        entity.Property(x => x.EmailHash).HasColumnName("email_hash").HasMaxLength(64);
        entity.Property(x => x.AuthProvider).HasColumnName("auth_provider").HasMaxLength(64).IsRequired();
        entity.Property(x => x.RequestChannel).HasColumnName("request_channel").HasMaxLength(32).IsRequired();
        entity.Property(x => x.ActorType).HasColumnName("actor_type").HasMaxLength(32).IsRequired();
        entity.Property(x => x.LegalBasis).HasColumnName("legal_basis").HasMaxLength(64).IsRequired();
        entity.Property(x => x.PolicyVersion).HasColumnName("policy_version").HasMaxLength(32).IsRequired();
        entity.Property(x => x.ReauthenticatedAtUtc).HasColumnName("reauthenticated_at_utc");
        entity.Property(x => x.RequestedAtUtc).HasColumnName("requested_at_utc");
        entity.Property(x => x.DbErasedAtUtc).HasColumnName("db_erased_at_utc");
        entity.Property(x => x.FirebaseDeletedAtUtc).HasColumnName("firebase_deleted_at_utc");
        entity.Property(x => x.CompletedAtUtc).HasColumnName("completed_at_utc");
        entity.Property(x => x.Status).HasColumnName("status").HasMaxLength(32).IsRequired();
        entity.Property(x => x.FailureCode).HasColumnName("failure_code").HasMaxLength(64);
        entity.Property(x => x.ErasureManifestJson).HasColumnName("erasure_manifest_json").HasColumnType("jsonb").IsRequired();
        entity.Property(x => x.RetentionExpiresAtUtc).HasColumnName("retention_expires_at_utc");
        entity.Property(x => x.PrevRecordHash).HasColumnName("prev_record_hash").HasMaxLength(64).IsRequired();
        entity.Property(x => x.RecordHash).HasColumnName("record_hash").HasMaxLength(64).IsRequired();

        entity.HasIndex(x => x.SequenceNumber).IsUnique();
        entity.HasIndex(x => x.SubjectUidHash);
        entity.HasIndex(x => x.EmailHash);
        entity.HasIndex(x => x.Status);
        entity.HasIndex(x => x.RequestedAtUtc);
        entity.HasIndex(x => x.RetentionExpiresAtUtc);
    }
}

internal sealed class DeletedAccountTombstoneConfiguration : IEntityTypeConfiguration<DeletedAccountTombstone>
{
    public void Configure(EntityTypeBuilder<DeletedAccountTombstone> entity)
    {
        entity.ToTable("deleted_account_tombstones");
        entity.HasKey(x => x.SubjectUidHash);
        entity.Property(x => x.SubjectUidHash).HasColumnName("subject_uid_hash").HasMaxLength(64);
        entity.Property(x => x.DeletedAtUtc).HasColumnName("deleted_at_utc");
        entity.Property(x => x.ExpiresAtUtc).HasColumnName("expires_at_utc");

        entity.HasIndex(x => x.ExpiresAtUtc);
    }
}

internal sealed class PendingFirebaseDeletionConfiguration : IEntityTypeConfiguration<PendingFirebaseDeletion>
{
    public void Configure(EntityTypeBuilder<PendingFirebaseDeletion> entity)
    {
        entity.ToTable("pending_firebase_deletions");
        entity.HasKey(x => x.DeletionId);
        entity.Property(x => x.DeletionId).HasColumnName("deletion_id");
        entity.Property(x => x.FirebaseUid).HasColumnName("firebase_uid").HasMaxLength(128).IsRequired();
        entity.Property(x => x.AttemptCount).HasColumnName("attempt_count");
        entity.Property(x => x.NextAttemptAtUtc).HasColumnName("next_attempt_at_utc");
        entity.Property(x => x.LastErrorCode).HasColumnName("last_error_code").HasMaxLength(64);
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");

        entity.HasIndex(x => x.NextAttemptAtUtc);
    }
}
