using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public static class CoachPurposes
{
    public const string Logging = "logging";
    public const string Insights = "insights";
    public const string Nutrition = "nutrition";
    public const string ProgramCreation = "program_creation";
    public const string Legacy = "legacy";

    public static readonly string[] Active =
    [
        Logging,
        Insights,
        Nutrition,
        ProgramCreation
    ];

    public static readonly string[] All =
    [
        Logging,
        Insights,
        Nutrition,
        ProgramCreation,
        Legacy
    ];

    public static string? Normalize(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim().ToLowerInvariant();

    public static bool IsActive(string? value)
    {
        var normalized = Normalize(value);
        return normalized is not null && Active.Contains(normalized, StringComparer.Ordinal);
    }

    public static bool IsValid(string? value)
    {
        var normalized = Normalize(value);
        return normalized is not null && All.Contains(normalized, StringComparer.Ordinal);
    }
}

public static class CoachPermissionStatuses
{
    public const string Unset = "unset";
    public const string Granted = "granted";
    public const string Declined = "declined";
    public const string Revoked = "revoked";
}

public sealed class CoachConversation
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; init; }
    public string Purpose { get; set; } = CoachPurposes.Legacy;
    public DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
    public List<CoachMessage> Messages { get; set; } = [];
}

public sealed class CoachMessage
{
    public Guid Id { get; init; }
    public Guid ConversationId { get; init; }
    public required string Role { get; init; }
    public required string Text { get; init; }
    public string? ProgramProposalJson { get; init; }
    public byte[]? ImageBytes { get; init; }
    public string? ImageMimeType { get; init; }
    public DateTimeOffset CreatedAtUtc { get; init; }
}

public sealed class CoachPurposePermission
{
    public required string OwnerUid { get; init; }
    public required string Purpose { get; init; }
    public required string Status { get; set; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
}

internal sealed class CoachConversationConfiguration : IEntityTypeConfiguration<CoachConversation>
{
    public void Configure(EntityTypeBuilder<CoachConversation> entity)
    {
        entity.ToTable("coach_conversations", table =>
        {
            table.HasCheckConstraint(
                "ck_coach_conversations_purpose",
                "purpose IN ('logging', 'insights', 'nutrition', 'program_creation', 'legacy')");
        });
        entity.HasKey(x => x.Id);
        entity.Property(x => x.Id).HasColumnName("id");
        entity.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        entity.Property(x => x.Purpose).HasColumnName("purpose").HasMaxLength(32)
            .HasDefaultValue(CoachPurposes.Legacy).IsRequired();
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        entity.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");
        entity.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid).OnDelete(DeleteBehavior.Cascade);
        entity.HasIndex(x => new { x.OwnerUid, x.UpdatedAtUtc });
        entity.HasIndex(x => new { x.OwnerUid, x.Purpose })
            .IsUnique()
            .HasDatabaseName("ux_coach_conversations_owner_active_purpose")
            .HasFilter("purpose IN ('logging', 'insights', 'nutrition', 'program_creation')");
    }
}

internal sealed class CoachMessageConfiguration : IEntityTypeConfiguration<CoachMessage>
{
    public void Configure(EntityTypeBuilder<CoachMessage> entity)
    {
        entity.ToTable("coach_messages");
        entity.HasKey(x => x.Id);
        entity.Property(x => x.Id).HasColumnName("id");
        entity.Property(x => x.ConversationId).HasColumnName("conversation_id");
        entity.Property(x => x.Role).HasColumnName("role").HasMaxLength(16);
        entity.Property(x => x.Text).HasColumnName("text").HasMaxLength(4000);
        entity.Property(x => x.ProgramProposalJson).HasColumnName("program_proposal_json");
        entity.Property(x => x.ImageBytes).HasColumnName("image_bytes").HasColumnType("bytea");
        entity.Property(x => x.ImageMimeType).HasColumnName("image_mime_type").HasMaxLength(32);
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        entity.HasOne<CoachConversation>().WithMany(x => x.Messages).HasForeignKey(x => x.ConversationId).OnDelete(DeleteBehavior.Cascade);
        entity.HasIndex(x => new { x.ConversationId, x.CreatedAtUtc });
    }
}

internal sealed class CoachPurposePermissionConfiguration : IEntityTypeConfiguration<CoachPurposePermission>
{
    public void Configure(EntityTypeBuilder<CoachPurposePermission> entity)
    {
        entity.ToTable("coach_purpose_permissions", table =>
        {
            table.HasCheckConstraint(
                "ck_coach_purpose_permissions_purpose",
                "purpose IN ('logging', 'insights', 'nutrition', 'program_creation')");
            table.HasCheckConstraint(
                "ck_coach_purpose_permissions_status",
                "status IN ('granted', 'declined', 'revoked')");
        });
        entity.HasKey(x => new { x.OwnerUid, x.Purpose });
        entity.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        entity.Property(x => x.Purpose).HasColumnName("purpose").HasMaxLength(32);
        entity.Property(x => x.Status).HasColumnName("status").HasMaxLength(16);
        entity.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");
        entity.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid).OnDelete(DeleteBehavior.Cascade);
    }
}
