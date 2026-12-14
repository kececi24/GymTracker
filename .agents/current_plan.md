# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-11.3 security and AI hardening (pushed, PR pending)

ExecPlan: [wbs-11-3-security-ai-hardening.md](exec_plans/active/wbs-11-3-security-ai-hardening.md)

- Commit `4e0eb58` pushed to `origin/feat/wbs-11-3-security-ai-hardening`.
- Verification: 233/233 backend tests, formatting clean, restore re-run PASS.
- Next: open a PR closing #43 only when the user asks.

## WBS-10.3 release packaging

ExecPlan: [wbs-10-3-release-packaging.md](exec_plans/active/wbs-10-3-release-packaging.md)

- `scripts/release/package-release.ps1` (clean-checkout Firebase placeholder ordering + conditional `key.properties` check) and `mobile/android/app/build.gradle.kts` (AGP `debug` signing fallback) are fixed and verified.
- Commit `00e3510` tagged `v0.1.0-rc.1`; package built with all six checks passing, byte-reproducible source archive (`373` entries, `0` leaks), and verified Compose startup from the extracted archive (`/health` OK, `/openapi/v1.json` 200).
- Evidence: [WBS-10.3-release-packaging.md](../docs/evidence/WBS-10.3-release-packaging.md).
- Next: commit pending fixes on approval, provide release keystore, complete Release Checklist sign-off, and cut the final accepted tag after WBS-11.10/12.5.

## WBS-11.4 whole-product integration

ExecPlan: [wbs-11-4-whole-product-integration.md](exec_plans/active/wbs-11-4-whole-product-integration.md)

- `WholeProductIntegrationTests` (backend, 234/234) and `whole_product_integration_test.dart` (Flutter cross-screen, 50/50) both pass; two `plan_page.dart` layout overflows fixed.
- Live 10/10 signed-in screen walkthrough PASSED on the `Medium_Phone` Android 16 emulator with real Firebase Auth (`gymtracker-dd0d6`) and Docker Compose PostgreSQL (`artifacts/wbs-11.4/step2-plan.png`..`step10-isolation.png`).
- Recorded one low-severity debug-mode controller-disposal defect (`workout_screen.dart`) for WBS-11.9.
- Next: commit pending changes on approval; optional physical-phone confirmation before final release sign-off.

## WBS-11.7 performance and release candidate

ExecPlan: [wbs-11-7-performance-release-candidate.md](exec_plans/active/wbs-11-7-performance-release-candidate.md)

- Seed/load harness run PASS (100 users, 10,000 sets, 10 users, 5 minutes, overall p95 11 ms, heaviest `home-summary` 17 ms, 0 errors); read-only GET mix documented in Limitations.
- Rebuilt release APK clean-install/cold launch PASS on emulator (`TotalTime` 1,646 ms, 0 fatals); warm resume 12–13 ms; warmed tab switches < 100 ms net (live API 0.85–2.21 ms); final Trivy scans PASS (0 findings).
- Evidence: [WBS-11.7-performance-release-candidate.md](../docs/evidence/WBS-11.7-performance-release-candidate.md).
- Next: commit pending changes on approval; optional physical-phone timing confirmation before final release sign-off.
