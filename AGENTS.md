# AGENTS.md

Welcome to **GymTracker** — an Android-first, AI-assisted fitness planning and workout tracking application.

## Mandatory agent instructions

Read and follow [`.agents/AGENTS.md`](.agents/AGENTS.md) before executing substantial work. It defines:

- **Execution Environment Gate** (preflight verification before implementation or test campaigns);
- **Version Control Safety** (Git is read-only unless mutation is explicitly authorized);
- **Persistent Planning** (`.agents/current_plan.md`, `.agents/exec_plans/active/`, `.agents/exec_plans/closed/`, and [`.agents/PLANS.md`](.agents/PLANS.md));
- **Context Hygiene and Subagents**;
- **GymTracker Repository Guardrails**.

For branch naming, commit messages, PR requirements, and CI checks, follow [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Repository map

| Path | Contents |
| --- | --- |
| `backend/GymTracker.Api/` | ASP.NET Core (.NET 10) API, EF Core models/migrations, PostgreSQL 17 persistence, Firebase auth & FCM reminders, AI adapter |
| `backend/GymTracker.Api.Tests/` | xUnit API and PostgreSQL integration tests |
| `mobile/` | Flutter Android client (Riverpod, Dio, Drift/SQLite offline storage & sync, Firebase Auth/App Check/FCM) |
| `landing/` | Static product landing page (`index.html`, CSS, JS) |
| `docs/` | Project charter, `Project_Plan.md` (WBS definitions), `Requirements_Specification.md`, `API_Reference.md`, `AI_Use_Log.md`, and verification evidence |
| `.github/` | GitHub Actions CI workflow (`workflows/ci.yml`), issue templates, and PR template |
| `.agents/` | Agent operating instructions and persistent ExecPlans |

## Quick verification commands

- **Backend**:
  - `dotnet format whitespace GymTracker.slnx --verify-no-changes`
  - `dotnet test GymTracker.slnx`
- **Mobile** (from `mobile/`):
  - `dart format --output=none --set-exit-if-changed lib test`
  - `flutter analyze`
  - `flutter test`
- **Docker Compose**:
  - `docker compose up --build -d` and verify `GET http://localhost:8080/health` and `GET http://localhost:8080/openapi/v1.json`

## Key non-negotiables

- Never commit secrets or local Firebase configs (`.env`, `google-services.json`, `firebase_options.dart`, service-account JSONs, keystores).
- Never persist AI-generated workouts, goals, or programs without explicit user confirmation.
- Keep `mobile/pubspec.lock` in sync with `mobile/pubspec.yaml` and regenerate Drift outputs (`dart run build_runner build`) after Drift table changes.
- Verify EF Core pending model changes and migration rollback whenever the database schema changes.
