# WBS-10.3 Release packaging and reproducibility

## Goal & WBS / Issue reference

Produce a repeatable release package from a clean checkout: APK, source archive, checksums, configuration examples, and a release checklist that a second person can execute.

- WBS activity: `WBS-10.3` in `docs/Project_Plan.md`
- Requirement: FR-22, NFR-12
- Branch: `feat/wbs-10-3-11-4-11-7-release-readiness` (stacked on WBS-11.3)
- Dependency note: final acceptance still waits for WBS-11.10/12.5; this plan rehearses with a local release-candidate tag.

## Scope & Non-goals

In scope:

- `scripts/release/` — one packaging script that verifies a clean tree, runs the release checks, builds the APK, creates the source archive, and writes checksums plus a manifest.
- `docs/Release_Checklist.md` — human-executable release checklist.
- `docs/evidence/WBS-10.3-release-packaging.md` — rehearsal evidence.
- A local annotated release-candidate tag after the work is committed.

Non-goals:

- Creating the final accepted release tag while WBS-11.10/12.5 are pending.
- Publishing artifacts to a store or distributing signing keys.

## Architecture & Key Decisions

- Package the existing CI-equivalent variants: Release backend build/tests, Flutter format/analyze/test, and the APK variant that the repository can sign locally.
- Prefer `git archive` for the source archive so untracked files and local Firebase configs never leak.
- Fail closed when the tracked working tree is dirty, when required checks fail, or when a secret-like file is staged.
- Keep all generated artifacts under `artifacts/` (gitignored); commit only scripts, checklist and evidence.

## Discoveries & Blockers

- Firebase config files exist locally and are gitignored, so the APK can be built but must not be archived into the source package.
- The repository has no release signing configuration; the rehearsal documents which key signed the APK and treats a non-distributable signing key as a limitation.

## Validation Plan & Evidence

```powershell
dotnet format whitespace GymTracker.slnx --verify-no-changes
dotnet test GymTracker.slnx
cd mobile; dart format --output=none --set-exit-if-changed lib test; flutter analyze; flutter test
powershell -ExecutionPolicy Bypass -File scripts/release/package-release.ps1 -Tag v0.1.0-rc.1
```

## Remaining Work

- [x] Write the packaging script and release checklist.
- [x] Add a release signing configuration (`key.properties`, AGP debug-signing fallback).
- [x] Fix clean-checkout Firebase placeholder ordering and conditional `key.properties` limitation check in `package-release.ps1`.
- [x] Run the rehearsal against a local release-candidate tag `v0.1.0-rc.1` and verify Compose startup from the extracted `source.zip` archive.
- [x] Record checksums, APK details, and limitations in evidence.
- [x] Commit the initial packaging work and create the local annotated tag.
- [x] Repeat the Trivy scans on the tagged commit (0 findings).
- [ ] Provide the release keystore for a store-distributable build, complete Release Checklist sign-off, and cut the final accepted tag after WBS-11.10/12.5 (owner/team).
