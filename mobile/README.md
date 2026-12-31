# GymTracker Mobile

Flutter client for GymTracker.

## Testing the Rive asset

The regular `flutter test` suite covers the Flutter fallbacks without needing a
GPU. To also decode the shipped asset and check the artboard bindings on Linux,
run these commands from `mobile/` after `flutter pub get --enforce-lockfile`:

```sh
dart run rive_native:setup --platform linux
flutter test tool/rive/native_bundle_test.dart
```

The pinned Rive Linux test library requires a host with glibc 2.43 or later.
This checks the actual file and its bindings, not rendering on a phone.

## Browser database assets

Flutter serves `web/drift_worker.js` and `web/sqlite3.wasm` from the app's own
origin so the browser can open the local workout database. Keep both files
in sync with the Drift version in `pubspec.lock` when updating the package.
The current pair is based on the
[Drift 2.35.4 release](https://github.com/simolus3/drift/releases/tag/drift-2.35.4).
GymTracker patches the worker's Firefox and Safari stack-trace matcher to
avoid exponential backtracking. The matcher uses a single optional
parenthesized span because that span can also contain parentheses.

## Firebase configuration (required locally)

`android/app/google-services.json` and `lib/firebase_options.dart` are gitignored and intentionally not tracked in Git so live Firebase API keys are never committed.

Before running the app for the first time (or after pulling the commit that untracked them), follow the one-time setup in [Firebase local setup](../README.md#firebase-local-setup-required-one-time-step-after-pulling) to generate or restore both files, register your machine's debug SHA-1/SHA-256 (for Google Sign-In), and register your App Check debug token.

## Offline workout storage and synchronization

Workout drafts and pending create/edit requests are stored in a local Drift
SQLite database. Both tables include the authenticated user's UID, and reads
and deletes are scoped to that UID. Queued requests carry the client-generated
UUID `operationId` used by the API's idempotent write endpoints. On sign-out,
the app stops active sync timers, asks for confirmation, and clears only that
account's drafts and queued writes.

`WorkoutSyncService` listens for connectivity transitions (via Android
`ConnectivityManager` through a platform channel), app foreground resume, and
authenticated session startup/restart:

- Queued operations replay in strict FIFO sequence order, serialized through a
  single-flight runner so concurrent triggers never overlap or reorder writes.
- Transient failures (network errors, timeouts, `401` after token refresh,
  `408`, `429`, `5xx`) keep the operation pending and retry with exponential
  backoff up to a bounded retry limit (`5` automatic attempts). Permanent client
  errors (`400`, `403`, `404`, `409`, `422`) halt automatic retries immediately
  until manual intervention.
- Reconnecting from offline to online resets transient retry counters and
  replays the queue automatically.
- Offline workout edits queue a full replacement `PUT /api/workouts/{id}`; when
  synchronized after reconnection, the most recently synchronized write replaces
  the server version (last-synchronized-write-wins, no conflict-resolution UI).

After changing Drift table definitions, regenerate the checked-in database
code from `mobile/`:

```sh
dart run build_runner build
```

See the repository [README](../README.md) for Flutter setup and run commands.

## Progress screen

The Progress tab is visible even when the API is offline; live charts, workout
history, and account-synced transformation photos require the backend. Start the
backend and launch the Android emulator with:

```sh
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

After adding the image picker dependency, fully restart the app instead of using
hot reload.
