using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymTracker.Api.Data;

public sealed class AuthEmailRateLimit
{
    public required string LimitKey { get; init; }
    public required string Kind { get; set; }
    public string RequestMsJson { get; set; } = "[]";
    public DateTimeOffset ExpiresAtUtc { get; set; }
    public DateTimeOffset UpdatedAtUtc { get; set; }
}

internal sealed class AuthEmailRateLimitConfiguration : IEntityTypeConfiguration<AuthEmailRateLimit>
{
    public void Configure(EntityTypeBuilder<AuthEmailRateLimit> entity)
    {
        entity.ToTable("auth_email_rate_limits");
        entity.HasKey(x => x.LimitKey);
        entity.Property(x => x.LimitKey).HasColumnName("limit_key").HasMaxLength(128);
        entity.Property(x => x.Kind).HasColumnName("kind").HasMaxLength(32).IsRequired();
        entity.Property(x => x.RequestMsJson).HasColumnName("request_ms_json").IsRequired();
        entity.Property(x => x.ExpiresAtUtc).HasColumnName("expires_at_utc");
        entity.Property(x => x.UpdatedAtUtc).HasColumnName("updated_at_utc");
        entity.HasIndex(x => x.ExpiresAtUtc);
    }
}
