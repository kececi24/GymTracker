# Core integration and regression evidence

## Goal and scope

Complete WBS-11.2 (#41) and record branch regression evidence for WBS-11.6 (#27).

## Design

Commit `787d60ee9803713efc9589c51485a8bc1c26f6c6` extends the existing tests with a file-backed SQLite restart, an older replay after a newer PostgreSQL write, and cancellation through the scheduling endpoint during FCM OAuth refresh.

## Verification

All 146 backend and 37 mobile tests passed. Both formatting checks, Flutter analysis, and PostgreSQL rollback and reapplication passed. The tested revision, environment, and scenario mapping are in [the evidence record](../../../docs/evidence/WBS-11.2-core-integration.md).

## Follow-up

The final WBS-11.6 run is tracked by #27 and follows whole-product integration and security hardening.
