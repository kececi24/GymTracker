# Restore and scan regression

Repeatable rehearsal scripts for WBS-10.4. They re-run the WBS-10.2 backup/restore check with realistic user data and the WBS-11.1 Trivy scans on the current build.

Both scripts require **Docker Desktop** with the daemon running. They do not require a host installation of PostgreSQL client tools or Trivy:

- `psql`, `pg_dump`, and `pg_restore` run inside disposable `postgres:17` containers.
- Trivy runs from the pinned `aquasec/trivy:0.69.3` container.

Generated files go to `artifacts/wbs-10.4/`, which is gitignored. The committed result is `docs/evidence/WBS-10.4-restore-scan.md`.

## Restore regression

```powershell
powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/restore-regression.ps1
```

What it does:

1. Starts a disposable PostgreSQL 17 source container.
2. Applies the real EF Core migrations with `dotnet ef database update`.
3. Loads `seed.sql`, which covers accounts, programs and versions, workouts and sets, sync receipts, scheduled sessions, joint invitations, program imports, transformation photos, coach conversations and messages, and device tokens.
4. Dumps the source with `pg_dump --format=custom`.
5. Starts a second disposable PostgreSQL 17 container and restores the dump with `pg_restore --exit-on-error`.
6. Compares every table by row count and by an MD5 digest of all rows, and compares sample records.
7. Writes `restore-report.md` and `restore-summary.json`.

Add `-KeepDump` to keep the temporary dump for inspection. The containers are always removed.

## Security scan regression

```powershell
powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/scan-regression.ps1
```

What it does:

1. Builds `gymtracker-api:local` from `backend/GymTracker.Api/Dockerfile`, pulling the latest base images so the scan matches a fresh CI runner.
2. Creates a clean `git archive HEAD` snapshot so untracked local files (`.env`, Firebase configs) are not scanned, matching CI checkout behaviour.
3. Runs the three CI scans:
   - repository secret scan;
   - dependency lockfile scan (`HIGH,CRITICAL`);
   - API image scan (`HIGH,CRITICAL`).
4. Writes `trivy-secret.json`, `trivy-dependency.json`, `trivy-image.json`, `scan-report.md`, and `scan-summary.json`.

Add `-SkipImageBuild` to reuse an existing `gymtracker-api:local` image. Add `-KeepImageTar` to keep the saved image archive.

The runtime stage runs `apt-get update` and `apt-get upgrade` so the image carries the Ubuntu security fixes missing from the floating .NET base image. If the host clock is not synchronized, `apt-get` can reject future-dated `InRelease` files. On such a host, pass `-AptGetOptions "-o Acquire::Check-Date=false"`; this only bypasses the date check and does not change the selected package versions. CI uses synchronized clocks.

## Exit codes

Both scripts exit `0` only when every comparison or scan passes, and `1` otherwise. Any failure also writes a report with the error message.
