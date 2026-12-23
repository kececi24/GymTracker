using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

/// A proposal belongs to the private conversation, not to the user's program
/// library. A save or discard consumes just this card.
public sealed class CoachProgramDraft
{
    public Guid Id { get; init; }
    public Guid ConversationId { get; init; }
    public CoachConversation Conversation { get; init; } = null!;
    public required string ProposalJson { get; init; }
    public DateTimeOffset CreatedAtUtc { get; init; }
    public int Position { get; init; }
}

internal sealed class CoachProgramDraftConfiguration : IEntityTypeConfiguration<CoachProgramDraft>
{
    public void Configure(EntityTypeBuilder<CoachProgramDraft> entity)
    {
        entity.ToTable("coach_program_drafts");
        entity.HasKey(x => x.Id);
        entity.Property(x => x.Id).HasColumnName("id");
        entity.Property(x => x.ConversationId).HasColumnName("conversation_id");
        entity.Property(x => x.ProposalJson).HasColumnName("proposal_json").IsRequired();
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        entity.Property(x => x.Position).HasColumnName("position");
        entity.HasOne(x => x.Conversation).WithMany().HasForeignKey(x => x.ConversationId)
            .OnDelete(DeleteBehavior.Cascade);
        entity.HasIndex(x => new { x.ConversationId, x.CreatedAtUtc, x.Position });
    }
}
