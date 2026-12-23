# WBS-10.3 release packaging evidence

| Field | Value |
| --- | --- |
| Date | 2026-12-14 |
| WBS activity | WBS-10.3 |
| Branch | `feat/wbs-10-3-11-4-11-7-release-readiness` (stacked on WBS-11.3) |
| Tag | `v0.1.0-rc.1` (annotated, local rehearsal tag) |
| Tagged commit | `00e35102a4a0fe571a3067111c3db7a51b9c7d3b` |
| Requirements | FR-22 (reproducible Android package), NFR-12 (release integrity) |
| Host | Windows 10.0.26300, 16 logical CPUs, Docker 28.4.0 |
| Toolchain | .NET SDK 10.0.302, Flutter 3.47.9 / Dart 3.13.7, JDK 17.0.21 |

## Deliverables

- `scripts/release/package-release.ps1` — clean-tree and tag-at-HEAD guards, CI-equivalent checks, release APK build, `git archive` source export, double-export reproducibility proof, `SHA256SUMS`, `release-manifest.json`, and `release-report.md`.
- `docs/Release_Checklist.md` — operator procedure: prerequisites, tag verification, packaging, artifact verification, NFR-12 gate, sign-off table.
- `mobile/android/app/build.gradle.kts` — release signing configuration that uses `mobile/android/key.properties` when present and falls back to the local Android debug key for rehearsal builds.
- `README.md` — packaging section.

## Executed rehearsal

Executed on a clean tracked tree at `00e3510` with the annotated tag pointing at HEAD.

| Check | Command | Result | Duration |
| --- | --- | --- | ---: |
| Backend formatting | `dotnet format whitespace GymTracker.slnx --verify-no-changes` | PASS | 5 s |
| Backend tests | `dotnet test GymTracker.slnx --configuration Release` | PASS (234/234) | 41 s |
| Flutter lockfile | `flutter pub get --enforce-lockfile` | PASS | 5 s |
| Dart formatting | `dart format --output=none --set-exit-if-changed lib test` | PASS | 2 s |
| Flutter analysis | `flutter analyze` | PASS (no issues) | 20 s |
| Flutter tests | `flutter test` | PASS (49/49) | 35 s |

## Artifacts

Output directory: `artifacts/release/v0.1.0-rc.1/` (gitignored).

| Artifact | Size | SHA-256 |
| --- | ---: | --- |
| `GymTracker-v0.1.0-rc.1-Release.apk` | 68,428,807 bytes | `7e2eb7e41fded382785067d3084f8e9c4909781647c2ed72ff733abb45f314fd` |
| `GymTracker-v0.1.0-rc.1-source.zip` | 4,195,924 bytes | `2f7752ccd5d6a4b59100a8bcd75c4666afa4e35effa26755c3c845f92d89aa87` |

Verification performed after the run:

- Both entries in `SHA256SUMS` re-hashed from disk and matched.
- `release-manifest.json` reports `archiveReproducible: true` and `usedFirebasePlaceholders: false` (live local Firebase files for `gymtracker-dd0d6` were present for the APK build and excluded from the source archive); the script exported the source archive twice and compared the digests.
- Archive listing verified (`373` entries): zero `.env`, `google-services.json`, `firebase_options.dart`, service-account JSON, keystore, `build/`, or `artifacts/` entries.
- Pilot Compose startup from the extracted `GymTracker-v0.1.0-rc.1-source.zip` archive (Release Checklist Step 5) succeeded in an isolated temporary directory using `.env.example`: `GET http://localhost:8080/health` returned `{"status":"ok"}`, `GET http://localhost:8080/openapi/v1.json` returned HTTP 200 (`5,111` bytes), and `docker compose down -v` tore down cleanly.
- `release-report.md` lists the toolchain, per-check logs, and limitations.

The packaged APK hash equals the APK that was clean-installed on the Android 16 emulator for WBS-11.7, so the installed artifact is byte-identical to the packaged one.

## Signing

No `mobile/android/key.properties` is present on this host, so the release variant was signed with the local Android debug certificate (`CN=Android Debug`, SHA-256 `97a33b5d90e8dde0dcdfbb790094b66ab6102d78b8371c23cddb1368c9f80c44`). The certificate is recorded in `release-manifest.json`.

This is a rehearsal artifact: it installs and runs, but it is not store-distributable. A distributable build requires the release keystore and `key.properties`; the checklist and the Gradle configuration support that path without further code changes.

## Limitations

- The tag is local and the commit is not pushed. The release package corresponds exactly to `00e3510`.
- The source archive is byte-reproducible. The APK hash was also stable across the two builds on this host, but Gradle metadata and the signing block can differ on another machine; treat only the source archive as cross-machine reproducible.
- Live local Firebase configuration files (`google-services.json` and `firebase_options.dart` for `gymtracker-dd0d6`) were present on this host (`usedFirebasePlaceholders: false`), so the rehearsal APK is configured for the live Firebase project while those gitignored files remain excluded from `source.zip`. On a clean checkout without local Firebase files, `package-release.ps1` applies the inert CI placeholders before running Flutter checks so analysis, tests, and APK packaging still succeed.
- Follow-up fixes on the working branch (not yet inside the `v0.1.0-rc.1` archive) move Firebase placeholder restoration ahead of Flutter checks in `scripts/release/package-release.ps1`, gate the debug-signing limitation message on `Test-Path mobile/android/key.properties`, and update `mobile/android/app/build.gradle.kts` to fall back to AGP's `debug` signing config on fresh machines without a pre-existing `~/.android/debug.keystore`. Re-tag when cutting the final accepted release after WBS-11.10 and WBS-12.5.

## Reproduce

```powershell
git checkout v0.1.0-rc.1
powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag v0.1.0-rc.1
```

## Result

**PASS** — the release package was built from a clean tagged checkout, every CI-equivalent check passed, both artifacts hash-verify, the source archive is byte-reproducible, and the limitations are recorded.
