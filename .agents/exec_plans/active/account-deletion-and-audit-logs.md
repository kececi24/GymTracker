# ExecPlan: Account Deletion & Legal Deletion Audit System

## 1. Goal & Scope
Implement end-to-end, backend-driven account deletion from the Flutter Profile screen (`profile_page.dart`) with re-authentication, full PostgreSQL erasure across all user-owned tables, Firebase Auth revocation/deletion, zombie-account prevention, zero-PII legal deletion audit logs (3-year retention + SHA-256 hash chain), and a secure developer/compliance API to inspect and verify deletion records.

## 2. Scope & Non-goals
- **In scope:**
  - `backend/GymTracker.Api/`: new audit/tombstone/retry EF entities + migration, `AccountDeletionService` (topological ordered `ExecuteDeleteAsync` preserving `ON DELETE RESTRICT`), `IFirebaseAccountAdminClient` (`VerifyIdTokenAsync`, `RevokeRefreshTokensAsync`, `DeleteUserAsync`), `AccountDeletionEndpoints` (`DELETE /api/users/{uid}` + `/api/admin/account-deletions/*` guarded by `X-Compliance-Api-Key`), `AccountDeletionMaintenanceService`, production release switches (without breaking current dev/test mode).
  - `mobile/`: destructive `GymActionCard` below `SIGN OUT` in `profile_page.dart`, brief info + password-only `AuthField` sheet (Google re-auth fallback for Google-only accounts), `AuthRepository` re-auth methods, `ProfileRepository.deleteAccount`, `AuthController.deleteAccount` with full local teardown (Drift, onboarding draft, `PasswordResetCooldownStore`, saved collage, `imageCache`, `_themeMode`, FCM), deletion receipt display.
  - `docs/`: `docs/Account_Deletion_And_Release_Checklist.md`, `docs/API_Reference.md`, `.env.example`, `compose.yaml`.
  - Automated tests in `backend/GymTracker.Api.Tests/` and `mobile/test/`.
- **Non-goals (explicitly excluded by user):**
  - Do NOT delete rows from `auth_email_rate_limits` during account deletion (keep as-is, TTL-pruned by `AuthEmailRateLimitCleanupService`).
  - Do NOT modify `docs/Requirements_Specification.md` or `landing/index.html` (user hosts privacy policy externally and will supply the live link after implementation).
  - Do NOT break current testing authentication mechanism (`AllowDevelopmentTokens` / unsigned test JWTs remain working in dev/test; production verification is opt-in via config for release).

## 3. Architecture & Key Decisions
- **Backend-driven deletion:** Mobile pauses sync -> re-authenticates -> calls `DELETE /api/users/{uid}` with fresh ID token -> backend atomically erases PostgreSQL + writes audit log + tombstone -> calls Firebase Admin `RevokeRefreshTokensAsync` + `DeleteUserAsync` (with `pending_firebase_deletions` retry queue on transient failure) -> returns receipt -> mobile wipes all local state & signs out.
- **Preserving `ON DELETE RESTRICT`:** Keep existing `Restrict` FKs on `scheduled_sessions` and `workout_records` for normal CRUD safety; erase in strict topological dependency order inside a single ACID transaction with `pg_advisory_xact_lock`, recording exact per-table deleted counts into `erasure_manifest_json`.
- **Zero-PII legal deletion audit log (`account_deletion_audit_logs`):** Detached (no FK to `user_accounts`), stores keyed `HMAC-SHA256` hashes (`subject_uid_hash`, `email_hash`), timestamps, counts-only `erasure_manifest_json`, 3-year `retention_expires_at_utc`, and SHA-256 hash chain (`prev_record_hash`, `record_hash`).
- **Secure developer/compliance API:** `/api/admin/account-deletions` (`GET`, `GET /{deletionId}`, `POST /verify`, `GET /integrity-check`) protected by constant-time `X-Compliance-Api-Key` header (returns `404` when unconfigured, inaccessible to user JWTs).

## 4. Discoveries & Blockers
- Preflight verified: `.NET 10.0.201`, local `dotnet-ef 10.0.14`, Docker 29.9.2, Flutter/Dart SDK.
- Fixed PostgreSQL `jsonb` key-reordering & whitespace normalization in `AccountDeletionAuditHasher.ComputeRecordHash` by canonicalizing `erasure_manifest_json` and truncating audit timestamps to exact millisecond boundaries before SHA-256 chain hashing.
- Extracted `savedCollageCleanerProvider` in `auth_controller.dart` (overridden in `test_harness.dart`) so widget tests do not hit `path_provider` platform channels during `FakeAsync` runs.
- Note: 2 pre-existing tests in `mobile/test/home_tab_test.dart` fail due to hardcoded `"Sun Dec 6"` date expectations unrelated to this workstream.

## 5. Validation Plan & Evidence
- `dotnet build GymTracker.slnx --no-restore -m:1 -p:UseSharedCompilation=false` — 0 warnings, 0 errors.
- `dotnet format whitespace GymTracker.slnx --verify-no-changes --no-restore` — exit 0.
- `dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api --no-build` — no pending changes.
- EF migration rollback (`20261214112525_AddUserSexPreference`) and re-upgrade (`20261214125304_AddAccountDeletionAuditAndTombstones`) against PostgreSQL 17 — exit 0.
- `dotnet test GymTracker.slnx --no-build` — **251/251 passed** (including all 4 new `AccountDeletionTests` cases).
- `dart format --output=none --set-exit-if-changed mobile/lib mobile/test` — 87 files, 0 changed.
- `flutter analyze` — No issues found.
- `flutter test test/account_deletion_test.dart` — **2/2 passed** (full `flutter test`: 101 passed, 2 pre-existing `home_tab_test.dart` hardcoded-date failures).
- Disposable `gymtracker-test-pg` container stopped and removed.

## 6. Remaining Work
- [x] Complete preflight check
- [x] Add EF Core entities, DbContext config, and migration
- [x] Implement backend auth hardening, Firebase Admin delete, deletion service, compliance API, and maintenance service
- [x] Implement mobile UI, re-auth, and full local teardown
- [x] Add backend & mobile tests and teammate documentation
- [x] Run full verification suites and verify migration rollback/re-upgrade
- [ ] Plug in live Privacy Policy / Web Deletion URL once provided by user
- [ ] Commit/push only after explicit user review and approval
