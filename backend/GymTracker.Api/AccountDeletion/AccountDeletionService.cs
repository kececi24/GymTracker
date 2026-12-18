using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace GymTracker.Api.AccountDeletion;

public sealed record AccountDeletionOutcome(
    bool Succeeded,
    bool ReauthenticationRequired,
    string? ErrorCode,
    string? ErrorMessage,
    AccountDeletionReceiptResponse? Receipt);

public sealed record AccountDeletionReceiptResponse(
    Guid DeletionId,
    string Status,
    DateTimeOffset RequestedAtUtc,
    DateTimeOffset? CompletedAtUtc,
    int LegalLogRetentionDays,
    IReadOnlyDictionary<string, int> ErasedSummary);

public sealed class AccountDeletionService(
    GymTrackerDbContext db,
    AccountDeletionAuditHasher hasher,
    IFirebaseAccountAdminClient firebaseAdminClient,
    IAuthEmailSender authEmailSender,
    IOptions<AccountDeletionOptions> deletionOptionsAccessor,
    IOptions<AuthEmailOptions> authEmailOptionsAccessor,
    TimeProvider timeProvider,
    ILogger<AccountDeletionService> logger)
{
    private const long AuditChainLockKey = 0x47594D_41554449L;

    public async Task<AccountDeletionOutcome> DeleteSelfAsync(
        ClaimsPrincipal principal,
        string uid,
        string requestChannel,
        CancellationToken cancellationToken)
    {
        var options = deletionOptionsAccessor.Value;
        var now = AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow());
        var rawAuthTimeUtc = principal.GetAuthTimeUtc();
        var authTimeUtc = rawAuthTimeUtc is null
            ? (DateTimeOffset?)null
            : AccountDeletionAuditHasher.TruncateToMilliseconds(rawAuthTimeUtc.Value);

        if (options.EnforceRecentReauth)
        {
            var maxAge = TimeSpan.FromSeconds(Math.Max(1, options.ReauthMaxAgeSeconds));
            if (authTimeUtc is null || (now - authTimeUtc.Value) > maxAge)
            {
                return new AccountDeletionOutcome(
                    Succeeded: false,
                    ReauthenticationRequired: true,
                    ErrorCode: "reauthentication_required",
                    ErrorMessage: "Recent re-authentication is required before deleting your account.",
                    Receipt: null);
            }
        }

        var tokenEmail = principal.GetEmail();
        var authProvider = principal.GetSignInProvider();
        var retentionDays = Math.Max(1, options.RetentionDays);
        var tombstoneMinutes = Math.Max(1, options.TombstoneTtlMinutes);
        var policyVersion = string.IsNullOrWhiteSpace(options.PolicyVersion) ? "2026-12" : options.PolicyVersion.Trim();

        var deletionId = Guid.NewGuid();
        var uidHash = hasher.HashUid(uid);
        string? effectiveEmail = tokenEmail;
        Dictionary<string, int> manifest;

        // Transaction 1: serialize per-UID, erase all 17 user-owned tables in strict topological order,
        // write short-lived tombstone, and persist the zero-PII legal deletion audit log.
        await using (var tx = await db.Database.BeginTransactionAsync(cancellationToken))
        {
            var uidLockKey = ComputeAdvisoryLockKey(uid);
            await db.Database.ExecuteSqlInterpolatedAsync(
                $"SELECT pg_advisory_xact_lock({uidLockKey})",
                cancellationToken);

            var existingAccount = await db.UserAccounts
                .AsNoTracking()
                .Where(u => u.FirebaseUid == uid)
                .Select(u => new { u.Email, u.AuthProvider })
                .SingleOrDefaultAsync(cancellationToken);

            if (string.IsNullOrWhiteSpace(effectiveEmail) && !string.IsNullOrWhiteSpace(existingAccount?.Email))
            {
                effectiveEmail = existingAccount.Email;
            }

            if (!string.IsNullOrWhiteSpace(existingAccount?.AuthProvider))
            {
                authProvider = existingAccount.AuthProvider;
            }

            var emailHash = hasher.HashEmail(effectiveEmail);

            var auditLog = new AccountDeletionAuditLog
            {
                DeletionId = deletionId,
                SubjectUidHash = uidHash,
                EmailHash = emailHash,
                AuthProvider = authProvider,
                RequestChannel = requestChannel,
                ActorType = "user_self_service",
                LegalBasis = "user_self_service_erasure",
                PolicyVersion = policyVersion,
                ReauthenticatedAtUtc = authTimeUtc,
                RequestedAtUtc = now,
                Status = AccountDeletionStatuses.InProgress,
                ErasureManifestJson = "{}",
                RetentionExpiresAtUtc = now.AddDays(retentionDays),
                PrevRecordHash = string.Empty,
                RecordHash = string.Empty
            };

            db.AccountDeletionAuditLogs.Add(auditLog);
            await db.SaveChangesAsync(cancellationToken);

            // Topological set-based erasure (preserves ON DELETE RESTRICT for normal CRUD safety).
            // Note: auth_email_rate_limits is intentionally untouched (TTL-pruned independently).
            var jointInvitations = await db.JointWorkoutInvitations
                .Where(i => i.InviteeUid == uid ||
                            db.ScheduledSessions.Any(s => s.Id == i.ScheduledSessionId && s.OwnerUid == uid))
                .ExecuteDeleteAsync(cancellationToken);

            var scheduledSessions = await db.ScheduledSessions
                .Where(s => s.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var workoutShares = await db.WorkoutShares
                .Where(ws => ws.RecipientUid == uid ||
                             db.WorkoutRecords.Any(w => w.Id == ws.WorkoutId && w.OwnerUid == uid) ||
                             db.FriendConnections.Any(f => f.Id == ws.FriendConnectionId && (f.FirstUid == uid || f.SecondUid == uid)))
                .ExecuteDeleteAsync(cancellationToken);

            var workoutSets = await db.WorkoutSets
                .Where(s => db.WorkoutRecords.Any(w => w.Id == s.WorkoutId && w.OwnerUid == uid))
                .ExecuteDeleteAsync(cancellationToken);

            var workoutRecords = await db.WorkoutRecords
                .Where(w => w.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var workoutSyncOps = await db.WorkoutSyncOperations
                .Where(o => o.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var friendConnections = await db.FriendConnections
                .Where(f => f.FirstUid == uid || f.SecondUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var transformationPhotos = await db.TransformationPhotos
                .Where(p => p.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var coachMessages = await db.CoachMessages
                .Where(m => db.CoachConversations.Any(c => c.Id == m.ConversationId && c.OwnerUid == uid))
                .ExecuteDeleteAsync(cancellationToken);

            var coachConversations = await db.CoachConversations
                .Where(c => c.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var coachPurposePermissions = await db.CoachPurposePermissions
                .Where(p => p.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var deviceTokens = await db.DeviceTokens
                .Where(d => d.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var userGoals = await db.UserGoals
                .Where(g => g.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var programImportOps = await db.ProgramImportOperations
                .Where(o => o.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var programVersionExercises = await db.ProgramVersionExercises
                .Where(e => db.ProgramVersions.Any(v => v.Id == e.ProgramVersionId &&
                                                        db.TrainingPrograms.Any(p => p.Id == v.ProgramId && p.OwnerUid == uid)))
                .ExecuteDeleteAsync(cancellationToken);

            var programVersions = await db.ProgramVersions
                .Where(v => db.TrainingPrograms.Any(p => p.Id == v.ProgramId && p.OwnerUid == uid))
                .ExecuteDeleteAsync(cancellationToken);

            var trainingPrograms = await db.TrainingPrograms
                .Where(p => p.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var customExercises = await db.Exercises
                .Where(e => e.OwnerUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            var userAccounts = await db.UserAccounts
                .Where(u => u.FirebaseUid == uid)
                .ExecuteDeleteAsync(cancellationToken);

            manifest = new Dictionary<string, int>
            {
                ["user_accounts"] = userAccounts,
                ["user_goals"] = userGoals,
                ["training_programs"] = trainingPrograms,
                ["program_versions"] = programVersions,
                ["program_version_exercises"] = programVersionExercises,
                ["program_import_operations"] = programImportOps,
                ["workout_records"] = workoutRecords,
                ["workout_sets"] = workoutSets,
                ["workout_sync_operations"] = workoutSyncOps,
                ["transformation_photos"] = transformationPhotos,
                ["scheduled_sessions"] = scheduledSessions,
                ["joint_workout_invitations"] = jointInvitations,
                ["friend_connections"] = friendConnections,
                ["workout_shares"] = workoutShares,
                ["coach_conversations"] = coachConversations,
                ["coach_messages"] = coachMessages,
                ["coach_purpose_permissions"] = coachPurposePermissions,
                ["custom_exercises"] = customExercises,
                ["device_tokens"] = deviceTokens
            };

            var dbErasedAt = AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow());
            var tombstoneExpiry = dbErasedAt.AddMinutes(tombstoneMinutes);
            var existingTombstone = await db.DeletedAccountTombstones
                .SingleOrDefaultAsync(t => t.SubjectUidHash == uidHash, cancellationToken);
            if (existingTombstone is null)
            {
                db.DeletedAccountTombstones.Add(new DeletedAccountTombstone
                {
                    SubjectUidHash = uidHash,
                    DeletedAtUtc = dbErasedAt,
                    ExpiresAtUtc = tombstoneExpiry
                });
            }
            else
            {
                existingTombstone.DeletedAtUtc = dbErasedAt;
                existingTombstone.ExpiresAtUtc = tombstoneExpiry;
            }

            auditLog.DbErasedAtUtc = dbErasedAt;
            auditLog.ErasureManifestJson = JsonSerializer.Serialize(manifest);
            auditLog.Status = AccountDeletionStatuses.DbErased;

            await db.SaveChangesAsync(cancellationToken);
            await tx.CommitAsync(cancellationToken);
        }

        // Step 2: Revoke refresh tokens & delete user from Firebase Auth via Admin SDK.
        var firebaseSucceeded = false;
        string? firebaseFailureCode = null;
        DateTimeOffset? firebaseDeletedAt = null;

        if (!firebaseAdminClient.IsConfigured && options.AllowLocalStubFirebaseDeletion)
        {
            logger.LogWarning(
                "Account deletion {DeletionId}: Firebase Admin credentials not configured; completing in local stub mode.",
                deletionId);
            firebaseSucceeded = true;
            firebaseDeletedAt = AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow());
        }
        else
        {
            try
            {
                await firebaseAdminClient.RevokeRefreshTokensAsync(uid, cancellationToken);
                await firebaseAdminClient.DeleteUserAsync(uid, cancellationToken);
                firebaseSucceeded = true;
                firebaseDeletedAt = AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow());
            }
            catch (Exception error)
            {
                firebaseFailureCode = AuthEmailTemplates.ExtractErrorCode(error);
                logger.LogError(
                    "Account deletion {DeletionId}: Firebase Admin deletion failed with code {FailureCode}; queuing reconciliation.",
                    deletionId,
                    firebaseFailureCode);
            }
        }

        // Step 3: Finalize audit log with tamper-evident SHA-256 hash chain (or enqueue retry on transient Firebase failure).
        var finalStatus = firebaseSucceeded
            ? AccountDeletionStatuses.Completed
            : AccountDeletionStatuses.PartialFailure;
        DateTimeOffset? completedAt = firebaseSucceeded
            ? AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow())
            : null;

        await FinalizeAuditRecordAsync(
            deletionId,
            firebaseSucceeded,
            firebaseDeletedAt,
            completedAt,
            firebaseFailureCode,
            retentionDays,
            uid,
            cancellationToken);

        // Step 4: Best-effort account deletion confirmation email (no audit log or receipt ID exposed).
        if (firebaseSucceeded &&
            !string.IsNullOrWhiteSpace(effectiveEmail) &&
            !string.IsNullOrWhiteSpace(authEmailOptionsAccessor.Value.ResendApiKey))
        {
            try
            {
                await authEmailSender.SendAsync(
                    AuthEmailKind.AccountDeleted,
                    effectiveEmail,
                    string.Empty,
                    cancellationToken);
            }
            catch (Exception error)
            {
                logger.LogWarning(
                    "Account deletion {DeletionId}: confirmation email delivery skipped ({FailureCode}).",
                    deletionId,
                    AuthEmailTemplates.ExtractErrorCode(error));
            }
        }

        return new AccountDeletionOutcome(
            Succeeded: true,
            ReauthenticationRequired: false,
            ErrorCode: null,
            ErrorMessage: null,
            Receipt: new AccountDeletionReceiptResponse(
                DeletionId: deletionId,
                Status: finalStatus,
                RequestedAtUtc: now,
                CompletedAtUtc: completedAt,
                LegalLogRetentionDays: retentionDays,
                ErasedSummary: manifest));
    }

    public async Task<bool> TryReconcilePendingFirebaseDeletionAsync(
        Guid deletionId,
        CancellationToken cancellationToken)
    {
        var pending = await db.PendingFirebaseDeletions
            .SingleOrDefaultAsync(x => x.DeletionId == deletionId, cancellationToken);
        if (pending is null)
        {
            return true;
        }

        var now = timeProvider.GetUtcNow();
        var options = deletionOptionsAccessor.Value;
        var retentionDays = Math.Max(1, options.RetentionDays);

        try
        {
            await firebaseAdminClient.RevokeRefreshTokensAsync(pending.FirebaseUid, cancellationToken);
            await firebaseAdminClient.DeleteUserAsync(pending.FirebaseUid, cancellationToken);
        }
        catch (Exception error)
        {
            var code = AuthEmailTemplates.ExtractErrorCode(error);
            pending.AttemptCount += 1;
            pending.LastErrorCode = code;
            var delayMinutes = Math.Min(24 * 60, (int)Math.Pow(2, Math.Min(10, pending.AttemptCount)));
            pending.NextAttemptAtUtc = now.AddMinutes(delayMinutes);

            var audit = await db.AccountDeletionAuditLogs
                .SingleOrDefaultAsync(x => x.DeletionId == deletionId, cancellationToken);
            if (audit is not null)
            {
                audit.FailureCode = code;
            }

            await db.SaveChangesAsync(cancellationToken);
            return false;
        }

        var finishedAt = AccountDeletionAuditHasher.TruncateToMilliseconds(timeProvider.GetUtcNow());
        await using var tx = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock({AuditChainLockKey})",
            cancellationToken);

        var log = await db.AccountDeletionAuditLogs
            .SingleOrDefaultAsync(x => x.DeletionId == deletionId, cancellationToken);
        if (log is not null)
        {
            var prevHash = await GetLatestChainHashAsync(deletionId, cancellationToken);
            log.FirebaseDeletedAtUtc = finishedAt;
            log.CompletedAtUtc = finishedAt;
            log.Status = AccountDeletionStatuses.Completed;
            log.FailureCode = null;
            log.RetentionExpiresAtUtc = finishedAt.AddDays(retentionDays);
            log.PrevRecordHash = prevHash;
            log.RecordHash = hasher.ComputeRecordHash(prevHash, log);
        }

        db.PendingFirebaseDeletions.Remove(pending);
        await db.SaveChangesAsync(cancellationToken);
        await tx.CommitAsync(cancellationToken);
        return true;
    }

    private async Task FinalizeAuditRecordAsync(
        Guid deletionId,
        bool firebaseSucceeded,
        DateTimeOffset? firebaseDeletedAt,
        DateTimeOffset? completedAt,
        string? failureCode,
        int retentionDays,
        string uid,
        CancellationToken cancellationToken)
    {
        await using var tx = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock({AuditChainLockKey})",
            cancellationToken);

        var auditLog = await db.AccountDeletionAuditLogs
            .SingleAsync(x => x.DeletionId == deletionId, cancellationToken);

        if (firebaseSucceeded)
        {
            var prevHash = await GetLatestChainHashAsync(deletionId, cancellationToken);
            auditLog.FirebaseDeletedAtUtc = firebaseDeletedAt;
            auditLog.CompletedAtUtc = completedAt;
            auditLog.Status = AccountDeletionStatuses.Completed;
            auditLog.FailureCode = null;
            auditLog.RetentionExpiresAtUtc = (completedAt ?? timeProvider.GetUtcNow()).AddDays(retentionDays);
            auditLog.PrevRecordHash = prevHash;
            auditLog.RecordHash = hasher.ComputeRecordHash(prevHash, auditLog);
        }
        else
        {
            var now = timeProvider.GetUtcNow();
            auditLog.Status = AccountDeletionStatuses.PartialFailure;
            auditLog.FailureCode = failureCode ?? "firebase_delete_failed";

            db.PendingFirebaseDeletions.Add(new PendingFirebaseDeletion
            {
                DeletionId = deletionId,
                FirebaseUid = uid,
                AttemptCount = 1,
                NextAttemptAtUtc = now.AddMinutes(2),
                LastErrorCode = auditLog.FailureCode,
                CreatedAtUtc = now
            });
        }

        await db.SaveChangesAsync(cancellationToken);
        await tx.CommitAsync(cancellationToken);
    }

    private async Task<string> GetLatestChainHashAsync(Guid excludeDeletionId, CancellationToken cancellationToken)
    {
        var previous = await db.AccountDeletionAuditLogs
            .AsNoTracking()
            .Where(x => x.DeletionId != excludeDeletionId && x.RecordHash != "")
            .OrderByDescending(x => x.SequenceNumber)
            .Select(x => x.RecordHash)
            .FirstOrDefaultAsync(cancellationToken);

        return string.IsNullOrWhiteSpace(previous)
            ? AccountDeletionAuditHasher.GenesisHash
            : previous;
    }

    private static long ComputeAdvisoryLockKey(string uid)
    {
        var digest = SHA256.HashData(Encoding.UTF8.GetBytes($"acct-delete:{uid}"));
        return BitConverter.ToInt64(digest, 0);
    }
}
