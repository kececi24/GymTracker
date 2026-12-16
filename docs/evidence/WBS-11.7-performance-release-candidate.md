# WBS-11.7 performance and release-candidate evidence

| Field | Value |
| --- | --- |
| Date | 2026-12-14 |
| WBS activity | WBS-11.7 |
| Branch | `feat/wbs-10-3-11-4-11-7-release-readiness` (stacked on WBS-11.3) |
| Requirement | NFR-04 (non-AI p95 ≤ 1 s with 10 concurrent users over five minutes), FR-25, NFR-12 |
| Host | Windows 10.0.26300, 16 logical CPUs, Docker 28.4.0 |
| API image | `gymtracker-api:local`, `sha256:fd21d75ed1a487c1c2750048299bf15b47a659077ffc4ffe43d9ad06724332bd` |
| Database | Compose PostgreSQL 17 with 100 seeded users and 10,000 seeded workout sets |
| Client | `scripts/performance/load-client`, .NET 10.0.10, deployed build |

## Measurement setup

The measurement follows the NFR-04 setup: 100 seeded users, 10,000 seeded workout sets, ten concurrent simulated users, and a five-minute measurement window after a 20-second warm-up.

- Seeding goes through the public API, not SQL, so programs, sessions, workouts, and progress are created by the real write path. Each of the 100 users receives one program, two upcoming scheduled sessions, and 50 workouts with two sets (10,000 sets total).
- The measurement runs against a dedicated `gymtracker-api:local` container on `127.0.0.1:8081` with `FirebaseAuth__AllowDevelopmentTokens=true`. The Compose API on `127.0.0.1:8080` keeps development tokens disabled.
- Each simulated user sends the endpoint mix below with 200 ms think time between requests. AI, sign-in, and App Check endpoints are excluded, matching NFR-04.
- p95 uses the nearest-rank method over all recorded requests; the run fails if p95 exceeds 1,000 ms or the error rate exceeds 0.5%.

Seeded row counts after the run:

| Table | Rows |
| --- | ---: |
| `user_accounts` | 100 |
| `training_programs` | 100 |
| `scheduled_sessions` | 200 |
| `workout_records` | 5,000 |
| `workout_sets` | 10,000 |

Endpoint mix: progress, home summary, current-week muscles, workout list, programs, scheduled sessions, preferences, profile, friends, and shared workouts.

## Results

Run on 2026-12-14 at 12:28:55 UTC. Full output: `artifacts/wbs-11.7/load-report.md` and `load-results.json` (gitignored).

| Metric | Value |
| --- | ---: |
| Requests | 13,914 |
| Errors | 0 (0.00%) |
| Throughput | 46.4 req/s |
| p50 / p95 / p99 | 4 / 11 / 23 ms |
| Maximum | 103 ms |
| Target p95 | 1,000 ms |
| Result | **PASS** |

| Endpoint | Samples | Errors | p50 ms | p95 ms | p99 ms | max ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `progress` | 1,983 | 0 | 5 | 11 | 30 | 103 |
| `home-summary` | 1,987 | 0 | 7 | 17 | 32 | 103 |
| `current-week-muscles` | 995 | 0 | 4 | 10 | 19 | 45 |
| `workouts` | 2,988 | 0 | 4 | 10 | 23 | 48 |
| `programs` | 995 | 0 | 3 | 8 | 17 | 26 |
| `scheduled-sessions` | 995 | 0 | 3 | 8 | 16 | 24 |
| `preferences` | 994 | 0 | 4 | 8 | 14 | 62 |
| `profile` | 992 | 0 | 4 | 9 | 20 | 45 |
| `friends` | 993 | 0 | 3 | 8 | 14 | 30 |
| `shared-workouts` | 992 | 0 | 4 | 9 | 17 | 45 |

All endpoints stay well below the one-second target; the heaviest endpoint (`home-summary`) has a p95 of 17 ms, and `progress` has a p95 of 11 ms.

## Clean install of the release candidate

| Check | Result |
| --- | --- |
| Release APK built from this branch | PASS — `mobile/build/app/outputs/flutter-apk/app-release.apk`, 68,428,807 bytes, SHA-256 `7e2eb7e41fded382785067d3084f8e9c4909781647c2ed72ff733abb45f314fd` (clean-install rehearsal build) |
| Signed with | Android Debug certificate (`CN=Android Debug`), SHA-256 `97a33b5d90e8dde0dcdfbb790094b66ab6102d78b8371c23cddb1368c9f80c44` |
| Clean install on `Medium_Phone` AVD (Android 16, `sdk_gphone64_x86_64`) | PASS — `adb uninstall` then `adb install` returned `Success` |
| Launch | PASS — `am start -W` returned `Status: ok`, `LaunchState: COLD`, `TotalTime: 2,947 ms` (`v0.1.0-rc.1` initial run); rebuilt release APK (`0fe1a33e…2e027`, with AGP debug-signing fallback & `plan_page.dart` fixes) cold-launched in `TotalTime: 1,646 ms`, `WaitTime: 1,654 ms` |
| Screens | PASS — entry screen and auth screen render, `artifacts/wbs-11.7/clean-install.png`, `artifacts/wbs-11.7/clean-install-v2.png`, and `artifacts/wbs-11.4/auth.png` (gitignored) |
| Fatal exceptions | None in logcat; the process remained alive and focused |

The APK is a rehearsal build: without `mobile/android/key.properties` it is signed with the local debug key and is not store-distributable. `docs/Release_Checklist.md` documents the release-keystore requirement.

The WBS-10.3 packaging run on `v0.1.0-rc.1` produced an APK with the same SHA-256, so the artifact installed above is byte-identical to the packaged release candidate.

## Cached primary-screen target

NFR-04 also requires cached primary screens to load in at most two seconds on the test device. On **2026-12-14**, warmed primary-screen timings were measured on the `Medium_Phone` Android 16 emulator (`emulator-5554`) with a live signed-in account (`WbsAlpha2`, populated with workout history) backed by local Docker Compose (`http://10.0.2.2:8080`):

| Measurement | Observed | Target | Result |
| --- | --- | ---: | --- |
| Warm/hot resume (`adb shell am start -W` after backgrounding) | 12–13 ms (`WaitTime: 13 ms`, `12 ms`) | ≤ 2,000 ms | **PASS (emulator)** |
| Warmed tab switches (`Home`, `Plan`, `Workout`, `Progress`) — tap to UI-verified minus `uiautomator dump` baseline (`2,023–2,066 ms`, mean `2,048 ms`) | `Home`: ~26 ms · `Plan`: ~36 ms · `Workout`: ~41 ms · `Progress`: ~73 ms (raw tap+dump: `2,074–2,121 ms`; single-pass `IndexedStack` switch) | ≤ 2,000 ms | **PASS (emulator)** |
| Live backend API latency during emulator navigation (`10.0.2.2:8080`) | `programs`: 0.85 ms · `workouts`: 1.13 ms · `friends`: 1.15 ms · `shared-workouts`: 2.08 ms · `progress?weeks=8`: 2.21 ms | ≤ 1,000 ms | **PASS** |
| Rebuilt release APK cold launch (`am start -W`, `LaunchState: COLD`) | `TotalTime: 1,646 ms` (`WaitTime: 1,654 ms`) | ≤ 2,000 ms | **PASS (emulator)** |

Limitation (honest labeling per FR-25 / UC-14): these cached-screen timings were measured on the Android 16 emulator rather than a physical Android phone. Because the measured margins are well below 2,000 ms (under 100 ms net for warmed switches and 12–13 ms for warm resume), the emulator target passes; a quick physical-phone confirmation should still be recorded before final release sign-off.

## Final scans

The final secret, dependency, and image scans were repeated on the tagged release commit with [`scripts/restore-and-scan/scan-regression.ps1`](../../scripts/restore-and-scan/scan-regression.ps1).

| Field | Value |
| --- | --- |
| Commit | `00e35102a4a0fe571a3067111c3db7a51b9c7d3b` (`v0.1.0-rc.1`) |
| Tracked working tree | Clean |
| Scanner | `aquasec/trivy:0.69.3` |
| Repository secrets | 0 findings — PASS |
| Dependency HIGH/CRITICAL | 0 findings — PASS |
| API image HIGH/CRITICAL | 0 findings — PASS |

Output: `artifacts/wbs-11.7/scans/` (gitignored). The earlier WBS-10.4 baseline is in [`WBS-10.4-restore-scan.md`](WBS-10.4-restore-scan.md).

## Limitations

- The measurement runs on a desktop-class Windows host with a local PostgreSQL container. Absolute latencies are lower than a small cloud instance; the margin is large enough that the target does not depend on host speed alone.
- The dedicated measurement container uses development tokens. The public Compose API keeps them disabled, and the tokens are accepted only because `FirebaseAuth__AllowDevelopmentTokens=true` is set for that container.
- The APK is debug-signed and was installed on an emulator, not a physical phone.
- The 5-minute load mix consists of read-only `GET` endpoints across `perf-user-000`..`perf-user-009` (against the full 100-user / 10,000-set database); write paths are exercised during the API-driven seeding phase rather than the 5-minute steady-state window.
- AI and sign-in latency are intentionally excluded by NFR-04.

## Reproduce

```powershell
docker compose up --build -d
powershell -ExecutionPolicy Bypass -File scripts/performance/run-performance.ps1
```

The script seeds idempotently, measures, writes the results, and exits non-zero when the target is missed. `-SkipComposeBuild` and `-SkipSeed` reuse an existing stack and seed.
