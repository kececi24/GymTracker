# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-10.4 restore and scan regression

ExecPlan: [wbs-10-4-restore-scan-regression.md](exec_plans/active/wbs-10-4-restore-scan-regression.md)

- Added `scripts/wbs-10.4/` (disposable PostgreSQL restore rehearsal, realistic seed, Trivy scans) and `docs/evidence/WBS-10.4-restore-scan.md`.
- Local commits on `feat/wbs-10-4-restore-scan-regression`: `6ea8a29` (runtime OS update), `51a060a` (scripts and evidence), `dbc4f06` (clean re-run evidence).
- Final run on `51a060a`: restore PASS (17/17 tables by row count and full-table digest, 11 migrations), secrets/dependencies/image scans PASS (0 findings), image smoke test HTTP 200.
- Next: user decision on push/PR for #42; no push performed yet.
