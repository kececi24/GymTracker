using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class CoachConversation
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; init; }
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

internal sealed class CoachConversationConfiguration : IEntityTypeConfiguration<CoachConversation>
{
    public void Configure(EntityTypeBuilder<CoachConversation> entity)
    {
        entity.ToTable("coach_conversations");
        entity.HasKey(x => x.Id);
        entity.Property(x => x.Id).HasColumnName("id");
        entity.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        entity.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");
        entity.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid).OnDelete(DeleteBehavior.Cascade);
        entity.HasIndex(x => new { x.OwnerUid, x.UpdatedAtUtc });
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
