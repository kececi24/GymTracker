# Moderation runbook

Use this guide to operate and rehearse the report queue. It covers the reporting work in [#133](https://github.com/kececi24/GymTracker/issues/133) and [#134](https://github.com/kececi24/GymTracker/issues/134), not the other Google Play release gates.

## Enable the desk

1. Apply the backend migrations in the normal deployment process. Serve the panel at `/admin/moderation/` on the **same HTTPS origin** as the API. The sign-in page is not a source of report data.
2. Set `Moderation:Enabled=true`, `FirebaseAuth:AllowDevelopmentTokens=false`, and `FirebaseAuth:VerifySignatureAndRevocation=true`. Configure the verified Firebase project on the server. Intake and staff calls fail closed unless the conditions are met.
3. Set `Moderation:Panel:Enabled=true` and the public Firebase **Web app** settings `Moderation:Panel:Firebase:{ApiKey,AuthDomain,ProjectId,AppId}`. Match the backend project ID; authorize the HTTPS panel host and Google sign-in for that project. Never put service-account keys or staff credentials in the panel, repository or PR. The panel keeps the Firebase session in memory.
4. Configure trusted server-side `Moderation:ReaderUids` for metadata-only reviewers and `Moderation:ModeratorUids` for the staff who can inspect excerpts, assign and decide cases. For environment variables, `Moderation__ReaderUids__0` denotes the first array entry; use the equivalent moderator setting for a decision-maker. Use individual staff identities and revoke access when roles change. Do not grant access on the basis of an email domain or an app user's properties.

## Intake and decisions

A member selects a specific Coach reply, another member's group message, or a reportable member and chooses a reason. All three go through `POST /api/moderation/reports`. A receipt means the case reached intake, **not** that staff have acted. Retrying the same target as the same reporter returns the existing reference during its retention period.

Designate a **community moderation owner** for UGC reports and an **AI Coach safety owner** for Coach escalations before enabling the feature for real users. The duty moderator filters the queue by source, status or assignee. Open a case and use the stable reference in private handoffs. Assign it to an eligible staff member and move it from **Open** to **In review**. An in-review case can be resolved or escalated with a disposition and categorical reason. Take escalated cases back into review before resolving. If another reviewer updated the case, reload and check the current assignment and state before deciding again.

- For a **group message**, only a moderator can explicitly request a limited excerpt of the single reported message. The API caps it at 240 Unicode code points and masks common contact details; this is not a guarantee that all sensitive text is removed. Do not copy it into notes, public issues or chat. A removed or no-longer-available message may have no preview.
- For a **member** or **Coach reply**, the desk shows case metadata, not private conversations, prompts, images, health history or full Coach output. Escalate insufficient evidence to the appropriate owner through the organization's approved handling process. Do not request full chat exports.
- A disposition records a decision. It does **not** by itself remove a message, suspend a member, notify a provider or complete an appeal. The assigned operator must communicate or carry out any separately authorized follow-up using the reference. Do not mark an intended action complete solely because a status changed.

## Evidence lifetime

The case records the reporter and subject internally for access, deduplication and erasure, plus the target reference, source, categorical reason and limited metadata. The queue does not copy message bodies, Coach prompts, photos or full histories. The staff audit records who accessed or changed a case, when, and the categorical decision/assignment details, not reported message text.

- `Moderation:ReportRetentionDays`: **90 days** by default, allowed 1–180, from filing. Expired cases drop out of the queue even before physical cleanup.
- `Moderation:AuditRetentionDays`: **365 days** by default; may not be shorter than the case lifetime or longer than 730 days. The backend sweeps expired records hourly while running, including when intake is disabled. Check operational logs for cleanup failures. Deleted reporter/subject accounts remove the linked cases; content-free staff audit records have a separate lifetime.
- Backups and operator-managed incident systems are separate. The release owner must reconcile their access, deletion and retention schedules with the user-facing privacy notices. Do not promise that deleting a live row purges every backup.

## Release rehearsal

Use an isolated staging build, a disposable database and synthetic accounts. Record the version, exact commit, environment, CI run, and pass/fail per step. Do not publish credentials, real report data or screenshots of private reports.

| Check | Expected result |
| --- | --- |
| Two group members, two messages; report one message and its author separately. | Two references in the **Community** queue with different target types. No unrelated message or user profile data. The group-message excerpt is on demand, not displayed by default. |
| Report a specific assistant reply from a synthetic Coach chat. | A case in the **AI Coach** queue for that reply; no prompt, full conversation or uploaded image in the case or audit. Use the deterministic test provider where appropriate. |
| Open the desk as an ordinary member, then a reader, then a moderator. | The member cannot read or change cases. The reader sees metadata only. A moderator can filter, assign, review, and resolve or escalate. Verify the saved state after refresh and audit actor/action/time without copying content. |
| Use two moderator sessions on one fixture. | A stale update does not overwrite the first decision. Sign out and verify case details and excerpts disappear. |
| Check UGC from fresh email and Google-sign-in accounts, then block another member. | Acceptance of current community terms precedes posting. A block persists across sign-out/sign-in and prevents the affected direct interactions; unblocking does not restore revoked friendships, grants or invitations. Reporting/blocking do not require accepting terms first. |
| Exercise expiry with old synthetic cases and audit rows. | Expired cases are unreadable, eligible rows are purged, and younger records remain. Check erasure of a synthetic subject/reporter independently of the retention clock. |

Passing CI or a mocked browser smoke is not evidence of production Firebase sign-in, operational staffing, a physical device test or Google Play approval. Keep those results distinct in the release checklist.
