# GymTracker Mobile

Flutter client for GymTracker.

## Offline workout storage

Workout drafts and pending create/edit requests are stored in a local Drift
SQLite database. Both tables include the authenticated user's UID, and reads
and deletes are scoped to that UID. Queued requests carry the operation ID used
by the API's idempotent write endpoints. On sign-out, the app asks for
confirmation and then clears only that account's drafts and queued writes.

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
