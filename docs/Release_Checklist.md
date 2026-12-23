# Release checklist

Human-executable checklist for a GymTracker release package. Execute it on a clean checkout of the accepted tag; record the date, commit, and operator in the sign-off table.

Related requirements: FR-22 (reproducible Android package), FR-25 (measured performance and recorded release results), NFR-12 (release integrity).

## 1. Prerequisites

| Item | Expected |
| --- | --- |
| Git | Clean checkout of the tagged commit; `git status --porcelain --untracked-files=no` is empty |
| .NET SDK | 10.0.x (`dotnet --version`) |
| Flutter | 3.47.x stable (`flutter --version`) |
| JDK / Android SDK | JDK 17, Android SDK Platform 36, Build Tools 36.0.0 |
| PostgreSQL | Reachable at `localhost:5432` with `Host=localhost;Database=gymtracker;Username=gymtracker;Password=gymtracker-ci` for the backend regression suite |
| Docker | Docker Desktop or Engine with Compose v2 |
| Firebase config | `mobile/android/app/google-services.json` and `mobile/lib/firebase_options.dart` present for a live build; otherwise the script applies inert CI placeholders |
| Release keystore | `mobile/android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` when a store-distributable APK is required (never committed). `storeFile` is resolved relative to `mobile/android/app/`. Without the file, the release build is signed with the local Android debug key. |

## 2. Tag and package

1. Confirm the tagged commit is the intended release commit:

   ```powershell
   git fetch --tags --force
   git checkout <tag>
   git rev-parse HEAD
   git rev-list -n 1 <tag>
   ```

   Both hashes must match and the working tree must be clean.

2. Run the packaging script:

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag <tag>
   ```

   The script:
   - refuses a dirty tracked tree or a tag that is not `HEAD`;
   - runs the CI-equivalent checks (backend format/tests, Flutter lockfile/format/analyze/tests);
   - builds the APK, exports `git archive`, writes `SHA256SUMS`, `release-manifest.json`, and `release-report.md` under `artifacts/release/<tag>/`;
   - creates the source archive twice and confirms identical SHA-256 values.

3. Verify the artifacts:

   ```powershell
   Get-ChildItem artifacts/release/<tag>
   Get-Content artifacts/release/<tag>/SHA256SUMS
   Get-Content artifacts/release/<tag>/release-report.md
   ```

   - Both artifact hashes in `SHA256SUMS` match a fresh `Get-FileHash -Algorithm SHA256`.
   - `release-manifest.json` shows `archiveReproducible: true`.
   - The report lists the signing certificate and any limitation.

4. Inspect the source archive:

   ```powershell
   tar -tf artifacts/release/<tag>/GymTracker-<tag>-source.zip | Select-Object -First 25
   ```

   The archive must not contain `.env`, `google-services.json`, `firebase_options.dart`, service-account JSON, keystores, `build/`, or `artifacts/`.

5. Build and start the pilot environment from the archive (optional but recommended for a final acceptance):

   ```powershell
   Copy-Item .env.example .env
   # Set POSTGRES_PASSWORD in .env, then:
   docker compose up --build -d
   curl.exe --fail --retry 15 --retry-all-errors http://localhost:8080/health
   curl.exe --fail http://localhost:8080/openapi/v1.json
   docker compose down -v
   ```

6. Install the APK on the test device:

   ```powershell
   adb install -r artifacts/release/<tag>/GymTracker-<tag>-Release.apk
   adb shell am start -W -n com.gymtracker.app/.MainActivity
   ```

   Confirm the app launches, the primary screens load, and the version in **Profile → About** matches the tag (or record the expected version string if the screen does not show one).

## 3. Release-integrity gate (NFR-12)

Confirm and attach evidence for each item before declaring the release accepted:

- [ ] Mandatory deliverables meet their acceptance criteria (`docs/Requirements_Specification.md`, traceability matrix).
- [ ] Primary end-to-end scenarios pass: planning → logging → progress, confirmed AI draft, two-user sharing and revocation (see `docs/evidence/WBS-11.4-whole-product-integration.md`).
- [ ] No open severity-1 defect (private-data exposure, data loss, application-wide failure).
- [ ] No open severity-2 defect (mandatory workflow unusable without a workaround).
- [ ] No unreviewed critical or high scan finding. Attach the Trivy secret, dependency, and image results from the release commit.
- [ ] Performance record attached: 10 concurrent simulated users, five minutes, non-AI p95 ≤ 1 s (see `docs/evidence/WBS-11.7-performance-release-candidate.md`).
- [ ] Any unmet performance or accessibility target has a recorded acceptance decision with owner and rationale.

## 4. Configuration examples included

The source archive contains the configuration examples required for a fresh setup:

- `.env.example`
- `compose.yaml`
- `mobile/tool/firebase/firebase_options.ci.dart`
- `mobile/tool/firebase/google-services.ci.json`
- `backend/GymTracker.Api/appsettings*.json`
- `README.md` and `mobile/README.md`

Live secrets and local Firebase files are intentionally excluded.

## 5. Known limitations

- A store-distributable build requires `mobile/android/key.properties` and the matching keystore. Without them, the release APK is signed with the local debug key; record the certificate in `release-manifest.json` and do not distribute that artifact.
- The source archive is byte-reproducible; the APK is not, because Gradle embeds build timestamps and the signer certificate block.
- When Firebase files are absent, the build uses the inert CI placeholders and cannot authenticate against the live Firebase project.
- `artifacts/` is gitignored. Attach the generated artifacts to the release record or archive them outside Git.

## 6. Sign-off

| Role | Name | Date | Tag / commit | Result |
| --- | --- | --- | --- | --- |
| Packaging operator | | | | |
| Backend reviewer | | | | |
| Mobile reviewer | | | | |
| Release approver | | | | |
