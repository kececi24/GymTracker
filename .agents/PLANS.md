# Execution Plans (ExecPlans) Policy

This repository tracks substantial multi-step agent workstreams under `.agents/` so any fresh agent or contributor can resume cleanly without relying on chat history.

## Directory layout

- `.agents/AGENTS.md` — Core agent operating rules (preflight gate, Git safety, planning, subagent hygiene, and GymTracker guardrails).
- `.agents/current_plan.md` — Concise index of active workstreams and immediate next steps (~10 lines max per workstream).
- `.agents/exec_plans/active/<slug>.md` — One durable ExecPlan per substantial active workstream.
- `.agents/exec_plans/closed/<slug>.md` — Completed, superseded, or abandoned ExecPlans with recorded outcomes.

## When to create an ExecPlan

Create an ExecPlan when a task spans multiple modules, involves migrations or API/client contract changes, requires staged verification, or may cross multiple sessions. Skip ExecPlans for trivial single-step edits or pure Q&A.

## Required sections in an ExecPlan

Each file in `.agents/exec_plans/active/` should remain concise and cover:

1. **Goal & WBS / Issue reference** — What is being built and which GitHub issue or `docs/Project_Plan.md` WBS activity it satisfies.
2. **Scope & Non-goals** — Concrete boundaries and affected areas (`backend/`, `mobile/`, `landing/`, `docs/`, `.github/`).
3. **Architecture & Key Decisions** — Important design choices, contract details, and rationale.
4. **Discoveries & Blockers** — Environment preflight findings, constraints, or open questions.
5. **Validation Plan & Evidence** — Exact commands/tests run and their outcomes.
6. **Remaining Work** — Short checklist of concrete next steps.

## Closing a workstream

When a workstream finishes (or is abandoned/superseded):

1. Record the final outcome, verification evidence, and PR/commit reference in the ExecPlan.
2. Move the file from `.agents/exec_plans/active/` to `.agents/exec_plans/closed/`.
3. Remove the workstream from `.agents/current_plan.md`.
