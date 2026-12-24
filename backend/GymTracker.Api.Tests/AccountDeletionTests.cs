using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymTracker.Api.AccountDeletion;
using GymTracker.Api.Auth;
using GymTracker.Api.Data;
using GymTracker.Api.Endpoints;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Xunit;

namespace GymTracker.Api.Tests;

[Collection(PostgresApiCollection.Name)]
public sealed partial class AccountDeletionTests(PostgresApiFactory baseFactory)
{
    private const string TestComplianceKey = "test-compliance-secret-key-2026";
    private const string TestAuditHmacKey = "test-audit-hmac-pepper-2026";

    [Fact]
    public async Task DeleteAccount_ErasesAllUserTables_HandlesRestrictFks_PreventsZombieResurrection_AndWritesZeroPiiAuditLog()
    {
        var firebaseStub = new RecordingFirebaseAccountAdminClient();
        var emailStub = new RecordingAuthEmailSender();
        await using var factory = CreateConfiguredFactory(firebaseStub, emailStub);
        using var ownerClient = factory.CreateClient();
        using var friendClient = factory.CreateClient();

        var suffix = Guid.NewGuid().ToString("N")[..10];
        var ownerUid = $"del-owner-{suffix}";
        var ownerEmail = $"owner-{suffix}@example.com";
        var friendUid = $"del-friend-{suffix}";
        var friendEmail = $"friend-{suffix}@example.com";

        var now = DateTimeOffset.UtcNow;
        var ownerJwt = PostgresApiFactory.CreateFirebaseJwt(
            ownerUid,
            ownerEmail,
            authTimeUtc: now,
            issuedAtUtc: now.AddSeconds(-5));
        ownerClient.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ownerJwt);

        var friendJwt = PostgresApiFactory.CreateFirebaseJwt(friendUid, friendEmail, authTimeUtc: now, issuedAtUtc: now);
        friendClient.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", friendJwt);

        Guid friendImportedProgramId;
        var rateLimitKey = $"verification_uid_{ownerUid}";

        // Seed data across all 17 user-owned tables + an unlinked auth_email_rate_limits row (which must remain untouched).
        await using (var seedScope = factory.Services.CreateAsyncScope())
        {
            var db = seedScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();

            var exerciseId = await db.Exercises.Select(e => e.Id).FirstAsync();

            db.UserAccounts.AddRange(
                new UserAccount
                {
                    FirebaseUid = ownerUid,
                    Email = ownerEmail,
                    AuthProvider = "password",
                    DisplayName = "Delete Target User",
                    Age = 29,
                    Sex = "male",
                    HeightCm = 180,
                    WeightKg = 82.5m,
                    AvatarBytes = [1, 2, 3, 4],
                    GymStory = "Sensitive personal story",
                    AiInternalReview = "Sensitive AI review",
                    CreatedAtUtc = now,
                    UpdatedAtUtc = now
                },
                new UserAccount
                {
                    FirebaseUid = friendUid,
                    Email = friendEmail,
                    AuthProvider = "password",
                    DisplayName = "Friend User",
                    CreatedAtUtc = now,
                    UpdatedAtUtc = now
                });

            db.UserGoals.Add(new UserGoal
            {
                Id = Guid.NewGuid(),
                OwnerUid = ownerUid,
                GoalType = "Strength",
                Title = "Bench 100kg",
                IsPrimary = true,
                IsActive = true,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });

            var ownerProgramId = Guid.NewGuid();
            var ownerVersionId = Guid.NewGuid();
            db.TrainingPrograms.Add(new TrainingProgram
            {
                Id = ownerProgramId,
                OwnerUid = ownerUid,
                Name = "PPL v1",
                CurrentVersionId = ownerVersionId,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
            db.ProgramVersions.Add(new ProgramVersion
            {
                Id = ownerVersionId,
                ProgramId = ownerProgramId,
                VersionNumber = 1,
                Name = "PPL v1",
                CreatedAtUtc = now
            });
            db.ProgramVersionExercises.Add(new ProgramVersionExercise
            {
                Id = Guid.NewGuid(),
                ProgramVersionId = ownerVersionId,
                ExerciseId = exerciseId,
                DisplayOrder = 1,
                TargetSets = 3,
                TargetReps = 8
            });

            // Owner's own import operation
            db.ProgramImportOperations.Add(new ProgramImportOperation
            {
                OwnerUid = ownerUid,
                IdempotencyKey = $"imp-owner-{suffix}",
                SourceProgramId = Guid.NewGuid(),
                ImportedProgramId = ownerProgramId,
                CreatedAtUtc = now
            });

            // Friend's independent cloned program imported from owner (must survive deletion!)
            friendImportedProgramId = Guid.NewGuid();
            var friendVersionId = Guid.NewGuid();
            db.TrainingPrograms.Add(new TrainingProgram
            {
                Id = friendImportedProgramId,
                OwnerUid = friendUid,
                Name = "Friend Cloned PPL",
                CurrentVersionId = friendVersionId,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
            db.ProgramVersions.Add(new ProgramVersion
            {
                Id = friendVersionId,
                ProgramId = friendImportedProgramId,
                VersionNumber = 1,
                Name = "Friend Cloned PPL",
                CreatedAtUtc = now
            });
            db.ProgramImportOperations.Add(new ProgramImportOperation
            {
                OwnerUid = friendUid,
                IdempotencyKey = $"imp-friend-{suffix}",
                SourceProgramId = ownerProgramId,
                ImportedProgramId = friendImportedProgramId,
                CreatedAtUtc = now
            });

            // Workout referencing ownerVersionId (ON DELETE RESTRICT)
            var workoutId = Guid.NewGuid();
            db.WorkoutRecords.Add(new WorkoutRecord
            {
                Id = workoutId,
                OwnerUid = ownerUid,
                PerformedAtUtc = now.AddHours(-2),
                ProgramVersionId = ownerVersionId,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
            db.WorkoutSets.Add(new WorkoutSet
            {
                Id = Guid.NewGuid(),
                WorkoutId = workoutId,
                DisplayOrder = 1,
                ExerciseId = exerciseId,
                Repetitions = 10,
                LoadKg = 60
            });
            db.WorkoutSyncOperations.Add(new WorkoutSyncOperation
            {
                OwnerUid = ownerUid,
                OperationId = Guid.NewGuid(),
                RequestHash = "abc123",
                WorkoutId = workoutId,
                ResponseStatusCode = 201,
                ResponseJson = "{}",
                CreatedAtUtc = now
            });

            // ScheduledSession referencing BOTH ownerVersionId and completed workoutId (both ON DELETE RESTRICT!)
            var sessionId = Guid.NewGuid();
            db.ScheduledSessions.Add(new ScheduledSession
            {
                Id = sessionId,
                OwnerUid = ownerUid,
                StartAtUtc = now.AddHours(3),
                DisplayTimezone = "UTC",
                ProgramVersionId = ownerVersionId,
                CompletedWorkoutId = workoutId
            });
            db.JointWorkoutInvitations.Add(new JointWorkoutInvitation
            {
                Id = Guid.NewGuid(),
                ScheduledSessionId = sessionId,
                InviteeUid = friendUid,
                Status = JointWorkoutInvitationStatus.Pending,
                CreatedAtUtc = now
            });

            var firstUid = string.CompareOrdinal(ownerUid, friendUid) < 0 ? ownerUid : friendUid;
            var secondUid = firstUid == ownerUid ? friendUid : ownerUid;
            var friendConnId = Guid.NewGuid();
            db.FriendConnections.Add(new FriendConnection
            {
                Id = friendConnId,
                FirstUid = firstUid,
                SecondUid = secondUid,
                RequestedByFirst = firstUid == ownerUid,
                Status = FriendConnectionStatus.Accepted,
                RequestedAtUtc = now
            });
            db.WorkoutShares.Add(new WorkoutShare
            {
                Id = Guid.NewGuid(),
                WorkoutId = workoutId,
                FriendConnectionId = friendConnId,
                RecipientUid = friendUid,
                SharedAtUtc = now
            });

            db.TransformationPhotos.Add(new TransformationPhotoRecord
            {
                OwnerUid = ownerUid,
                Pose = "front",
                Slot = 1,
                ImageBytes = [9, 8, 7],
                TakenAtUtc = now
            });

            var convoId = Guid.NewGuid();
            db.CoachConversations.Add(new CoachConversation
            {
                Id = convoId,
                OwnerUid = ownerUid,
                Purpose = CoachPurposes.Insights,
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });
            db.CoachPurposePermissions.Add(new CoachPurposePermission
            {
                OwnerUid = ownerUid,
                Purpose = CoachPurposes.Insights,
                Status = CoachPermissionStatuses.Granted,
                UpdatedAtUtc = now
            });
            var customExerciseId = $"custom-{suffix}-belt-squat";
            db.Exercises.Add(new Exercise
            {
                Id = customExerciseId,
                OwnerUid = ownerUid,
                Name = "Belt Squat Machine",
                PrimaryMuscleGroup = "Leg",
                Category = "Resistance",
                DefaultEquipment = "Custom",
                Description = string.Empty,
                PrimaryTargetId = "leg",
                IsSelectable = true
            });
            db.WorkoutSets.Add(new WorkoutSet
            {
                Id = Guid.NewGuid(),
                WorkoutId = workoutId,
                DisplayOrder = 2,
                ExerciseId = customExerciseId,
                Repetitions = 12,
                LoadKg = 80
            });
            db.CoachMessages.Add(new CoachMessage
            {
                Id = Guid.NewGuid(),
                ConversationId = convoId,
                Role = "user",
                Text = "Help me plan a cut",
                CreatedAtUtc = now
            });

            db.DeviceTokens.Add(new DeviceToken
            {
                Id = Guid.NewGuid(),
                OwnerUid = ownerUid,
                Token = $"fcm-token-{suffix}",
                Platform = "android",
                CreatedAtUtc = now,
                UpdatedAtUtc = now
            });

            // Intentionally unlinked rate limit row — must remain untouched per specification.
            db.AuthEmailRateLimits.Add(new AuthEmailRateLimit
            {
                LimitKey = rateLimitKey,
                Kind = "verification",
                RequestMsJson = "[]",
                ExpiresAtUtc = now.AddHours(2),
                UpdatedAtUtc = now
            });

            await db.SaveChangesAsync();
        }

        // Execute DELETE /api/users/{uid}
        var deleteResponse = await ownerClient.DeleteAsync($"/api/users/{ownerUid}");
        Assert.Equal(HttpStatusCode.OK, deleteResponse.StatusCode);

        var receipt = await deleteResponse.Content.ReadFromJsonAsync<AccountDeletionReceiptResponse>();
        Assert.NotNull(receipt);
        Assert.NotEqual(Guid.Empty, receipt.DeletionId);
        Assert.Equal(AccountDeletionStatuses.Completed, receipt.Status);
        Assert.Equal(1096, receipt.LegalLogRetentionDays);
        Assert.Equal(1, receipt.ErasedSummary["user_accounts"]);
        Assert.Equal(1, receipt.ErasedSummary["scheduled_sessions"]);
        Assert.Equal(1, receipt.ErasedSummary["workout_records"]);
        Assert.Equal(2, receipt.ErasedSummary["workout_sets"]);
        Assert.Equal(1, receipt.ErasedSummary["training_programs"]);
        Assert.Equal(1, receipt.ErasedSummary["transformation_photos"]);
        Assert.Equal(1, receipt.ErasedSummary["coach_messages"]);
        Assert.Equal(1, receipt.ErasedSummary["coach_purpose_permissions"]);
        Assert.Equal(1, receipt.ErasedSummary["custom_exercises"]);
        Assert.Equal(1, receipt.ErasedSummary["device_tokens"]);
        Assert.Equal(1, receipt.ErasedSummary["friend_connections"]);
        Assert.Equal(1, receipt.ErasedSummary["workout_shares"]);
        Assert.Equal(1, receipt.ErasedSummary["joint_workout_invitations"]);

        // Firebase Admin SDK must have revoked tokens and deleted the user.
        Assert.Contains(ownerUid, firebaseStub.RevokedUids);
        Assert.Contains(ownerUid, firebaseStub.DeletedUids);

        // Confirmation email is sent with no audit log/receipt ID and welcomes the user back anytime.
        var sentEmail = Assert.Single(emailStub.Sent);
        Assert.Equal(AuthEmailKind.AccountDeleted, sentEmail.Kind);
        Assert.Equal(ownerEmail, sentEmail.Email);
        Assert.Equal(string.Empty, sentEmail.ActionUrl);
        var renderedHtml = AuthEmailTemplates.RenderHtml(AuthEmailKind.AccountDeleted, sentEmail.ActionUrl);
        var renderedText = AuthEmailTemplates.RenderText(AuthEmailKind.AccountDeleted, sentEmail.ActionUrl);
        Assert.DoesNotContain(receipt.DeletionId.ToString("D"), renderedHtml, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("audit", renderedHtml, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("receipt", renderedHtml, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("return", renderedHtml, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("return", renderedText, StringComparison.OrdinalIgnoreCase);

        // Verify zero remaining rows across all 17 user-owned tables, friend's data preserved,
        // auth_email_rate_limits untouched, and audit record contains zero raw PII.
        await using (var verifyScope = factory.Services.CreateAsyncScope())
        {
            var db = verifyScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();

            Assert.Equal(0, await db.UserAccounts.CountAsync(x => x.FirebaseUid == ownerUid));
            Assert.Equal(0, await db.UserGoals.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.TrainingPrograms.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.WorkoutRecords.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.ScheduledSessions.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.TransformationPhotos.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.CoachConversations.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.CoachPurposePermissions.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.Exercises.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.DeviceTokens.CountAsync(x => x.OwnerUid == ownerUid));
            Assert.Equal(0, await db.FriendConnections.CountAsync(x => x.FirstUid == ownerUid || x.SecondUid == ownerUid));
            Assert.Equal(0, await db.WorkoutShares.CountAsync(x => x.RecipientUid == ownerUid));
            Assert.Equal(0, await db.JointWorkoutInvitations.CountAsync(x => x.InviteeUid == ownerUid));

            // Friend's account and cloned program must remain intact.
            Assert.Equal(1, await db.UserAccounts.CountAsync(x => x.FirebaseUid == friendUid));
            Assert.Equal(1, await db.TrainingPrograms.CountAsync(x => x.Id == friendImportedProgramId));

            // auth_email_rate_limits intentionally untouched.
            Assert.Equal(1, await db.AuthEmailRateLimits.CountAsync(x => x.LimitKey == rateLimitKey));

            // Audit log exists, has hash chain populated, 3-year retention, and zero raw PII.
            var audit = await db.AccountDeletionAuditLogs.SingleAsync(x => x.DeletionId == receipt.DeletionId);
            Assert.DoesNotContain(ownerUid, audit.SubjectUidHash, StringComparison.OrdinalIgnoreCase);
            Assert.DoesNotContain(ownerEmail, audit.EmailHash ?? string.Empty, StringComparison.OrdinalIgnoreCase);
            Assert.DoesNotContain(ownerUid, audit.ErasureManifestJson, StringComparison.OrdinalIgnoreCase);
            Assert.DoesNotContain(ownerEmail, audit.ErasureManifestJson, StringComparison.OrdinalIgnoreCase);
            Assert.NotEmpty(audit.PrevRecordHash);
            Assert.NotEmpty(audit.RecordHash);
            Assert.True(audit.RetentionExpiresAtUtc >= now.AddDays(1095));
        }

        // Zombie-account prevention: replaying the deleted user's still-unexpired JWT must fail 401
        // and MUST NOT auto-provision user_accounts.
        var replayProfile = await ownerClient.GetAsync($"/api/users/{ownerUid}/profile");
        Assert.Equal(HttpStatusCode.Unauthorized, replayProfile.StatusCode);

        await using (var zombieCheckScope = factory.Services.CreateAsyncScope())
        {
            var db = zombieCheckScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(0, await db.UserAccounts.CountAsync(x => x.FirebaseUid == ownerUid));
        }

        // Compliance API verification: unauthorized without key, works with X-Compliance-Api-Key.
        using var anonClient = factory.CreateClient();
        var missingKey = await anonClient.GetAsync($"/api/admin/account-deletions/{receipt.DeletionId}");
        Assert.Equal(HttpStatusCode.Unauthorized, missingKey.StatusCode);

        using var wrongKeyRequest = new HttpRequestMessage(HttpMethod.Get, $"/api/admin/account-deletions/{receipt.DeletionId}");
        wrongKeyRequest.Headers.Add(AccountDeletionEndpoints.ComplianceApiKeyHeader, "wrong-key");
        var wrongKey = await anonClient.SendAsync(wrongKeyRequest);
        Assert.Equal(HttpStatusCode.Forbidden, wrongKey.StatusCode);

        using var complianceClient = factory.CreateClient();
        complianceClient.DefaultRequestHeaders.Add(AccountDeletionEndpoints.ComplianceApiKeyHeader, TestComplianceKey);

        var byId = await complianceClient.GetFromJsonAsync<AccountDeletionAuditRecordResponse>(
            $"/api/admin/account-deletions/{receipt.DeletionId}");
        Assert.NotNull(byId);
        Assert.Equal(receipt.DeletionId, byId.DeletionId);
        Assert.Equal(AccountDeletionStatuses.Completed, byId.Status);

        var verifyByEmail = await complianceClient.PostAsJsonAsync(
            "/api/admin/account-deletions/verify",
            new VerifyAccountDeletionRequest(Uid: null, Email: ownerEmail.ToUpperInvariant()));
        Assert.Equal(HttpStatusCode.OK, verifyByEmail.StatusCode);
        var verification = await verifyByEmail.Content.ReadFromJsonAsync<AccountDeletionVerificationResponse>();
        Assert.NotNull(verification);
        Assert.True(verification.Deleted);
        Assert.Contains(verification.Records, r => r.DeletionId == receipt.DeletionId);

        var integrity = await complianceClient.GetFromJsonAsync<AccountDeletionIntegrityResponse>(
            "/api/admin/account-deletions/integrity-check");
        Assert.NotNull(integrity);
        Assert.True(integrity.Valid);
        Assert.True(integrity.CheckedRecordCount >= 1);
    }

    [Fact]
    public async Task DeleteAccount_RejectsStaleAuthTime_AndPreservesUserData()
    {
        var firebaseStub = new RecordingFirebaseAccountAdminClient();
        await using var factory = CreateConfiguredFactory(firebaseStub, new RecordingAuthEmailSender());
        using var client = factory.CreateClient();

        var uid = $"del-stale-{Guid.NewGuid():N}"[..20];
        var email = $"{uid}@example.com";
        var now = DateTimeOffset.UtcNow;

        // Fresh token to create account first
        var freshJwt = PostgresApiFactory.CreateFirebaseJwt(uid, email, authTimeUtc: now, issuedAtUtc: now);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", freshJwt);
        var sessionResp = await client.PostAsync("/api/auth/session", null);
        Assert.Equal(HttpStatusCode.OK, sessionResp.StatusCode);

        // Stale auth_time (20 minutes old, limit is 5 minutes)
        var staleJwt = PostgresApiFactory.CreateFirebaseJwt(
            uid,
            email,
            authTimeUtc: now.AddMinutes(-20),
            issuedAtUtc: now);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", staleJwt);

        var deleteResp = await client.DeleteAsync($"/api/users/{uid}");
        Assert.Equal(HttpStatusCode.Forbidden, deleteResp.StatusCode);
        var error = await deleteResp.Content.ReadFromJsonAsync<AccountDeletionErrorResponse>();
        Assert.NotNull(error);
        Assert.Equal("reauthentication_required", error.Code);

        Assert.Empty(firebaseStub.DeletedUids);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
        Assert.Equal(1, await db.UserAccounts.CountAsync(x => x.FirebaseUid == uid));
    }

    [Fact]
    public async Task DeleteAccount_CannotDeleteAnotherUsersAccount()
    {
        var firebaseStub = new RecordingFirebaseAccountAdminClient();
        await using var factory = CreateConfiguredFactory(firebaseStub, new RecordingAuthEmailSender());
        using var attacker = factory.CreateClient();
        var attackerUid = $"attacker-{Guid.NewGuid():N}"[..20];
        attacker.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue(
            "Bearer",
            PostgresApiFactory.CreateFirebaseJwt(attackerUid, $"{attackerUid}@example.com"));

        var response = await attacker.DeleteAsync("/api/users/someone-else-uid");
        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        Assert.Empty(firebaseStub.DeletedUids);
    }

    [Fact]
    public async Task DeleteAccount_TransientFirebaseFailure_QueuesReconciliation_AndRecoversToCompleted()
    {
        var firebaseStub = new RecordingFirebaseAccountAdminClient { ThrowOnDelete = true };
        await using var factory = CreateConfiguredFactory(firebaseStub, new RecordingAuthEmailSender());
        using var client = factory.CreateClient();

        var uid = $"del-retry-{Guid.NewGuid():N}"[..20];
        var email = $"{uid}@example.com";
        var now = DateTimeOffset.UtcNow;
        var jwt = PostgresApiFactory.CreateFirebaseJwt(uid, email, authTimeUtc: now, issuedAtUtc: now);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", jwt);

        var sessionResp = await client.PostAsync("/api/auth/session", null);
        Assert.Equal(HttpStatusCode.OK, sessionResp.StatusCode);

        var deleteResp = await client.DeleteAsync($"/api/users/{uid}");
        Assert.Equal(HttpStatusCode.OK, deleteResp.StatusCode);
        var receipt = await deleteResp.Content.ReadFromJsonAsync<AccountDeletionReceiptResponse>();
        Assert.NotNull(receipt);
        Assert.Equal(AccountDeletionStatuses.PartialFailure, receipt.Status);

        // Verify pending reconciliation entry exists while DB user is already erased.
        await using (var checkScope = factory.Services.CreateAsyncScope())
        {
            var db = checkScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(0, await db.UserAccounts.CountAsync(x => x.FirebaseUid == uid));
            Assert.Equal(1, await db.PendingFirebaseDeletions.CountAsync(x => x.DeletionId == receipt.DeletionId));
        }

        // Recover Firebase Admin and run reconciliation.
        firebaseStub.ThrowOnDelete = false;
        await using (var reconcileScope = factory.Services.CreateAsyncScope())
        {
            var service = reconcileScope.ServiceProvider.GetRequiredService<AccountDeletionService>();
            var reconciled = await service.TryReconcilePendingFirebaseDeletionAsync(receipt.DeletionId, CancellationToken.None);
            Assert.True(reconciled);

            var db = reconcileScope.ServiceProvider.GetRequiredService<GymTrackerDbContext>();
            Assert.Equal(0, await db.PendingFirebaseDeletions.CountAsync(x => x.DeletionId == receipt.DeletionId));
            var audit = await db.AccountDeletionAuditLogs.SingleAsync(x => x.DeletionId == receipt.DeletionId);
            Assert.Equal(AccountDeletionStatuses.Completed, audit.Status);
            Assert.Null(audit.FailureCode);
            Assert.NotEmpty(audit.RecordHash);
        }

        Assert.Contains(uid, firebaseStub.DeletedUids);
    }

    private Microsoft.AspNetCore.Mvc.Testing.WebApplicationFactory<Program> CreateConfiguredFactory(
        IFirebaseAccountAdminClient firebaseAdminClient,
        IAuthEmailSender authEmailSender) =>
        baseFactory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["AccountDeletion:AuditHmacKey"] = TestAuditHmacKey,
                    ["AccountDeletion:ComplianceApiKey"] = TestComplianceKey,
                    ["AccountDeletion:AllowLocalStubFirebaseDeletion"] = "false",
                    ["AccountDeletion:EnforceRecentReauth"] = "true",
                    ["AccountDeletion:ReauthMaxAgeSeconds"] = "300",
                    ["AuthEmail:ResendApiKey"] = "re_test_account_deleted"
                });
            });
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IFirebaseAccountAdminClient>();
                services.AddSingleton(firebaseAdminClient);
                services.RemoveAll<IAuthEmailSender>();
                services.AddSingleton(authEmailSender);
            });
        });

    private sealed class RecordingFirebaseAccountAdminClient : IFirebaseAccountAdminClient
    {
        public bool IsConfigured => true;
        public bool ThrowOnDelete { get; set; }
        public List<string> RevokedUids { get; } = [];
        public List<string> DeletedUids { get; } = [];

        public Task<VerifiedFirebaseToken> VerifyIdTokenAsync(
            string rawToken,
            bool checkRevoked,
            CancellationToken cancellationToken = default) =>
            throw new NotSupportedException();

        public Task RevokeRefreshTokensAsync(string uid, CancellationToken cancellationToken = default)
        {
            if (ThrowOnDelete)
            {
                throw new InvalidOperationException("Simulated Firebase Admin outage.");
            }

            RevokedUids.Add(uid);
            return Task.CompletedTask;
        }

        public Task DeleteUserAsync(string uid, CancellationToken cancellationToken = default)
        {
            if (ThrowOnDelete)
            {
                throw new InvalidOperationException("Simulated Firebase Admin outage.");
            }

            DeletedUids.Add(uid);
            return Task.CompletedTask;
        }
    }

    private sealed class RecordingAuthEmailSender : IAuthEmailSender
    {
        public List<(AuthEmailKind Kind, string Email, string ActionUrl)> Sent { get; } = [];

        public Task SendAsync(
            AuthEmailKind kind,
            string recipientEmail,
            string actionUrl,
            CancellationToken cancellationToken = default)
        {
            Sent.Add((kind, recipientEmail, actionUrl));
            return Task.CompletedTask;
        }
    }
}
