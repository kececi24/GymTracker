using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class WeightMeasurement
{
    public long Id { get; set; }
    public required string OwnerUid { get; init; }
    public DateTimeOffset MeasuredAtUtc { get; init; }
    public decimal WeightKg { get; init; }
}

internal sealed class WeightMeasurementConfiguration : IEntityTypeConfiguration<WeightMeasurement>
{
    public void Configure(EntityTypeBuilder<WeightMeasurement> measurement)
    {
        measurement.ToTable("weight_measurements");
        measurement.HasKey(x => x.Id);
        measurement.Property(x => x.Id).HasColumnName("id").ValueGeneratedOnAdd();
        measurement.Property(x => x.OwnerUid).HasColumnName("owner_uid").HasMaxLength(128);
        measurement.Property(x => x.MeasuredAtUtc).HasColumnName("measured_at_utc");
        measurement.Property(x => x.WeightKg).HasColumnName("weight_kg").HasPrecision(5, 2);
        measurement.HasIndex(x => new { x.OwnerUid, x.MeasuredAtUtc });
        measurement.HasOne<UserAccount>().WithMany().HasForeignKey(x => x.OwnerUid)
            .OnDelete(DeleteBehavior.Cascade);
    }
}
