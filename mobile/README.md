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
