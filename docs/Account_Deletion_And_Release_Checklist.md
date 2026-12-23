# Account Deletion & Production Release Checklist

This guide documents GymTracker's backend-driven account deletion architecture, legal deletion audit log system, how developers/compliance officers inspect deletion records, and **which security switches teammates MUST enable before releasing to real users**.

---

## 1. Testing Mode (Now) vs. Production Release Mode (Launch)

To avoid disrupting active development and automated integration tests (`dev:<uid>` and unsigned test JWTs), relaxed testing defaults remain active in local dev/CI. **Before launching to real users on Google Play, every production setting below MUST be configured in your deployment secret manager:**

| Setting (Env Var) | Testing / Dev (Now) | Production Release (Mandatory) | Why It Matters |
| --- | --- | --- | --- |
| `FirebaseAuth__AllowDevelopmentTokens` | `true` | **`false`** | Disables synthetic `dev:<uid>` and `expired:` bearer tokens. |
| `FirebaseAuth__VerifySignatureAndRevocation` | `false` | **`true`** | Verifies RS256 Firebase JWT signatures and token revocation (`checkRevoked: true`) via Firebase Admin SDK. |
| `AccountDeletion__AllowLocalStubFirebaseDeletion` | `true` | **`false`** | Requires real Firebase Admin credentials (`Fcm__ServiceAccountJson` / `AuthEmail__FirebaseServiceAccountJson`) so `RevokeRefreshTokensAsync` and `DeleteUserAsync` always execute against Firebase Auth. |
| `AccountDeletion__AuditHmacKey` | empty (dev fallback) | **Unique 32+ byte random secret** | Keyed `HMAC-SHA256` pepper for `subject_uid_hash` and `email_hash` in `account_deletion_audit_logs`. Never commit to Git; back up securely in your secret manager (rotating it changes future hash lookups). |
| `AccountDeletion__ComplianceApiKey` | empty (disabled `404`) | **Unique 32+ byte random secret** | Enables and protects `/api/admin/account-deletions/*` developer/compliance endpoints via constant-time `X-Compliance-Api-Key` header verification. |
| `AccountDeletion__EnforceRecentReauth` | `true` | **`true`** | Rejects deletion attempts whose Firebase JWT `auth_time` is older than `ReauthMaxAgeSeconds` (default `300` seconds / 5 minutes). |
| `AccountDeletion__RetentionDays` | `1096` | **`1096`** (3 years) | Satisfies KVKK Art. 7/3 (minimum 3 years) and CCPA (minimum 24 months) deletion record retention before automatic purge. |
| `AccountDeletion__PolicyVersion` | `2026-12` | Current active policy version | Stamped on every legal deletion audit record. |
| `AccountDeletion__PrivacyPolicyUrl` | *(pending live link)* | **Live web Privacy Policy / Web Deletion URL** | Configured once your hosted web privacy policy / Play Console account deletion URL is provided. |

> **Production Startup Guardrail:** When `ASPNETCORE_ENVIRONMENT=Production`, `Program.cs` emits `CRITICAL` startup logs if `AllowDevelopmentTokens=true`, `VerifySignatureAndRevocation=false`, `AllowLocalStubFirebaseDeletion=true`, or `AuditHmacKey` is missing. Treat those logs as release blockers.

---

## 2. How Complete Account Erasure Works

Account deletion is **backend-driven** (`DELETE /api/users/{uid}` in `backend/GymTracker.Api/Endpoints/AccountDeletionEndpoints.cs`, orchestrated by `AccountDeletionService`):

1. **Mobile (`ProfilePage` → `DELETE ACCOUNT` below `SIGN OUT`):**
   - Pauses `WorkoutSyncService` to prevent offline queue writes from racing with deletion.
   - Prompts for brief confirmation + **password-only re-authentication** (or **Google re-authentication** for Google-only accounts that have no password).
   - Obtains a force-refreshed Firebase ID token (`getIdToken(true)`) with a fresh `auth_time` and calls `DELETE /api/users/{uid}`.
   - On `200 OK`, wipes all local artifacts: FCM registration, Drift SQLite drafts/outbox (`clearAccountData`), onboarding draft JSON, `PasswordResetCooldownStore` (disk + static memory), exported transformation collage (`gymtracker-transformation.png`), Flutter `imageCache`, local theme state, and Google/Firebase sessions, then displays a simple `ACCOUNT DELETED` confirmation dialog (without exposing internal audit log IDs).
2. **PostgreSQL Topological Erasure (Preserving `ON DELETE RESTRICT`):**
   - `scheduled_sessions` and `workout_records` intentionally keep `DeleteBehavior.Restrict` on `program_version_id` and `completed_workout_id` so normal program edits can never silently destroy workout history.
   - `AccountDeletionService` acquires a per-user transactional advisory lock (`pg_advisory_xact_lock`) and executes ordered set-based `ExecuteDeleteAsync()` across all **17 user-owned tables** inside one ACID transaction:
     `joint_workout_invitations` → `scheduled_sessions` → `workout_shares` → `workout_sets` → `workout_records` → `workout_sync_operations` → `friend_connections` → `transformation_photos` → `coach_messages` → `coach_conversations` → `device_tokens` → `user_goals` → `program_import_operations` → `program_version_exercises` → `program_versions` → `training_programs` → `user_accounts`.
   - Other users' previously imported cloned programs remain intact (they are independent copies without the deleted user's PII).
   - **Intentional design decision on `auth_email_rate_limits`:** Left untouched during account deletion so users cannot delete/re-create accounts to bypass email throttling; rows are automatically TTL-pruned by `AuthEmailRateLimitCleanupService`.
3. **Zombie-Account Prevention:**
   - Inside the same DB transaction, a short-lived HMAC-keyed row is inserted into `deleted_account_tombstones` (default 2-hour TTL, exceeding Firebase's 1-hour JWT lifetime).
   - `FirebaseAuthenticationHandler` checks `deleted_account_tombstones` and immediately rejects replayed tokens with `401 Unauthorized` before any endpoint can call `UserAccountPersistence.EnsureExistsAsync`.
4. **Firebase Auth Deletion & Partial-Failure Recovery:**
   - Calls `RevokeRefreshTokensAsync(uid)` and `DeleteUserAsync(uid)` via `IFirebaseAccountAdminClient`.
   - If Firebase Admin transiently fails after Postgres commit, the audit record is marked `partial_failure` (sanitized `failure_code` only) and queued in `pending_firebase_deletions`. `AccountDeletionMaintenanceService` retries with exponential backoff every 2 minutes, hard-deletes the queue row immediately upon success, and finalizes the audit record as `completed`.

---

## 3. Legal Deletion Audit Logs & Developer Access API

The `account_deletion_audit_logs` table has **no foreign key to `user_accounts`** and stores **zero raw PII** (no email, UID, display name, health metrics, photos, coach messages, or workout content). Each completed record contains:

- `deletion_id` (unique UUID stored strictly in the server-side legal audit ledger; never shown in the app UI or included in the confirmation email — the optional Resend email simply confirms deletion and welcomes the user back anytime)
- `subject_uid_hash` & `email_hash` (keyed `HMAC-SHA256` digests using `AccountDeletion:AuditHmacKey`)
- `auth_provider`, `request_channel`, `actor_type`, `legal_basis`, `policy_version`
- `reauthenticated_at_utc`, `requested_at_utc`, `db_erased_at_utc`, `firebase_deleted_at_utc`, `completed_at_utc`
- `status`, sanitized `failure_code` (if any), and `erasure_manifest_json` (exact erased row counts per table — counts only)
- `retention_expires_at_utc` (default 3 years; auto-pruned afterwards by `AccountDeletionMaintenanceService`)
- `prev_record_hash` & `record_hash` (SHA-256 tamper-evident hash chain)

### Accessing & Verifying Logs (Developer / Compliance API)

Set `AccountDeletion__ComplianceApiKey` in your environment (never expose it in the mobile client). All endpoints below require the `X-Compliance-Api-Key` header and never accept end-user Firebase JWTs:

1. **List recent deletion logs:**
   ```http
   GET /api/admin/account-deletions?status=completed&limit=50
   X-Compliance-Api-Key: <COMPLIANCE_API_KEY>
   ```
2. **Fetch a specific legal receipt:**
   ```http
   GET /api/admin/account-deletions/<deletion-uuid>
   X-Compliance-Api-Key: <COMPLIANCE_API_KEY>
   ```
3. **Prove a specific email or UID was erased (zero-PII HMAC lookup):**
   ```http
   POST /api/admin/account-deletions/verify
   X-Compliance-Api-Key: <COMPLIANCE_API_KEY>
   Content-Type: application/json

   { "email": "user@example.com" }
   ```
   *(The API computes the keyed HMAC strictly in memory without logging the input email/UID and returns matching non-PII deletion proof records.)*
4. **Verify hash-chain tamper integrity:**
   ```http
   GET /api/admin/account-deletions/integrity-check
   X-Compliance-Api-Key: <COMPLIANCE_API_KEY>
   ```

---

## 4. Backup-Restore Replay SOP

If an older PostgreSQL backup (taken prior to a user's deletion) is ever restored in production:
1. Keep public API traffic paused until restoration completes.
2. Compare the restored `user_accounts` rows against the latest `account_deletion_audit_logs` ledger (comparing `HMAC-SHA256("uid:" + firebase_uid)` against `subject_uid_hash`) and re-erase any matching accounts before reopening traffic.
3. Keep automated PostgreSQL backup retention bounded (e.g., 14–30 days) and consistent with your hosted Privacy Policy.

---

## 5. External Privacy Policy & Google Play Data Safety Link

- **Hosted Privacy Policy / Web Account Deletion URL:** *(Pending — populate `AccountDeletion__PrivacyPolicyUrl` and Google Play Console Data Safety form once the live web URL is provided.)*
