# Contributing to GymTracker

This guide documents the repository's **branch naming**, **commit message**, **pull request**, **local verification**, and **CI** standards. Every contributor follows these rules for all changes.

For AI-assisted development and persistent agent planning conventions, also see [`AGENTS.md`](AGENTS.md) and [`.agents/AGENTS.md`](.agents/AGENTS.md).

---

## 1. Repository structure

| Path | Description |
| --- | --- |
| `backend/GymTracker.Api/` | ASP.NET Core (.NET 10) REST API, EF Core migrations, PostgreSQL 17 persistence, AI adapter, FCM reminders |
| `backend/GymTracker.Api.Tests/` | xUnit smoke, integration, and regression tests |
| `mobile/` | Flutter Android client (Riverpod, Dio, Drift/SQLite offline queue, Firebase Auth/App Check/Messaging) |
| `landing/` | Static project landing page |
| `docs/` | Project charter, project plan (WBS), requirements specification, API reference, evidence, and AI-use log |
| `.github/` | CI workflows (`.github/workflows/ci.yml`), issue templates, and pull request template |
| `.agents/` | Agent operating guidelines and persistent execution plans |

---

## 2. Branch names

### Pattern

```text
<type>/<short-description>
```

For work tied to a Work Breakdown Structure (WBS) task from [`docs/Project_Plan.md`](docs/Project_Plan.md), include the WBS identifier:

```text
<type>/wbs-<major>-<minor>-<short-description>
```

### Rules

- Use **lowercase English** and ASCII characters only.
- Separate words with **hyphens (`-`)** rather than underscores or spaces.
- `<type>` must be one of: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `ci`, `style`.
- Keep `<short-description>` concise (2–5 words) and describe the work, not the author.
- Branch from an up-to-date `main` branch.
- Keep one branch per issue or logical task, and delete the branch after its pull request is merged.

### Examples

| Good | Bad | Why |
| --- | --- | --- |
| `feat/wbs-6-3-client-sync-reconnection` | `ahmet-work` | Names a person instead of the work |
| `fix/progress-edit-controller-dispose` | `fix1`, `new-branch` | Not descriptive |
| `chore/agents-and-contributing` | `Chore/Agents_Contributing` | Uppercase and underscores |
| `docs/api-reference-workouts` | `docs/antrenman-api` | Non-English / non-ASCII |

---

## 3. Commit messages

### Pattern

Use **Conventional Commits**:

```text
<type>(<scope>): <summary>
```

Leave `(<scope>)` out when the change spans multiple areas or is repository-wide (for example `ci: pin flutter action version`).

### Rules

- Write in **English**.
- Keep `type` and `scope` lowercase.
- Write `<summary>` in the **imperative mood** (`add`, `fix`, `update`, `remove`, `refactor`) — it should complete the sentence *"If applied, this commit will ___"*.
- Start `<summary>` with a lowercase letter, omit a trailing period, and keep the header at most **72 characters**.
- Keep **one logical change per commit**.
- Add a blank line and a concise body when the motivation or trade-off is not obvious from the diff.
- Pull request titles should follow the same format.

### Types

| Type | When to use | Example |
| --- | --- | --- |
| `feat` | New user-facing or API capability | `feat(mobile): replay queued writes on reconnect` |
| `fix` | Bug fix | `fix(workouts): reject duplicate operationId with different payload` |
| `docs` | Documentation only | `docs(api): document workout sync idempotency rules` |
| `test` | Adding or updating tests only | `test(sync): cover bounded retry exhaustion` |
| `refactor` | Code restructuring without behavior change | `refactor(progress): extract set editor dialog widget` |
| `chore` | Tooling, dependencies, repository housekeeping | `chore(agents): add agent guidelines and contributing guide` |
| `ci` | GitHub Actions or pipeline changes | `ci: upload backend regression evidence` |
| `style` | Formatting-only changes | `style(mobile): apply dart format` |

### Scopes

| Area | Suggested scopes |
| --- | --- |
| Backend | `backend`, `api`, `auth`, `profile`, `programs`, `scheduling`, `workouts`, `progress`, `ai`, `notifications`, `db` |
| Mobile | `mobile`, `sync`, `storage`, `home`, `plan`, `history`, `ui` |
| Web / Docs / Infra | `landing`, `docker`, `ci`, `deps`, `docs`, `agents` |

---

## 4. Pull requests

1. Open a pull request against `main` using [`.github/pull_request_template.md`](.github/pull_request_template.md).
2. Link the tracked issue and WBS task in **Related Issue / WBS Task** (for example `Closes #40 (WBS-6.3)`).
3. Fill in the **Type of Change**, **Scope**, and **Verification** checklists honestly based on what you actually ran.
4. Ensure all CI checks are green before merging.
5. Follow peer review ownership from [`docs/Project_Plan.md`](docs/Project_Plan.md) (frontend work reviewed by another frontend teammate; backend/infrastructure work reviewed by another backend/DevOps teammate).

---

## 5. CI checks and local verification

Every pull request and every push to `main` or `dev` runs [`.github/workflows/ci.yml`](.github/workflows/ci.yml). All jobs must pass before merging.

| CI job | What it verifies | Local commands |
| --- | --- | --- |
| `backend` | .NET 10 SDK restore, whitespace formatting, Release xUnit regression suite against PostgreSQL 17, EF Core `has-pending-model-changes`, migration apply -> rollback to `0` -> re-apply | `dotnet format whitespace GymTracker.slnx --verify-no-changes`<br>`dotnet test GymTracker.slnx`<br>`dotnet tool restore`<br>`dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api` |
| `android` | Flutter `3.47.x`, `flutter pub get --enforce-lockfile`, Firebase CI placeholder setup, Dart formatting, static analysis, widget/unit tests (plus debug APK build on pushes to `main`) | From `mobile/`:<br>`flutter pub get --enforce-lockfile`<br>`dart format --output=none --set-exit-if-changed lib test`<br>`flutter analyze`<br>`flutter test` |
| `compose` | `docker compose up --build -d`, `/health` and `/openapi/v1.json` contract smoke checks, and Trivy secret, dependency lockfile, and API image vulnerability scans (`HIGH`, `CRITICAL`) | `docker compose up --build -d`<br>`curl --fail http://localhost:8080/health`<br>`curl --fail http://localhost:8080/openapi/v1.json`<br>`docker compose down -v` |

### When a CI check fails

1. Inspect the failed job in the PR **Checks** tab and reproduce the exact command locally.
2. Push the fix to the **same branch** (do not open a duplicate PR).
3. Common fixes:
   - **Backend formatting**: run `dotnet format whitespace GymTracker.slnx`.
   - **EF Core pending model changes**: add a migration (`dotnet ef migrations add <Name> --project backend/GymTracker.Api`) and verify upgrade, rollback (`database update 0`), and re-apply against PostgreSQL.
   - **Mobile formatting**: run `dart format lib test` from `mobile/`.
   - **Drift schema changes**: run `dart run build_runner build` from `mobile/` and commit the regenerated `.g.dart` files.
   - **Trivy secret/vulnerability failures**: remove committed secrets immediately (rotate if leaked) or update the vulnerable dependency lockfile.

---

## 6. Secrets and local Firebase configuration

Never commit secrets or live environment files:

- `.env` (copy from `.env.example` locally)
- `mobile/android/app/google-services.json`
- `mobile/lib/firebase_options.dart`
- `*service-account*.json`, `firebase-admin*.json`, `key.properties`, `*.jks`, `*.keystore`

Follow the local setup steps in [`README.md`](README.md) and [`mobile/README.md`](mobile/README.md). CI automatically falls back to the inert placeholders in `mobile/tool/firebase/` when repository secrets are not injected.

---

## 7. AI-assisted contributions

When AI tools are used for substantial engineering or documentation work:

- Follow the repository policies in [`AGENTS.md`](AGENTS.md) and [`.agents/AGENTS.md`](.agents/AGENTS.md).
- Validate all generated code, migrations, and documentation locally before opening a PR.
- Record significant AI-assisted deliverables in [`docs/AI_Use_Log.md`](docs/AI_Use_Log.md) as required by the course project plan.
