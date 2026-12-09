# AI-use record

| Date | Tool | Purpose | Affected artifacts | Human validation |
| --- | --- | --- | --- | --- |
| 2026-11-08 | Codex | Draft the WBS-10.1 repository foundation | ASP.NET Core API, EF migration, Flutter Android shell, Compose, CI, setup guide | Pending team review and CI evidence |
| 2026-11-08 | Gemini 4 Argon | Implement WBS-8.1, WBS-1.3, and WBS-3.3 backend packages | AI provider adapter (`AiProviderAdapter.cs`, `AI_Provider_Feasibility.md`), Firebase token verification and profile APIs (`FirebaseTokenAuthentication.cs`, `IdentityAndProfileEndpoints.cs`), program snapshot CRUD and catalogue (`ProgramEndpoints.cs`, `CatalogSeedData.cs`, EF migration), and xUnit PostgreSQL integration tests | Verified via xUnit test suite, EF migration/rollback checks, and format verification |
| 2026-12-08 | Codex | Strengthen WBS-11.2 failure tests and record initial WBS-11.6 regression evidence | Workout replay, FCM cancellation, SQLite restart tests, and [regression evidence](evidence/WBS-11.2-core-integration.md) | Automated checks passed. Team review and the final integrated regression run are pending. |
| 2026-12-09 | DeepSeek V4.1 Flash Free (opencode) | Implement the WBS-10.4 restore and scan regression scripts and record evidence | `scripts/wbs-10.4/`, [restore and scan evidence](evidence/WBS-10.4-restore-scan.md), `backend/GymTracker.Api/Dockerfile`, `.gitignore` | Restore rehearsal and all three Trivy scans passed; the image smoke test returned HTTP 200. Team review pending. |
