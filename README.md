# GymTracker

GymTracker is an Android-first fitness planning and workout tracking application.

| Path | Contents |
| --- | --- |
| `backend/GymTracker.Api/` | ASP.NET Core API, EF Core migrations, and PostgreSQL configuration |
| `backend/GymTracker.Api.Tests/` | xUnit API regressions and FsCheck properties for backend behavior |
| `backend/GymTracker.Coyote.Tests/` | Microsoft Coyote schedule tests for the in-process AI budget tracker |
| `mobile/` | Flutter Android client with Firebase authentication, Riverpod and Dio wiring, a navigation shell, and widget tests |
| `.github/workflows/ci.yml` | Build, test, migration rollback, Compose smoke, and Trivy checks |
| `docs/` | Course project charter, plan, requirements, and AI-use record |

## Run GymTracker with PowerShell

Install Docker with Compose v2 and the [pinned Flutter SDK](#flutter-sdk). From the repository root, copy `.env.example` to `.env`, set `POSTGRES_PASSWORD`, and complete the [one-time Firebase setup](#firebase-local-setup-required-one-time-step-after-pulling). The app connects to the configured hosted Firebase project. Firebase sign-in and App Check use the same setup as a manual Flutter launch.

```powershell
# Chrome
.\scripts\local-dev\start-app.ps1

# Android emulator (start it first and use its ID from flutter devices)
.\scripts\local-dev\start-app.ps1 -Target Android -DeviceId emulator-5554

# API and PostgreSQL only
.\scripts\local-dev\start-backend.ps1
```

The launcher builds and starts the API and PostgreSQL through Compose, waits for `/health`, installs locked Flutter dependencies, and runs Flutter in the foreground. Chrome uses port 7357. The Android emulator reaches the API at `http://10.0.2.2:8080`. Quit Flutter with `q` and run `docker compose down` from the repository root when you want to stop the backend and retain the app database.

## Run backend tests with disposable PostgreSQL

With Docker running and the .NET 10 SDK installed, run:

```powershell
.\scripts\local-dev\test-backend.ps1
```

The script publishes PostgreSQL 17 on a Docker-assigned loopback port, waits for readiness, and points `dotnet test` at the disposable database. It returns the test exit code and removes the container and its data after the test run, including when tests fail. The application database and `.env` are separate. Use `-TestArguments @('--filter', 'FullyQualifiedName~ProgramEndpointsTests')` to run a subset or `-PostgresImage public.ecr.aws/docker/library/postgres:17` to use the CI image mirror.

To run just the generated properties or explore concurrent budget reservations without starting PostgreSQL, see [Backend property and concurrency tests](docs/Backend_Property_and_Concurrency_Tests.md). The guide also explains how to replay a failing case.

## Start the backend manually

Install Docker with Compose v2. From the repository root, copy `.env.example` to `.env`, then run:

```sh
docker compose up --build -d
curl --fail --retry 15 --retry-all-errors http://localhost:8080/health
curl http://localhost:8080/openapi/v1.json
```

Compose starts PostgreSQL 17 and applies the initial EF Core migration before the API starts listening. The first migration creates an account identity table keyed by the Firebase UID. `/health` checks API liveness. Use `docker compose logs api` for startup errors and `docker compose down` to stop the services and retain the database volume.

To run `dotnet test GymTracker.slnx` manually, set `ConnectionStrings__GymTracker` to a separate PostgreSQL test database reachable from the host. The Compose database has no published host port. The CI workflow exercises the migration, rollback to an empty schema, and reapplication on a disposable PostgreSQL database. For EF CLI commands, run `dotnet tool restore`, set `ConnectionStrings__GymTracker` to the target database, and pass `--project backend/GymTracker.Api` to `dotnet ef`.

### Enable AI Coach locally

Set `AI_PROVIDER=Gemini` and `GEMINI_API_KEY` in the gitignored root `.env` file to use Gemini, or set `AI_PROVIDER=OpenAI` and `OPENAI_API_KEY` to use OpenAI. Both keys may be configured on one API instance. Normal coach calls use the active provider. Compose defaults to `gemini-3.5-flash-lite` and `gpt-5.4-mini`, with `GEMINI_MODEL_ID` and `OPENAI_MODEL_ID` available as overrides.

Run `docker compose up -d` after changing the environment. Use `docker compose up --build -d` to rebuild after code changes. If the active key is missing, the API still starts and the coach reports unavailable. Existing standalone deployments can keep `Ai__ApiKey`, `Ai__ModelId`, and `Ai__Endpoint` as Gemini fallbacks. New deployments can use `Ai__Gemini__ApiKey` or `Ai__OpenAI__ApiKey`. Keep both keys on the server.

For provider comparisons, opt in with `AI_DEVELOPER_TEST_ENABLED=true` and supply a separate high-entropy `AI_DEVELOPER_TEST_CREDENTIAL`. The route requires a signed-in Firebase user and the developer credential. See the [provider-test examples](docs/API_Reference.md#developer-coach-provider-test) and [provider limits and data handling](docs/AI_Provider_Feasibility.md).

## Flutter SDK

Use Flutter **3.47.9**, the version pinned in `mobile/.fvmrc`. The locked dependencies require Flutter 3.47 or later and Dart 3.13 or later. Run `flutter --version` in your terminal to check which SDK it uses. If you manage Flutter with FVM, run `fvm flutter` from `mobile/`.

## Run the app in Chrome

The Flutter client can be run in Chrome for quick UI development and debugging. From the repository root, use:

```sh
cd mobile
flutter pub get --enforce-lockfile
flutter run -d chrome --web-port=7357 --dart-define=API_BASE_URL=http://localhost:8080
```

In VS Code, you can instead open **Run and Debug**, select **GymTracker: Chrome**, and press **F5**. The fixed port lets the local API accept browser requests without opening CORS to arbitrary websites. Start the backend first if you want the API health check; the rest of the app can still be viewed when the backend is offline.

Firebase App Check uses its web debug provider in a debug build. If App Check enforcement is enabled in Firebase, copy the debug token printed in the Chrome developer console and register it under **App Check → Apps → Manage debug tokens**.

For a release web build, pass the reCAPTCHA v3 site key with `--dart-define=APP_CHECK_WEB_RECAPTCHA_SITE_KEY=your-site-key`.

## Start the Android app

Use the [project Flutter SDK](#flutter-sdk) with JDK 17, Android SDK Platform 36, Android Build Tools 36.0.0, and Android NDK 28.2.13676358. Start an Android emulator.

### Firebase local setup (required one-time step after pulling)

> **Important — What changed:** `mobile/android/app/google-services.json` and `mobile/lib/firebase_options.dart` were untracked from Git and are now strictly gitignored (`.gitignore`). Previously committing these files exposed Firebase API keys in version control (causing key expiration/rotation issues and failing the Trivy secret scanner in CI).
>
> **What to expect on your next `git pull`:** Git will delete the old tracked copies of those two files once. After you regenerate or restore them locally using one of the options below, Git will ignore them and never overwrite or remove them again.

#### 1. Restore `google-services.json` and `firebase_options.dart`

**Option A (Recommended) — Generate directly from Firebase with FlutterFire CLI:**

Install the Firebase and FlutterFire CLIs once, then run from `mobile/`:

```sh
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli

cd mobile
# macOS/Linux:
export PATH="$PATH:$HOME/.pub-cache/bin"
# Windows PowerShell:
# $env:PATH += ";$env:LOCALAPPDATA\Pub\Cache\bin"

flutterfire configure --project=gymtracker-dd0d6 --platforms=android,ios,web --android-package-name=com.gymtracker.app --ios-bundle-id=com.gymtracker.app --yes
```

This writes `mobile/lib/firebase_options.dart`, `mobile/android/app/google-services.json`, and `mobile/ios/Runner/GoogleService-Info.plist` with the current active API keys.

**Option B — Place the files manually:**

- Download the latest `google-services.json` from **Firebase Console → Project Settings → Your apps (`com.gymtracker.app`)** and save it to `mobile/android/app/google-services.json`.
- Obtain the matching `firebase_options.dart` (from a teammate via private chat or generated via `flutterfire configure`) and save it to `mobile/lib/firebase_options.dart`. Ensure `android.apiKey` matches `current_key` in `google-services.json`.

*(Never commit either file or paste live API keys into Git; `.gitignore` ignores both paths automatically.)*

#### 2. Register your machine's Android debug SHA-1 / SHA-256 (for Google Sign-In)

Each developer machine has its own local Android `debug.keystore`. Without your machine's SHA-1 registered in Firebase, Google Sign-In fails on Android (`CredManProvService: GetCredentialResponse error returned from framework`).

1. Print your local debug fingerprints:
   ```sh
   # From mobile/android (macOS/Linux):
   ./gradlew signingReport

   # Or directly with keytool (Windows PowerShell):
   keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
   ```
2. Copy the **SHA1** and **SHA-256** values and add them under **Firebase Console → Project Settings → Your apps (`com.gymtracker.app`) → Add fingerprint**.
3. If the Android API key in Google Cloud Console has Android application restrictions, add your SHA-1 there as well, then re-download `google-services.json`.
4. Ensure a Google account is signed into the Android emulator (**Settings → Google**).

#### 3. Register your Firebase App Check debug token (debug builds)

Debug builds activate `AndroidDebugProvider()` in `mobile/lib/main.dart`. On first launch, check the Flutter/logcat output for:

```text
Firebase App Check debug token: <uuid>
```

Register that UUID once under **Firebase Console → App Check → Apps → Android app (`com.gymtracker.app`) → Manage debug tokens**.

#### 4. Run the app

Then run from `mobile/`:

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

If you just replaced `google-services.json`, run `flutter clean` first so Gradle regenerates the Google Services resources.

`10.0.2.2` reaches the host from the standard Android emulator. Local HTTP is enabled in debug builds. The auth and navigation widget tests use a fake auth repository, so they need neither Firebase nor an API URL. Run `flutter build apk --debug` to build the same APK variant as CI.

Mobile CI checks Dart formatting, runs Flutter analysis, and runs widget tests on pull requests and pushes to `main` or `dev`. It builds and uploads the debug APK on pushes to `main`, and verifies the iOS simulator build on `macos-15`.

## Start the iOS app

Use macOS with Xcode 16+ (iOS 15.0+ deployment target) and the [project Flutter SDK](#flutter-sdk).

1. **Generate Firebase configuration for bundle ID `com.gymtracker.app`:**
   Run the `flutterfire configure` command above (which writes `mobile/lib/firebase_options.dart` and `mobile/ios/Runner/GoogleService-Info.plist` — both gitignored). For a simulator smoke test without live Firebase credentials, copy the inert placeholders instead:
   ```sh
   cd mobile
   cp tool/firebase/firebase_options.ci.dart lib/firebase_options.dart
   cp tool/firebase/GoogleService-Info.ci.plist ios/Runner/GoogleService-Info.plist
   ```
2. **Wire per-environment Google Sign-In OAuth client ID & return URL scheme:**
   `mobile/ios/Runner/Info.plist` binds `GIDClientID` (`$(GOOGLE_IOS_CLIENT_ID)`) and `CFBundleURLTypes` (`$(GOOGLE_REVERSED_CLIENT_ID)`) via `mobile/ios/Flutter/GoogleSignIn.xcconfig`. Sync your local values from the gitignored `GoogleService-Info.plist` into the gitignored `GoogleSignIn.local.xcconfig`:
   ```sh
   bash mobile/tool/firebase/sync_ios_google_signin.sh
   ```
3. **Verify simulator build and launch:**
   ```sh
   cd mobile
   flutter pub get --enforce-lockfile
   flutter build ios --simulator --debug --no-codesign
   open -a Simulator
   flutter run -d ios --dart-define=API_BASE_URL=http://127.0.0.1:8080
   ```
4. **Push reminders (APNs) & App Check on a signed iPhone:**
   - `Runner.entitlements` enables `aps-environment` and `Info.plist` enables `UIBackgroundModes` (`fetch`, `remote-notification`), with `UNUserNotificationCenter` delegate setup in `AppDelegate.swift`.
   - In Xcode (**Signing & Capabilities**), select your Apple Development Team for `com.gymtracker.app` and upload your Apple APNs Auth Key (`.p8`) under **Firebase Console → Project Settings → Cloud Messaging → Apple app configuration**.
   - In debug builds, copy the Apple App Check debug token printed in Xcode/Flutter logs and register it under **Firebase Console → App Check → Apps → iOS app (`com.gymtracker.app`) → Manage debug tokens**.

### Run Flutter against the Azure staging API

To use the backend already running on the Azure VM, skip the local API and database startup steps. From the repository root, run:

```sh
cd mobile
flutter pub get --enforce-lockfile
```

**Android emulator or physical device** — Complete the Firebase setup above, then start the emulator or connect your phone and run:

```sh
flutter run --dart-define=API_BASE_URL=https://staging-api.gymvia.app
```

**Chrome** — Run from `mobile/`:

```sh
flutter run -d chrome --web-port=7357 --dart-define=API_BASE_URL=https://staging-api.gymvia.app
```

Requests from these sessions use staging data. To switch back to your local backend, stop Flutter and rerun the original Android or Chrome command above.

### CI Firebase configuration

The CI build has no generated Firebase files committed in Git. It uses inert placeholders from `mobile/tool/firebase/` by default so formatting, analysis, tests, and the debug build still run. To produce a CI APK that connects to the real Firebase project (or after rotating Firebase API keys), update these repository secrets under **Settings → Secrets and variables → Actions**:

```sh
base64 -w0 mobile/lib/firebase_options.dart
base64 -w0 mobile/android/app/google-services.json
```

Store the outputs as `FIREBASE_OPTIONS_DART_B64` and `GOOGLE_SERVICES_JSON_B64`. The workflow uses them when present and falls back to the placeholders otherwise.

## Update the staging API

Copy the four `GYMVIA_DEPLOY_*` entries from [`.env.example`](.env.example) into your local `.env`. Set the Azure VM's public IPv4 or SSH hostname and the path to your SSH key. With Docker Desktop running in Linux container mode and the VM's host key already trusted by OpenSSH, run from the project root:

```powershell
pwsh -File scripts/deploy-staging-api.ps1
```

The script builds the latest `main` from `origin` in a temporary checkout. It uploads the image, stops the current API, and verifies a PostgreSQL backup under `/var/backups/gymvia` before launching the replacement. The new API uses the VM's current configuration and runs EF Core migrations on startup. The script checks health on the VM and over public HTTPS.

The VM keeps the previous API container for rollback. If the replacement fails after startup was attempted, inspect its logs and migration history before starting the previous image. After a successful deploy, test **AI Coach → Create Program** with a staging account and check that an editable draft appears.

## Build a release package

[`docs/Release_Checklist.md`](docs/Release_Checklist.md) is the human-executable release procedure. The packaging script rebuilds an accepted tag from a clean checkout, runs the backend and mobile checks, exports the source archive, builds the APK, and writes checksums and a manifest:

```powershell
git checkout <tag>
powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag <tag>
```

Outputs go to `artifacts/release/<tag>/` (gitignored). The script prefers the Flutter SDK pinned in `mobile/.fvm/fvm_config.json`, so the build does not depend on the globally installed Flutter version.

## Rehearse database restore and security scans

The [restore and scan scripts](scripts/restore-and-scan/README.md) verify a PostgreSQL backup and restore with seeded data and repeat the Trivy scans used in CI.

## Measure performance

[`scripts/performance/run-performance.ps1`](scripts/performance/run-performance.ps1) starts the Compose stack, seeds 100 users and 10,000 workout sets through the API, and measures ten concurrent simulated users over five minutes on the non-AI endpoints:

```powershell
docker compose up --build -d
powershell -ExecutionPolicy Bypass -File scripts/performance/run-performance.ps1
```

The measurement uses a dedicated container on `127.0.0.1:8081` with `FirebaseAuth__AllowDevelopmentTokens` enabled; the public Compose API on `8080` keeps development tokens disabled. Results and the threshold check are written to `artifacts/wbs-11.7/`.

## Feature work

The scaffold includes the initial account schema, a public health endpoint, Firebase email/password and Google authentication, and the Home, Workouts, History, and Profile navigation shell. App Check, FCM, Drift storage, and the application workflows are implementation tasks tracked in the project plan. Flutter dependencies for those integrations are declared. WBS-1.4 owns Firebase project configuration; the provisional Android application ID `com.gymtracker.app` is registered in the `gymtracker-dd0d6` project and must be confirmed before Play Store publication, because it cannot change afterwards. WBS-8.1 owns AI provider selection.

