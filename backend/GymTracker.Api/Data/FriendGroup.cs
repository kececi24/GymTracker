using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Data;

public sealed class FriendGroup
{
    public Guid Id { get; set; }
    public required string Name { get; set; }
    public required string CreatorUid { get; set; }
    public List<GroupMember> Members { get; } = [];

    internal static void Configure(ModelBuilder model)
    {
        var group = model.Entity<FriendGroup>();
        group.ToTable("friend_groups");
        group.Property(g => g.Name).HasMaxLength(80);
        group.HasOne<UserAccount>().WithMany().HasForeignKey(g => g.CreatorUid).OnDelete(DeleteBehavior.Cascade);

        var member = model.Entity<GroupMember>();
        member.ToTable("group_members");
        member.HasKey(m => new { m.GroupId, m.UserUid });
        member.HasOne<FriendGroup>().WithMany(g => g.Members).HasForeignKey(m => m.GroupId);
        member.HasOne(m => m.User).WithMany().HasForeignKey(m => m.UserUid);

        var message = model.Entity<GroupMessage>();
        message.ToTable("group_messages");
        message.Property(m => m.Text).HasMaxLength(2000);
        message.HasIndex(m => new { m.GroupId, m.Id });
        message.HasOne<FriendGroup>().WithMany().HasForeignKey(m => m.GroupId);
        message.HasOne(m => m.Sender).WithMany().HasForeignKey(m => m.SenderUid);
    }
}

public sealed class GroupMember
{
    public Guid GroupId { get; set; }
    public required string UserUid { get; set; }
    public UserAccount User { get; set; } = null!;
}

public sealed class GroupMessage
{
    public long Id { get; set; }
    public Guid GroupId { get; set; }
    public required string SenderUid { get; set; }
    public UserAccount Sender { get; set; } = null!;
    public required string Text { get; set; }
    public DateTimeOffset SentAtUtc { get; set; }
}
