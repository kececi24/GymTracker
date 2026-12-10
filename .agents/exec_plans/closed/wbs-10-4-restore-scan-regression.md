# WBS-10.4 restore and scan regression

## Goal & WBS / Issue reference

Repeat the WBS-10.2 database backup/restore rehearsal and the WBS-11.1 dependency/image scans on the current feature-complete build, then record reproducible evidence.

- WBS activity: `WBS-10.4` in `docs/Project_Plan.md`
- GitHub issue: #42
- Related evidence: `docs/evidence/WBS-10.2-backup-restore.md`

## Scope & Non-goals

In scope:

- `scripts/wbs-10.4/` — disposable PostgreSQL source/restore containers, realistic seed data, row-count and sample-record comparison, Trivy secret/dependency/image scans.
- `docs/evidence/WBS-10.4-restore-scan.md` — the recorded result.
- `.gitignore` — keep generated scan/report artifacts out of Git.
- `docs/AI_Use_Log.md` — record the AI-assisted authoring of this task.

Non-goals:

- No application feature, API, schema, or client changes.
- No change to the mandatory friends/private-sharing work (WBS-9.1/9.2).
- No release packaging or performance load test (WBS-10.3 / WBS-11.7).

## Architecture & Key Decisions

- The scripts use **disposable PostgreSQL 17 containers** for both source and restore targets instead of the developer Compose database. This keeps local user data untouched and makes the rehearsal repeatable.
- The source schema is created with the real EF Core migration path (`dotnet ef database update`), not a hand-written schema.
- `seed.sql` inserts realistic records across every current user-data table: accounts, programs/versions, imports, workouts/sets, sync operations, transformation photos, scheduled sessions, joint invitations, coach conversations/messages, and device tokens.
- Row counts are enumerated from `pg_tables` dynamically, so later schema additions are included automatically.
- Sample records are compared for the seeded owner account and key feature tables.
- No host `psql`, `pg_dump`, `pg_restore`, or `trivy` installation is required:
  - PostgreSQL tools run inside the disposable `postgres:17` containers.
  - Trivy runs as the pinned `aquasec/trivy:0.69.3` container against a clean `git archive HEAD` snapshot and a saved API image tar.
- The runtime Dockerfile now applies Ubuntu security updates so the image scan does not depend on the floating .NET base image containing the latest fixes.
- The API image is rebuilt with `docker build --pull` so the image scan matches a fresh CI runner's base-image resolution.
- Scan output is generated under `artifacts/wbs-10.4/` and the committed evidence record summarizes it.

## Discoveries & Blockers

- Preflight on 2026-12-09:
  - Docker CLI and Compose are installed.
  - Docker Desktop was initially stopped; starting the installed Docker Desktop executable made the daemon reachable (server 28.4.0).
  - `psql`, `pg_dump`, `pg_restore`, and `trivy` are not installed on the host; the scripts avoid them.
  - .NET SDK `10.0.302`, Flutter, Git, and Windows `tar` are available.
  - `pwsh` is not installed; the scripts target Windows PowerShell 5.1 and are invoked with `powershell -ExecutionPolicy Bypass -File`.
- `main` was fast-forwarded from `cb71748` to `a9a1a90` before starting. The current branch is `feat/wbs-10-4-restore-scan-regression`.
- Windows PowerShell 5.1 turns native stderr into a terminating error when `$ErrorActionPreference` is `Stop`. Both scripts route external commands through an `Invoke-Native` helper that captures the exit code explicitly.
- Windows PowerShell 5.1 strips embedded double quotes from native command arguments. SQL queries are therefore passed to `psql` through a temporary file (`-f -`) so quoted identifiers such as `"__EFMigrationsHistory"` survive.
- **Image scan resolved:** Trivy initially reported `CVE-2026-136270` (HIGH) in `libc6`/`libc-bin` `2.39-0ubuntu8.12` from `mcr.microsoft.com/dotnet/aspnet:10.0`. The fix `2.39-0ubuntu8.13` was already in `noble-security`. The runtime stage now applies OS security updates; the rebuilt image contains `2.39-0ubuntu8.13`, passes the image scan, and still serves `/health` with `200 {"status":"ok"}`.
- WBS-9.1/9.2 (friends/private sharing) is still absent from `main`. If it lands later, only the row-count/sample comparison needs to be re-run and the evidence updated; the restore/scan procedure itself does not change.

## Validation Plan & Evidence

Commands (Docker Desktop running):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/wbs-10.4/restore-regression.ps1
powershell -ExecutionPolicy Bypass -File scripts/wbs-10.4/scan-regression.ps1
```

Outputs:

- `artifacts/wbs-10.4/restore-report.md`
- `artifacts/wbs-10.4/restore-summary.json`
- `artifacts/wbs-10.4/scan-report.md`
- `artifacts/wbs-10.4/scan-summary.json`
- `artifacts/wbs-10.4/trivy-*.json`
- Results summarized in `docs/evidence/WBS-10.4-restore-scan.md`.

Recorded results on 2026-12-09:

- Restore **PASS**: 17/17 tables matched by row count and full-table digest; 11 migrations; samples matched.
- Secret scan **PASS**: 0 findings.
- Dependency scan **PASS**: 0 HIGH/CRITICAL findings.
- Image scan **PASS**: 0 HIGH/CRITICAL findings after the runtime OS update; image smoke test returned HTTP 200 from `/health`.

## Outcome

Merged as PR #66 (`f6a9674`) on 2026-12-09. Restore and all three scans passed; the runtime Dockerfile change is in `main`. WBS-9.1/9.2 landed afterwards (PR #69, `b04f021`), so the restore comparison should be re-run once for the new tables as part of release evidence.

## Remaining Work

- [x] Start Docker Desktop and run the restore regression script.
- [x] Run the scan regression script.
- [x] Fill the evidence document with the recorded results.
- [x] Resolve the image scan finding with a runtime OS security update.
- [x] Re-run both scripts on the committed tree and refresh the evidence metadata.
- [x] Commit, push and merge (PR #66).
- [x] Re-run the restore comparison on the feature-complete tree that includes WBS-9.1/9.2 tables (2026-12-10, `PASS`, 20 tables / 19 seeded). The scan regression remains release evidence for WBS-11.7.
