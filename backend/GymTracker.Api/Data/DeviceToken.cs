using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class DeviceToken
{
    public Guid Id { get; init; }
    public required string OwnerUid { get; set; }
    public required string Token { get; set; }
    public string Platform { get; set; } = "android";
    public DateTimeOffset CreatedAtUtc { get; init; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
}

internal sealed class DeviceTokenConfiguration : IEntityTypeConfiguration<DeviceToken>
{
    public void Configure(EntityTypeBuilder<DeviceToken> entity)
    {
        entity.ToTable("device_tokens");
        entity.HasKey(x => x.Id);
        entity.Property(x => x.Id).HasColumnName("id");
        entity.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        entity.Property(x => x.Token).HasColumnName("token").HasMaxLength(512);
        entity.Property(x => x.Platform).HasColumnName("platform").HasMaxLength(32).HasDefaultValue("android");
        entity.Property(x => x.CreatedAtUtc).HasColumnName("created_at_utc");
        entity.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");
        entity.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid).OnDelete(DeleteBehavior.Cascade);
        entity.HasIndex(x => x.OwnerUid);
        entity.HasIndex(x => x.Token).IsUnique();
        entity.HasIndex(x => x.UpdatedAtUtc);
    }
}
