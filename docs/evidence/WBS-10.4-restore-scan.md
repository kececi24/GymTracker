# WBS-10.4: Restore and scan regression

- **Date performed:** 2026-12-09
- **Tested revision:** `51a060a22ba211bd293ebcde3cd06332fda4e464` (`feat/wbs-10-4-restore-scan-regression`) on top of `main` `a9a1a9033956dc1635a5908b35821579115fbbae`
- **Result:** Restore **PASS** · Secrets **PASS** · Dependencies **PASS** · Image **PASS**

## Environment

- Docker server 28.4.0 with Compose v2.39.4
- PostgreSQL 17 (`postgres:17`) source and restore containers
- Trivy 0.69.3 (`aquasec/trivy:0.69.3`), matching the version used by CI
- .NET SDK 10.0.302 and the repository-pinned `dotnet-ef` 10.0.14
- No host installation of `psql`, `pg_dump`, `pg_restore`, or Trivy was required

The scripts are in [`scripts/restore-and-scan/`](../../scripts/restore-and-scan/) and the generated reports are in `artifacts/wbs-10.4/` (gitignored).

## Restore rehearsal

This repeats the WBS-10.2 procedure with realistic user data instead of catalogue-only rows.

Procedure:

1. Started a disposable PostgreSQL 17 source container.
2. Applied all 11 EF Core migrations with `dotnet ef database update`.
3. Loaded `seed.sql`, which covers accounts, programs and versions, workouts and sets, workout sync receipts, scheduled sessions, joint invitations, program import receipts, transformation photos, coach conversations and messages, and device tokens.
4. Dumped the source with `pg_dump --format=custom` (49,361 bytes, SHA-256 `65f346181bb8f41f9fdd4cd2e7d09b1022070f7ce19fa561121fb54937cf7449`).
5. Started a second disposable PostgreSQL 17 container and restored with `pg_restore --exit-on-error`. It completed without errors.
6. Compared every table by row count and by an MD5 digest of all rows (`row_to_json` ordered by JSON text), then checked sample records.

| Table | Source rows | Restored rows | Digest match |
|---|---:|---:|---|
| `coach_conversations` | 2 | 2 | Yes |
| `coach_messages` | 5 | 5 | Yes |
| `device_tokens` | 3 | 3 | Yes |
| `exercises` | 20 | 20 | Yes |
| `joint_workout_invitations` | 2 | 2 | Yes |
| `program_import_operations` | 1 | 1 | Yes |
| `program_template_exercises` | 12 | 12 | Yes |
| `program_templates` | 3 | 3 | Yes |
| `program_version_exercises` | 16 | 16 | Yes |
| `program_versions` | 4 | 4 | Yes |
| `scheduled_sessions` | 2 | 2 | Yes |
| `training_programs` | 3 | 3 | Yes |
| `transformation_photos` | 4 | 4 | Yes |
| `user_accounts` | 3 | 3 | Yes |
| `workout_records` | 4 | 4 | Yes |
| `workout_sets` | 16 | 16 | Yes |
| `workout_sync_operations` | 2 | 2 | Yes |

All 17 public tables contained data, and every count and full-table digest matched. The migration history also matched: 11 migrations, latest `20261207000000_DeviceResourceRegistration`.

Sample records:

| Check | Source and restored value |
|---|---|
| Owner profile | `Hamza Cevikbas\|muscle_gain\|78.40` |
| Published program snapshot | `Full Body Foundation\|v2\|published=true` |
| Owner workout volume | `12 sets, 67 reps` |
| Owner coach messages | `4` |

This closes the WBS-10.2 limitation that no user-generated records had been restored.

## Security scans

The secret and dependency scans ran against a clean `git archive HEAD` snapshot, matching a CI checkout without untracked local configuration. The image scan ran against `gymtracker-api:local`, built with `--pull` from `backend/GymTracker.Api/Dockerfile`.

| Scan | Scope | Findings | Result |
|---|---|---:|---|
| Repository secrets | Tracked repository files | 0 | PASS |
| Dependency vulnerabilities | Dependency lockfiles (`HIGH`, `CRITICAL`) | 0 | PASS |
| API image | `gymtracker-api:local` OS packages (`HIGH`, `CRITICAL`) | 0 | PASS |

The first scan of the unmodified runtime image reported `CVE-2026-136270` (HIGH) in `libc6` and `libc-bin` `2.39-0ubuntu8.12` from `mcr.microsoft.com/dotnet/aspnet:10.0`. Ubuntu published the fix `2.39-0ubuntu8.13` in USN-9730-1 on 2026-12-08 18:22 UTC, but the floating .NET base image (built 2026-12-08 01:41 UTC) and `ubuntu:24.04` had not been rebuilt with it.

The runtime stage now runs `apt-get update` and `apt-get upgrade -y --no-install-recommends` before copying the application. The rebuilt `gymtracker-api:local` contains `libc6 2.39-0ubuntu8.13`, returns `200 {"status":"ok"}` from `/health`, and reports zero `HIGH`/`CRITICAL` findings. This keeps the CI image gate and the WBS-11.1 `exit-code: 1` policy intact without suppressing findings.

The fix is in the Dockerfile rather than a `.trivyignore` because the fix is real and available. WBS-10.3 should ship this patched runtime.

## Reproduce

```powershell
powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/restore-regression.ps1
powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/scan-regression.ps1
```

Both scripts exit `0` only when every comparison or scan passes. The restore rehearsal leaves local databases untouched because both containers are disposable.

If the host clock is not synchronized, `apt-get update` can reject future-dated Ubuntu `InRelease` files. On such a host, run the scan with `-AptGetOptions "-o Acquire::Check-Date=false"`. That override only bypasses apt's release-date check; it does not change the selected package versions. CI uses synchronized clocks and the Dockerfile defaults to the standard commands.

## Notes and follow-up

- Both scripts were re-run on the committed tree at `51a060a`, so the generated reports record `dirty: false`. The dump SHA-256 varies between runs because the archive embeds a timestamp; the byte size and every table digest are stable.
- The restore rehearsal was re-run on 2026-12-10 after WBS-9.1/9.2 and WBS-8.4 landed. It applied the latest migration `20261210070242_FriendConnectionsAndWorkoutShares`, the seed now contains accepted/pending friend connections and active/revoked workout shares, and all 20 tables (19 with data) passed the row-count and digest comparison. The generated report is in `artifacts/wbs-10.4/` (gitignored); the scan results in this document remain from the `51a060a` run and should be repeated for final release evidence.
- The scan scripts scan tracked files only, so new files added by this branch were covered once they were committed.
