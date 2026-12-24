# Test specification and regression evidence

## Goal and scope

WBS-11.2, WBS-11.6 and WBS-12.4 cover the planned cases in the draft at 414c8fc. The verification branch is test/backend-fscheck-coyote at febd9c9. Production behaviour stays unchanged.

## Decisions and progress

Luna owns the mobile test fixture. The primary agent owns the PostgreSQL recovery rehearsal and report. An isolated PostgreSQL 17 container supports the API tests. Flutter 3.47.9 and .NET 10.0.404 are available. Coyote explored 150 schedules without a reported bug.

## Validation and residual risk

The API suite passed 442 cases on its first run. The recovery test passed on retest after the owner fixture enabled sharing. Flutter passed 291 cases and failed PLAN-02. The focused rerun reproduced rejection of queued DELETE. Dart analysis and .NET whitespace checks passed for the edited fixtures. The disposable PostgreSQL container was removed.

The final specification and its CSV register retain both attempts. DEF-01 remains a product issue. Manual release, device and participant procedures remain outside these automated runs.
