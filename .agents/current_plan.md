# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-11.3 security and AI hardening (pushed, PR pending)

ExecPlan: [wbs-11-3-security-ai-hardening.md](exec_plans/active/wbs-11-3-security-ai-hardening.md)

- Commit `4e0eb58` pushed to `origin/feat/wbs-11-3-security-ai-hardening`.
- Verification: 233/233 backend tests, formatting clean, restore re-run PASS.
- Next: open a PR closing #43 only when the user asks.

## WBS-10.3 release packaging

ExecPlan: [wbs-10-3-release-packaging.md](exec_plans/active/wbs-10-3-release-packaging.md)

- `scripts/release/package-release.ps1` and `docs/Release_Checklist.md` are written.
- Release signing now uses `key.properties` when present and falls back to the local debug key for rehearsal builds.
- Commit `00e3510` tagged `v0.1.0-rc.1`; package built with all six checks passing and a byte-reproducible source archive.
- APK SHA-256 `7e2eb7e4…14fd`, archive SHA-256 `2f7752cc…aa87`; evidence: [WBS-10.3-release-packaging.md](../docs/evidence/WBS-10.3-release-packaging.md).
- Next: provide the release keystore for a distributable build; push/tag remotely only on approval.

## WBS-11.4 whole-product integration

ExecPlan: [wbs-11-4-whole-product-integration.md](exec_plans/active/wbs-11-4-whole-product-integration.md)

- `WholeProductIntegrationTests` covers scheduling → logging → progress → share → revoke → edit/delete → unfriend; backend suite 234/234 passed.
- Release APK installs and launches on the `Medium_Phone` AVD; entry/auth screens render (screenshots in `artifacts/wbs-11.4/`).
- Next: owner completes the Firebase sign-in checklist on a physical phone.

## WBS-11.7 performance and release candidate

ExecPlan: [wbs-11-7-performance-release-candidate.md](exec_plans/active/wbs-11-7-performance-release-candidate.md)

- Seed/load harness written; run PASS with 100 users, 10,000 sets, 10 users, 5 minutes, p95 11 ms, 0 errors.
- Clean install and cold launch PASS on the emulator (`TotalTime` 2,947 ms); installed APK is byte-identical to the packaged RC artifact.
- Final Trivy scans on `v0.1.0-rc.1` PASS with 0 secret, dependency, and image findings; evidence finalized in [WBS-11.7-performance-release-candidate.md](../docs/evidence/WBS-11.7-performance-release-candidate.md).
- Next: record the cached-screen timing on a physical device (owner hand-off).
