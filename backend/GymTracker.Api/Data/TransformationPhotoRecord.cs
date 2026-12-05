using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class TransformationPhotoRecord
{
    public required string OwnerUid { get; init; }
    public required string Pose { get; init; }
    public int Slot { get; init; }
    public DateTimeOffset TakenAtUtc { get; set; }
    public decimal? WeightKg { get; set; }
    public decimal? FatPercent { get; set; }
    public int? Score { get; set; }
    public byte[]? ImageBytes { get; set; }
}

internal sealed class TransformationPhotoRecordConfiguration : IEntityTypeConfiguration<TransformationPhotoRecord>
{
    public void Configure(EntityTypeBuilder<TransformationPhotoRecord> photo)
    {
        photo.ToTable("transformation_photos");
        photo.HasKey(x => new { x.OwnerUid, x.Pose, x.Slot });
        photo.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        photo.Property(x => x.Pose).HasColumnName("pose").HasMaxLength(32);
        photo.Property(x => x.Slot).HasColumnName("slot");
        photo.Property(x => x.TakenAtUtc).HasColumnName("taken_at_utc");
        photo.Property(x => x.WeightKg).HasColumnName("weight_kg").HasPrecision(5, 2);
        photo.Property(x => x.FatPercent).HasColumnName("fat_percent").HasPrecision(5, 2);
        photo.Property(x => x.Score).HasColumnName("score");
        photo.Property(x => x.ImageBytes).HasColumnName("image_bytes").HasColumnType("bytea");
        photo.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid)
            .OnDelete(DeleteBehavior.Cascade);
    }
}
