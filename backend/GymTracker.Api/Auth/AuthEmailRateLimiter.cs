using System.Text.Json;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.Auth;

/// <summary>
/// Pure sliding-window decisions for auth email throttling (verification and password reset),
/// matching Unible's passwordResetRateLimit.ts semantics.
/// </summary>
public static class AuthEmailRateLimiter
{
    public const long CooldownMs = 60L * 1000L;
    public const long PasswordResetCooldownMs = 120L * 1000L;
    public const long WindowMs = 60L * 60L * 1000L;
    public const int EmailsPerWindow = 5;
    public const int IpRequestsPerWindow = 100;

    public static RateLimitDecision Evaluate(
        IReadOnlyList<long> previousRequestMs,
        long nowMs,
        int maximumRequests,
        long cooldownMs = 0)
    {
        var cutoff = nowMs - WindowMs;
        var recent = previousRequestMs
            .Where(value => value > cutoff)
            .OrderBy(value => value)
            .ToArray();

        var cooldownUntil = recent.Length == 0
            ? nowMs
            : recent[^1] + cooldownMs;

        var windowUntil = recent.Length < maximumRequests
            ? nowMs
            : recent[recent.Length - maximumRequests] + WindowMs;

        var nextAllowedAtMs = Math.Max(nowMs, Math.Max(cooldownUntil, windowUntil));

        return new RateLimitDecision(
            Allowed: nextAllowedAtMs <= nowMs,
            NextAllowedAtMs: nextAllowedAtMs,
            RecentRequestMs: recent);
    }

    public static RateLimitDecision Record(
        RateLimitDecision decision,
        long nowMs,
        int maximumRequests,
        long cooldownMs = 0)
    {
        var updated = new long[decision.RecentRequestMs.Count + 1];
        for (var i = 0; i < decision.RecentRequestMs.Count; i++)
        {
            updated[i] = decision.RecentRequestMs[i];
        }

        updated[^1] = nowMs;
        return Evaluate(updated, nowMs, maximumRequests, cooldownMs);
    }
}

public sealed record RateLimitDecision(
    bool Allowed,
    long NextAllowedAtMs,
    IReadOnlyList<long> RecentRequestMs);

public sealed record PasswordResetReservation(
    bool Allowed,
    long NextAllowedAtMs,
    long ServerNowMs);

public sealed class AuthEmailRateLimitStore(GymTrackerDbContext db)
{
    public async Task<bool> TryReserveVerificationAsync(
        string uid,
        long nowMs,
        CancellationToken cancellationToken)
    {
        var key = $"verification_uid_{uid}";
        var nowUtc = DateTimeOffset.FromUnixTimeMilliseconds(nowMs);
        var expiresAtUtc = DateTimeOffset.FromUnixTimeMilliseconds(nowMs + (2 * AuthEmailRateLimiter.WindowMs));

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await EnsureRowExistsAsync(key, "verification", expiresAtUtc, nowUtc, cancellationToken);
        var row = await LockRowAsync(key, cancellationToken);

        var history = ParseRequestHistory(row.RequestMsJson);
        var decision = AuthEmailRateLimiter.Evaluate(
            history,
            nowMs,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.CooldownMs);

        if (!decision.Allowed)
        {
            await transaction.RollbackAsync(cancellationToken);
            return false;
        }

        var updatedHistory = new long[decision.RecentRequestMs.Count + 1];
        for (var i = 0; i < decision.RecentRequestMs.Count; i++)
        {
            updatedHistory[i] = decision.RecentRequestMs[i];
        }

        updatedHistory[^1] = nowMs;
        row.Kind = "verification";
        row.RequestMsJson = JsonSerializer.Serialize(updatedHistory);
        row.ExpiresAtUtc = expiresAtUtc;
        row.UpdatedAtUtc = nowUtc;

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return true;
    }

    public async Task<PasswordResetReservation> ReservePasswordResetAsync(
        string emailKey,
        string ipKey,
        long nowMs,
        CancellationToken cancellationToken)
    {
        var nowUtc = DateTimeOffset.FromUnixTimeMilliseconds(nowMs);
        var expiresAtUtc = DateTimeOffset.FromUnixTimeMilliseconds(nowMs + (2 * AuthEmailRateLimiter.WindowMs));

        // Lock rows in deterministic lexicographical order to prevent deadlocks under concurrency.
        var orderedKeys = string.CompareOrdinal(emailKey, ipKey) <= 0
            ? new[] { (Key: emailKey, Kind: "email"), (Key: ipKey, Kind: "ip") }
            : new[] { (Key: ipKey, Kind: "ip"), (Key: emailKey, Kind: "email") };

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        foreach (var item in orderedKeys)
        {
            await EnsureRowExistsAsync(item.Key, item.Kind, expiresAtUtc, nowUtc, cancellationToken);
        }

        var lockedRows = new Dictionary<string, AuthEmailRateLimit>(StringComparer.Ordinal);
        foreach (var item in orderedKeys)
        {
            lockedRows[item.Key] = await LockRowAsync(item.Key, cancellationToken);
        }

        var emailRow = lockedRows[emailKey];
        var ipRow = lockedRows[ipKey];

        var emailDecision = AuthEmailRateLimiter.Evaluate(
            ParseRequestHistory(emailRow.RequestMsJson),
            nowMs,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.PasswordResetCooldownMs);
        var ipDecision = AuthEmailRateLimiter.Evaluate(
            ParseRequestHistory(ipRow.RequestMsJson),
            nowMs,
            AuthEmailRateLimiter.IpRequestsPerWindow);

        var allowed = emailDecision.Allowed && ipDecision.Allowed;
        if (!allowed)
        {
            await transaction.RollbackAsync(cancellationToken);
            return new PasswordResetReservation(
                Allowed: false,
                NextAllowedAtMs: Math.Max(emailDecision.NextAllowedAtMs, ipDecision.NextAllowedAtMs),
                ServerNowMs: nowMs);
        }

        var recordedEmail = AuthEmailRateLimiter.Record(
            emailDecision,
            nowMs,
            AuthEmailRateLimiter.EmailsPerWindow,
            AuthEmailRateLimiter.PasswordResetCooldownMs);
        var recordedIp = AuthEmailRateLimiter.Record(
            ipDecision,
            nowMs,
            AuthEmailRateLimiter.IpRequestsPerWindow);

        emailRow.Kind = "email";
        emailRow.RequestMsJson = JsonSerializer.Serialize(recordedEmail.RecentRequestMs);
        emailRow.ExpiresAtUtc = expiresAtUtc;
        emailRow.UpdatedAtUtc = nowUtc;

        ipRow.Kind = "ip";
        ipRow.RequestMsJson = JsonSerializer.Serialize(recordedIp.RecentRequestMs);
        ipRow.ExpiresAtUtc = expiresAtUtc;
        ipRow.UpdatedAtUtc = nowUtc;

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return new PasswordResetReservation(
            Allowed: true,
            NextAllowedAtMs: Math.Max(recordedEmail.NextAllowedAtMs, recordedIp.NextAllowedAtMs),
            ServerNowMs: nowMs);
    }

    public static Task<int> PruneExpiredAsync(
        GymTrackerDbContext db,
        DateTimeOffset nowUtc,
        CancellationToken cancellationToken) =>
        db.AuthEmailRateLimits
            .Where(x => x.ExpiresAtUtc <= nowUtc)
            .ExecuteDeleteAsync(cancellationToken);

    private Task EnsureRowExistsAsync(
        string key,
        string kind,
        DateTimeOffset expiresAtUtc,
        DateTimeOffset nowUtc,
        CancellationToken cancellationToken) =>
        db.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO auth_email_rate_limits (limit_key, kind, request_ms_json, expires_at_utc, updated_at_utc)
            VALUES ({key}, {kind}, '[]', {expiresAtUtc}, {nowUtc})
            ON CONFLICT (limit_key) DO NOTHING
            """,
            cancellationToken);

    private Task<AuthEmailRateLimit> LockRowAsync(string key, CancellationToken cancellationToken) =>
        db.AuthEmailRateLimits
            .FromSqlInterpolated($"SELECT * FROM auth_email_rate_limits WHERE limit_key = {key} FOR UPDATE")
            .SingleAsync(cancellationToken);

    private static long[] ParseRequestHistory(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
        {
            return [];
        }

        try
        {
            return JsonSerializer.Deserialize<long[]>(json) ?? [];
        }
        catch (JsonException)
        {
            return [];
        }
    }
}

public sealed class AuthEmailRateLimitCleanupService(
    IServiceScopeFactory scopes,
    IConfiguration configuration,
    ILogger<AuthEmailRateLimitCleanupService> logger,
    TimeProvider clock) : BackgroundService
{
    private static readonly TimeSpan CleanupInterval = TimeSpan.FromHours(24);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(CleanupInterval);
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                if (!string.IsNullOrWhiteSpace(configuration.GetConnectionString("GymTracker")))
                {
                    await using var scope = scopes.CreateAsyncScope();
                    var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
                    var removed = await AuthEmailRateLimitStore.PruneExpiredAsync(db, clock.GetUtcNow(), stoppingToken);
                    if (removed > 0)
                    {
                        logger.LogInformation("Pruned expired auth email rate-limit records.");
                    }
                }
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogWarning(error, "Auth email rate-limit cleanup failed; it will retry.");
            }

            await timer.WaitForNextTickAsync(stoppingToken);
        }
    }
}
