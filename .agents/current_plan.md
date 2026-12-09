# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-10.4 restore and scan regression

ExecPlan: [wbs-10-4-restore-scan-regression.md](exec_plans/active/wbs-10-4-restore-scan-regression.md)

- Added `scripts/wbs-10.4/` (disposable PostgreSQL restore rehearsal, realistic seed, Trivy scans) and `docs/evidence/WBS-10.4-restore-scan.md`.
- Restore PASS: 17/17 tables matched by row count and full-table digest; 11 migrations.
- All three scans PASS after adding a runtime OS security update to `backend/GymTracker.Api/Dockerfile`; image smoke test returned HTTP 200.
- Next: re-run both scripts on the committed tree, refresh evidence metadata, then commit (local only; no push).
