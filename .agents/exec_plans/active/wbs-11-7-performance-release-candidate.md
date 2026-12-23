# WBS-11.7 Performance measurement and release candidate

## Goal & WBS / Issue reference

Record non-AI endpoint latency under the required load, repeat the security scans, and verify a clean install of the release candidate.

- WBS activity: `WBS-11.7` in `docs/Project_Plan.md`
- Requirements: FR-25, NFR-04, NFR-12
- Branch: `feat/wbs-10-3-11-4-11-7-release-readiness`

## Scope & Non-goals

In scope:

- Seeding 100 users and 10,000 workout sets in the Compose database.
- A five-minute load run with 10 concurrent simulated users over the non-AI endpoints, recording endpoint mix, sample counts, and p95 latency.
- Final Trivy scans via the existing WBS-10.4 script.
- Clean-install verification of the built APK on the emulator.
- `docs/evidence/WBS-11.7-performance-release-candidate.md` and a reusable load script.

Non-goals:

- AI endpoint latency (excluded by NFR-04).
- Production capacity planning beyond the stated target.
- Changing product behaviour to improve score except for a reproducible defect.

## Architecture & Key Decisions

- The running API only accepts development tokens when `FirebaseAuth:AllowDevelopmentTokens=true`; Compose keeps it `false` by default and the load script enables it only through a temporary override/env for the local run.
- The load client is a standalone .NET console tool under `scripts/performance/` so it is not part of the backend solution or CI test count.
- Use one shared `HttpClient` per simulated user, fixed endpoint weights, and a clean 5-minute measurement window after warm-up.
- Compute p95 from recorded per-request durations and fail the run when p95 exceeds 1 second.

## Discoveries & Blockers

- Docker Desktop must be running for Compose, scans and the load run.
- The emulator is the only Android target; the clean-install step records that limitation.

## Validation Plan & Evidence

```powershell
docker compose up --build -d
powershell -ExecutionPolicy Bypass -File scripts/performance/run-performance.ps1
powershell -ExecutionPolicy Bypass -File scripts/restore-and-scan/scan-regression.ps1
```

## Remaining Work

- [x] Add the seed and load scripts.
- [x] Run the five-minute measurement and record p95/results (p95 11 ms, 0 errors).
- [x] Run the final scans on the release tag (0 findings on all three scans).
- [x] Clean-install and launch the release APK on the emulator (`TotalTime: 1,646 ms` on rebuilt APK).
- [x] Measure warmed primary-screen timings on the emulator (warm resume 12–13 ms; warmed tab switches < 100 ms net; live API 0.85–2.21 ms).
- [x] Write evidence and update the plan state.
- [ ] Confirm warmed screen timing on a physical phone if required by final sign-off.
