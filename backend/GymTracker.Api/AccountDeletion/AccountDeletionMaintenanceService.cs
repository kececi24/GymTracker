using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace GymTracker.Api.AccountDeletion;

/// <summary>
/// Periodic maintenance worker for account deletion:
/// 1. Retries transient pending Firebase Auth deletions until converged.
/// 2. Prunes expired short-lived deleted-account tombstones.
/// 3. Prunes legal deletion audit logs once their statutory retention period expires.
/// </summary>
public sealed class AccountDeletionMaintenanceService(
    IServiceScopeFactory scopeFactory,
    TimeProvider timeProvider,
    ILogger<AccountDeletionMaintenanceService> logger) : BackgroundService
{
    private static readonly TimeSpan ReconciliationInterval = TimeSpan.FromMinutes(2);
    private static readonly TimeSpan TombstonePruneInterval = TimeSpan.FromHours(6);
    private static readonly TimeSpan AuditPruneInterval = TimeSpan.FromHours(24);

    private DateTimeOffset _nextTombstonePruneUtc = DateTimeOffset.MinValue;
    private DateTimeOffset _nextAuditPruneUtc = DateTimeOffset.MinValue;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(ReconciliationInterval);
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await RunCycleAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception error)
            {
                logger.LogWarning(error, "Account deletion maintenance cycle encountered an error.");
            }

            try
            {
                if (!await timer.WaitForNextTickAsync(stoppingToken))
                {
                    break;
                }
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
        }
    }

    internal async Task RunCycleAsync(CancellationToken cancellationToken)
    {
        var now = timeProvider.GetUtcNow();
        await using var scope = scopeFactory.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        var deletionService = scope.ServiceProvider.GetRequiredService<AccountDeletionService>();

        var dueIds = await db.PendingFirebaseDeletions
            .AsNoTracking()
            .Where(x => x.NextAttemptAtUtc <= now)
            .OrderBy(x => x.NextAttemptAtUtc)
            .Take(20)
            .Select(x => x.DeletionId)
            .ToListAsync(cancellationToken);

        foreach (var deletionId in dueIds)
        {
            await deletionService.TryReconcilePendingFirebaseDeletionAsync(deletionId, cancellationToken);
        }

        if (now >= _nextTombstonePruneUtc)
        {
            var prunedTombstones = await db.DeletedAccountTombstones
                .Where(x => x.ExpiresAtUtc <= now)
                .ExecuteDeleteAsync(cancellationToken);
            if (prunedTombstones > 0)
            {
                logger.LogInformation("Pruned {Count} expired deleted-account tombstones.", prunedTombstones);
            }

            _nextTombstonePruneUtc = now.Add(TombstonePruneInterval);
        }

        if (now >= _nextAuditPruneUtc)
        {
            var prunedAudits = await db.AccountDeletionAuditLogs
                .Where(x => x.RetentionExpiresAtUtc <= now && x.Status == AccountDeletionStatuses.Completed)
                .ExecuteDeleteAsync(cancellationToken);
            if (prunedAudits > 0)
            {
                logger.LogInformation("Pruned {Count} expired legal deletion audit records past retention.", prunedAudits);
            }

            _nextAuditPruneUtc = now.Add(AuditPruneInterval);
        }
    }
}
