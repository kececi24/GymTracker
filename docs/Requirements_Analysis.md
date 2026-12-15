# Software Engineering — Requirements Analysis

## Cover Page

| Field | Details |
|---|---|
| **Course** | BLG 411E Software Engineering |
| **Report name** | Requirements Analysis |
| **Project title** | GymTracker: AI-assisted Fitness Planning and Tracking |
| **Group name / number** | CSHA |
| **Group members** | Ahmet Abalı — 150240052; Can Sei Keçeci — 150240007; Hamza Çevikbaş — 150240025; Selim Efe Aytemur — 150230070 |
| **Instructor** | Prof. Dr. Tolga Ovatman; Assoc. Prof. Dr. Ayşe Tosun |
| **Submission date** | 2026-11-23 |
| **Document version** | 2.1 |

---

## Change Log

| Version | Date | Author(s) | Section(s) affected | Change type | Description of change |
|---|---|---|---|---|---|
| 1.0 | 2026-11-02 | All members | All | Added | Requirements Specification submitted for review and feedback. |
| 2.0 | 2026-11-23 | All members | Cover | Updated | Report name, date, and version corrected for this deliverable. |
| 2.0 | 2026-11-23 | All members | §3.4 | Updated | All 21 use cases rewritten with numbered actor/system steps, alternative and exception flows. |
| 2.0 | 2026-11-23 | All members | §4 | Updated | UI model extended from 5 to 9 screens. Out-of-scope mock-up content (age entry, appearance, timer, muscle percentages, coaching chat, nutrition, health indicators) removed. |
| 2.0 | 2026-11-23 | All members | §2, §3.2, §5 | Updated | Condensed requirements, scenarios, and data-flow descriptions. |
| 2.1 | 2026-12-15 | Project team | Cover, §2–§6 | Updated | Adopted the template title and UML notation, folded reminders into UC-09, moved delivery work out of the product model, and clarified the ER and DFD views. |

---

## 1. Introduction

GymTracker helps Android users aged 16 and above plan training, log workouts, review progress, and share summaries privately. It supports offline drafts, reminders, and editable AI proposals that require confirmation before saving. GymTracker provides no medical advice.

Requirements trace to Project Plan tasks (T-01–T-12), deliverables, and WBS activities. Web and iOS, nutrition, GPS, wearables, and T-13–T-17 are deferred.

### 1.1 Definitions and Abbreviations

| Term | Definition |
|---|---|
| AI proposal | An AI-generated goal, program, workout draft, or explanation. |
| Draft | A workout record saved on the device but not yet accepted by the server. |
| Queued operation | A device-stored create, update, or delete request with a unique ID. |
| Last-write-wins | The latest server-accepted edit wins. |
| Eligible resistance set | A completed set of a resistance-category catalogue exercise with external load ≥ 0 kg. |
| Training volume | Σ (repetitions × external load in kg) over eligible resistance sets. |
| Personal record (PR) | For one exercise, the maximum external load and, separately, the maximum repetitions in a single set. |
| Display timezone | IANA timezone for displaying dates and times. |
| Primary flows | Sign-in, onboarding, programs, scheduling, workout recording, history, dashboard, AI draft review, sharing. |
| Transient failure | Connectivity loss, timeout, or 5xx response during sync. |
| FCM / App Check | Firebase Cloud Messaging (push notifications) / Firebase request attestation. |
| KVKK / GDPR | Turkish Personal Data Protection Law No. 6698 / EU General Data Protection Regulation. |
| WCAG / dp | Web Content Accessibility Guidelines / density-independent pixel. |
| MoSCoW | Must / Should / Could / Won't prioritisation. |

---
## 2. System Requirements

### 2.1 Functional Requirements

Each functional requirement specifies what GymTracker shall do. All are **Must** (MoSCoW).

| ID | Task | Deliverable | Functional requirement | Verification / acceptance condition |
|---|---|---|---|---|
| FR-01 | T-01 | D-01, D-08 | Allow email-and-password registration. | Account created; malformed or duplicate emails rejected with a message. |
| FR-02 | T-01 | D-01 | Allow sign-in with a registered email or Google account. | Both types sign in; wrong credentials open no session. |
| FR-03 | T-01 | D-08 | Require a valid, unexpired identity token for private data. | Missing or expired tokens get an authorization error and no data. |
| FR-04 | T-01 | D-01 | Before opening the dashboard on first sign-in, collect display name and timezone. Goals, experience, and equipment are optional. | Values persist; onboarding is not repeated. |
| FR-05 | T-01 | D-01 | Require acknowledgement of the medical-advice disclaimer during onboarding. | Cannot finish without it; time stored. |
| FR-06 | T-01 | D-01, D-08 | Let signed-in users view and edit only their own profile. | Edits persist; other profiles are rejected. |
| FR-07 | T-01, T-06 | D-01, D-04 | On logout with unsynced items, show how many would be deleted. Offer *Sync first* (online only), *Log out anyway*, and *Cancel*. | Count and options correct; no warning when nothing is pending. |
| FR-08 | T-01, T-06 | D-01, D-04 | On confirmed logout, clear the user's drafts, queue, and cache before ending the session. | No local data remain; Cancel changes nothing. |
| FR-09 | T-01 | D-01, D-08 | After account-deletion reconfirmation, permanently erase the account, profile, goals, programs, schedule, workouts, connections, shares, identity-provider account, and local data. End the session. | No records remain; shares fail; the email can register a new, empty account. |
| FR-10 | T-02 | D-01 | Let users create, edit, and delete their own fitness goals. | Changes persist; others cannot see goals. |
| FR-11 | T-02 | D-01 | Let users record experience and available equipment. | Values persist and feed FR-39. |
| FR-12 | T-02 | D-01 | Let users set their notification and privacy preferences. | Values persist; disabled reminders are not sent. |
| FR-13 | T-03 | D-02, D-08 | Offer catalogue browsing and filtering by primary muscle. | ≥ 20 reviewed exercises; filters return exact matches. |
| FR-14 | T-03 | D-02, D-08 | List and open predefined program templates. | ≥ 3 templates open with exercises and sets. |
| FR-15 | T-03 | D-02, D-08 | Let users build programs from catalogue exercises or templates with sets, repetitions, and target load. | Both ways work; non-positive reps or sets and negative loads rejected. |
| FR-16 | T-03 | D-02, D-08 | Save each program edit as a new immutable version. Preserve earlier versions. | Old workouts still show their version. |
| FR-17 | T-03 | D-02 | Offer saved program selection when scheduling or starting a workout. | Both flows record the current version. |
| FR-18 | T-04 | D-03 | Show planned sessions by week and month in the display timezone. | Cases TZ-1 to TZ-4 pass. |
| FR-19 | T-04 | D-03 | Let users create, move, and cancel their own planned sessions. | Changes persist; others' sessions cannot be changed. |
| FR-20 | T-04 | D-03 | Allow per-session reminder lead times with a 30-minute default. | Default 30 min; changes used by FR-21. |
| FR-21 | T-04 | D-03 | Send push reminders at session start minus lead time. Suppress cancelled sessions, superseded times, and disabled reminders. | Job log and test device show correct dispatch and none in excluded cases. |
| FR-22 | T-05 | D-04 | Let users log exercises, sets, repetitions, and external load during or after a workout. | Saved workouts appear in history; invalid units, exercises, or versions rejected. |
| FR-23 | T-05 | D-04 | Require confirmation for owned workout edits or deletions. Reject changes to another user's workouts. | Changes persist; others' records rejected. |
| FR-24 | T-06 | D-04, D-08 | When the server is unreachable, save user-scoped drafts and queued operations and show *Saved on device*. | Draft survives restart; other accounts cannot see it. |
| FR-25 | T-06 | D-04, D-08 | Replay queued operations in creation order when connectivity returns. | Create, edit, delete applied in order. |
| FR-26 | T-06 | D-04 | Retry transient failures up to five times with increasing delays. Keep failed operations queued with *Sync failed* and manual retry. Resume automatically on connectivity change or startup. | Stub logs five delayed attempts; manual retry succeeds. |
| FR-27 | T-06 | D-04, D-08 | Use unique operation IDs so replays create at most one server record. | Double replay yields one record. |
| FR-28 | T-06 | D-04, D-08 | Apply each accepted queued edit via last-write-wins without prompting for conflict resolution. | A later-accepted offline edit is stored. |
| FR-29 | T-07 | D-06 | Let users browse their workout history and open details. | Records shown; empty and error states shown. |
| FR-30 | T-07 | D-06 | Calculate training volume per workout and selected period. | Matches hand-computed fixtures. |
| FR-31 | T-07 | D-06 | Count completed sessions in the selected period. | Matches fixtures. |
| FR-32 | T-07 | D-06 | Calculate each exercise's maximum-load and maximum-repetition records. | Matches fixtures; bodyweight: reps only. |
| FR-33 | T-07 | D-06 | Count completed sets by primary muscle group. | Matches fixtures. |
| FR-34 | T-07 | D-06 | Show at least two dashboard charts using FR-30–FR-33 metrics. | Charts equal API results. |
| FR-35 | T-07 | D-06 | Recalculate affected metrics after workout edits or deletions. | Next load matches updated fixtures. |
| FR-36 | T-08 | D-05 | Convert workout notes into editable drafts of catalogue exercises and sets. Show the original text beside the draft. | Every test sample yields a catalogue-only draft. |
| FR-37 | T-08 | D-02, D-05 | Save AI-generated workouts, goals, and programs only after explicit confirmation. | Only Confirm saves. |
| FR-38 | T-08 | D-05 | Generate editable goal suggestions from stated goals and preferences. | Edit, accept, reject work; accept stores the edit. |
| FR-39 | T-08 | D-02, D-05 | Generate editable program proposals from goals, experience, and available equipment. | Uses only catalogue exercises and owned equipment; editable. |
| FR-40 | T-08 | D-05 | Show the medical-advice disclaimer before any AI program proposal can be accepted. | Accept appears only with the disclaimer. |
| FR-41 | T-08 | D-05, D-06 | Explain progress using only the user's computed metrics. Keep explanations out of workout history. | Payload holds only own metrics; history unchanged. |
| FR-42 | T-08 | D-05 | Show AI request progress and allow cancellation. | Cancel stops it and keeps input. |
| FR-43 | T-08 | D-05 | Abandon AI requests after 30 seconds and show a recoverable error. | 35 s stub times out at 30 s (±1 s). |
| FR-44 | T-08 | D-05 | On timeout, invalid output, quota exhaustion, or provider outage, retain input and offer the manual flow. | Each failure keeps input and offers manual entry. |
| FR-45 | T-09 | D-07 | Support friend requests and recipient acceptance or rejection. | Only accepted requests connect. |
| FR-46 | T-09 | D-07 | Let either friend remove the connection and end all shares between them. | Shares then fail. |
| FR-47 | T-09 | D-07 | Let users share completed-workout summaries with selected friends. | Friend opens it; strangers cannot be chosen. |
| FR-48 | T-09 | D-07 | Let owners revoke shares at any time. | Former recipient rejected. |
| FR-49 | T-09 | D-07 | Show each shared summary only to its recipient while both the friendship and share are active. | Third parties and former recipients rejected. |

**Functional rules and assumptions.**
- **Identity** always comes from a server-verified token.
- **Units and time:** timestamps are stored in UTC with the display timezone; load is normalized to kilograms; bodyweight exercises contribute repetitions only, never volume.
- **Reviewed catalogue:** two members have checked each entry's name, muscle, category, and equipment.
- **Timezone cases (FR-18, FR-19):** TZ-1: an 18:00 Europe/Istanbul session is stored as 15:00 UTC and shown at 18:00. TZ-2: after switching to Europe/London (UTC+0), it shows at 15:00 and its UTC value is unchanged. TZ-3: a 01:00 Istanbul session appears on the correct local day. TZ-4: a Europe/Berlin session on a daylight-saving transition date shows the entered local time; a non-existent local time moves to the next available time.
- **Sync:** last-write-wins may overwrite another device's earlier change; this is documented and no conflict screen exists.
- **AI output** is an untrusted proposal and cannot invoke persistence directly.
- **Roles:** trainers have ordinary user permissions; there is no administrator role.
- **Backups** may hold deleted accounts until rotated; after a restore, later deletions are re-applied before reopening.

### 2.2 Non-functional Requirements

Measurements use the Docker Compose development host, one Android device, 100 seeded users, and 10,000 seeded sets.

| ID | Quality attribute | Non-functional requirement | Applies to | Verification / measurement |
|---|---|---|---|---|
| NFR-01 | Security — authorization | Every private endpoint shall derive identity from a verified token and enforce ownership; shared summaries also require an active friendship and share. | FR-03, FR-06–FR-35, FR-45–FR-49 | Negative API tests per case. |
| NFR-02 | Security — confidentiality | AI credentials shall stay on the server; private workout data shall be excluded from logs; traffic off the developer machine shall use TLS; local caches shall be user-scoped and cleared on logout. | Whole system | Secret scan, log and TLS checks, logout tests. |
| NFR-03 | Privacy | Personal data shall serve only §2.1 features; AI requests shall carry no name or email, with provider training opt-out enabled. Users can erase their data (FR-09) per KVKK/GDPR. | FR-09, FR-36–FR-41 | Payload and settings inspection; deletion test. |
| NFR-04 | Security — AI integrity | AI output shall be validated against schema, catalogue references, units, and value ranges before display; prompts shall contain only the current user's data. | FR-36–FR-44 | Adversarial stub tests. |
| NFR-05 | Performance | Non-AI API requests shall have a 95th-percentile latency ≤ 1 s with 10 concurrent users over five minutes; cached primary screens shall load in ≤ 2 s. | FR-01–FR-35, FR-45–FR-49 | Recorded load test. |
| NFR-06 | AI responsiveness | AI requests shall show progress at start, be cancellable, and time out after 30 s. | FR-42–FR-44 | Stub tests. |
| NFR-07 | Usability and accessibility | Primary flows shall support 200% text scaling without clipping, contrast of 4.5:1 (3:1 for large text and controls, WCAG 2.1 AA), labelled controls, 48 × 48 dp touch targets, and visible save, sync, and error states. | Primary flows, UT-01–UT-03 | Non-author checklist, contrast checker, widget tests. |
| NFR-08 | Reliability | A draft acknowledged as saved shall survive app termination; sync shall be idempotent; cancelled sessions shall send no reminder. | FR-21, FR-24–FR-28 | Kill, reconnect, duplicate, and cancellation tests. |
| NFR-09 | Degraded operation | No uptime target is set. While the backend is unreachable, manual workout recording and cached history shall remain usable. | FR-22, FR-24, FR-29 | Backend-stopped test; later sync. |
| NFR-10 | Calculation correctness | Metrics shall use §1.1 units and only eligible stored sets, and reflect edits and deletions. | FR-30–FR-35 | Fixture comparison. |
| NFR-13 | Cost control | AI usage shall be capped by configuration (WBS-8.1); at the cap, AI features are disabled with a message while manual functions remain. | FR-36–FR-44 | Simulated quota exhaustion; configuration inspection. |
| NFR-14 | Compatibility | The client shall run on Android 8.0 (API 26) or later, phone-sized, portrait. | Android client | Primary flows on the test device and an API 26 emulator. |
| NFR-15 | Localization | The UI shall be in English, dates shall follow the display timezone, and user-visible text shall live in resource files. | Android client | UI review and a check for hard-coded text. |

**Notes.** A *stub* is a controllable fake AI provider or server. An unmet target is recorded with an acceptance decision (PR-03), not reported as passed.

### 2.3 Platform Constraints

| ID | Task | Deliverable | Constraint or delivery requirement | Verification |
|---|---|---|---|---|
| CON-01 | T-01, T-10 | D-01, D-08 | Identity via Firebase Authentication and Google Sign-In; the backend verifies Firebase ID tokens; App Check supplements authorization. | Both sign-in types work; forged tokens are rejected. |
| CON-02 | T-04 | D-03 | Reminders are delivered through FCM. | A reminder reaches the test device. |
| CON-03 | T-10 | D-08 | PostgreSQL is the only server database, changed only through versioned migrations. | A clean instance migrates; integration tests use PostgreSQL. |
| CON-04 | T-10 | D-08 | The backend exposes REST endpoints documented in OpenAPI that match the implementation. | Contract check finds no differences. |
| CON-05 | T-10 | D-01, D-08 | Client in Flutter/Dart; backend in C#/ASP.NET Core. | Repository and build inspection. |
| CON-06 | T-08 | D-05 | One AI provider behind an adapter; provider and model recorded in WBS-8.1. | Decision record exists; the stub swaps in without domain changes. |

---
## 3. Use Cases

### 3.1 User Types

| ID | User type / actor | Description and responsibilities | Goals / typical actions | Requirements |
|---|---|---|---|---|
| UT-01 | Registered user | Beginner, recreational athlete, or trainer; trainers have the same permissions. | Manage own account, goals, programs, schedule, workouts, metrics, AI proposals, and shares. | FR-02–FR-49 |
| UT-02 | Prospective user | Person aged 16+ setting up an account. | Register or sign in, acknowledge the disclaimer, complete onboarding. | FR-01, FR-02, FR-04, FR-05 |
| UT-03 | Connected friend | A UT-01 account acting as a friend-request or share recipient. | Accept or reject requests, view active shared summaries. | FR-45–FR-49 |
| UT-06 | Identity provider | Firebase Authentication and Google Sign-In. | Authenticate users, issue tokens, delete identities. | FR-01–FR-03, FR-09 |
| UT-07 | AI provider | External language model behind the backend adapter. | Return structured proposals or explanations. | FR-36–FR-44 |
| UT-08 | Push notification service | Firebase Cloud Messaging. | Deliver reminders. | FR-21 |

**Access distinctions.** Accounts access their own records and active shares addressed to them. The pilot has no in-app administrator.

### 3.2 User Scenarios

#### 3.2.1 Personas

| ID | Persona | User type | Goals and context | Needs or constraints |
|---|---|---|---|---|
| P-01 | Elif (19), beginner student | UT-02, UT-01 | Builds a twice-weekly gym habit around classes. | Simple flows, reminders, safe guidance. |
| P-02 | Mert (27), returning lifter | UT-01 | Trains in a basement with weak signal; wants fast logging. | Offline saving; logging from rough notes. |
| P-03 | Zeynep (24), intermediate athlete | UT-01, UT-03 | Tracks volume and PRs; adapts programs. | Stable history; AI only with consent. |
| P-04 | Burak (32), part-time trainer | UT-01, UT-03 | Reviews workouts partners choose to share. | Private by default; revocable sharing. |

#### 3.2.2 Scenario Narratives

**SC-01: Set up an account** (P-01; FR-01–FR-09). Elif registers, sets her name, timezone, level, and equipment, and acknowledges the disclaimer. On logout with a pending draft she chooses *Sync first*.

**SC-02: Plan and schedule** (P-01; FR-10–FR-21). Elif adds a goal, customizes a beginner template, and schedules Tuesday and Friday at 18:00 with 30-minute reminders. She moves Friday to 19:00 and is reminded at 18:30.

**SC-03: Log offline and review progress** (P-02; FR-16, FR-22–FR-35). Mert logs sets in his basement gym; they are saved on the device, survive a restart, and sync upstairs without duplicates. His dashboard updates after he corrects a typo.

**SC-04: Log from a note** (P-02; FR-36, FR-37, FR-42–FR-44). Mert converts a bench-press note into a draft, edits one set to 9 reps, and confirms. After a timeout he continues manually with his original note.

**SC-05: AI planning and explanation** (P-03; FR-37–FR-41). Zeynep edits a proposal based on her goals, level, and equipment, then accepts it with the disclaimer visible. She also views a read-only progress explanation.

**SC-06: Share and revoke** (P-04, P-03; FR-45–FR-49). Zeynep shares a summary with Burak after they connect. A third user is rejected, and Burak loses access when Zeynep revokes the share.

#### 3.2.3 User Stories Linked to the Project Plan

| ID | Scenario | WBS | User story | Requirements |
|---|---|---|---|---|
| US-01 | SC-01, SC-02 | WBS-1.1 | As a registered user, I want consistent navigation so that I can move between planning, logging, progress, friends, and profile. | FR-04, FR-06, NFR-07 |
| US-02 | SC-01 | WBS-1.2 | As a prospective or registered user, I want sign-up, sign-in, onboarding, profile, logout, and deletion screens so that I control my account and data. | FR-01, FR-02, FR-04–FR-09 |
| US-05 | SC-02 | WBS-2.1 | As a registered user, I want to manage my goals, experience, equipment, and preferences so that plans and reminders fit me. | FR-10–FR-12 |
| US-07 | SC-02 | WBS-3.2 | As a registered user, I want to browse exercises by muscle and open templates so that I can choose suitable exercises. | FR-13, FR-14 |
| US-09 | SC-02 | WBS-3.4 | As a registered user, I want to create and edit programs from templates or exercises so that I can repeat a structure. | FR-15–FR-17 |
| US-10 | SC-02 | WBS-4.1 | As a registered user, I want weekly and monthly calendars where I schedule, move, or cancel sessions and set reminders so that I can organize my week. | FR-18–FR-20 |
| US-13 | SC-03 | WBS-5.1 | As a registered user, I want to log, edit, and delete workouts so that my log stays accurate. | FR-22, FR-23 |
| US-15 | SC-01, SC-03 | WBS-6.1 | As a user with poor reception, I want drafts kept across restarts and a warning before logout deletes them so that I never lose work. | FR-07, FR-08, FR-24 |
| US-17 | SC-03 | WBS-6.3 | As a registered user, I want queued changes to sync in order, with retries and manual retry, so that my history catches up. | FR-25, FR-26, FR-28 |
| US-20 | SC-03 | WBS-7.3 | As a registered user, I want history, details, and a dashboard with charts so that I can see my progress. | FR-29, FR-34 |
| US-22 | SC-04 | WBS-8.2 | As a registered user, I want my workout note turned into a structured draft so that I can log quickly. | FR-36 |
| US-23 | SC-04 | WBS-8.3 | As a registered user, I want to watch, cancel, edit, or abandon an AI draft so that nothing is saved without my confirmation. | FR-37, FR-42–FR-44 |
| US-24 | SC-05 | WBS-8.4 | As a registered user, I want editable AI goal and program proposals and progress explanations so that I get help while staying in control. | FR-38–FR-41 |
| US-25 | SC-05 | WBS-8.5 | As a registered user, I want the disclaimer on AI programs and manual planning when AI is down so that I can plan safely. | FR-37, FR-40, FR-44 |
| US-27 | SC-06 | WBS-9.2 | As a registered user, I want to manage friends and share or revoke workout summaries so that I can train with a partner privately. | FR-45–FR-49 |

Product engineering activities support the stories above.

| IDs | WBS | Why no user story | Requirements |
|---|---|---|---|
| US-03, 04, 06, 08, 11, 12, 14, 16, 18, 19, 21, 26 | WBS-1.3, 1.4, 3.1, 3.3, 4.2, 4.3, 5.2, 6.2, 7.1, 7.2, 8.1, 9.1 | Backend, data, and configuration work behind the stories above. | FR-03, FR-13–FR-16, FR-18–FR-21, FR-27–FR-33, FR-45–FR-49, CON-01–CON-03, CON-06 |

### 3.3 Use Case Diagrams

Stick figures represent actors. Solid lines show participation. Dashed arrows show «include» and «extend» relationships.

#### 3.3.1 Whole-System Use Case Diagram

![Whole-system UML diagram with 18 product use cases](analysis_diagrams/overview.svg)

#### 3.3.2 Access and Account Lifecycle (T-01, T-06)

![UML diagram for access and account lifecycle](analysis_diagrams/access.svg)

First sign-in triggers onboarding. Choosing *Sync first* adds synchronization to logout.

#### 3.3.3 Planning and Scheduling (T-02–T-04)

![UML diagram for goals, programs, and scheduling](analysis_diagrams/planning.svg)

The push service participates in UC-09 when a reminder is due.

#### 3.3.4 Logging, Sync, and Progress (T-05–T-07)

![UML diagram for logging, offline synchronization, and progress](analysis_diagrams/workouts.svg)

Offline storage and synchronization extend workout logging when the backend is unreachable.

#### 3.3.5 AI Assistance (T-08)

![UML diagram for AI assistance](analysis_diagrams/ai.svg)

UC-14 includes saving a confirmed workout. UC-16 extends the dashboard when the user requests an explanation.

#### 3.3.6 Friends and Sharing (T-09)

![UML diagram for friends and private sharing](analysis_diagrams/sharing.svg)

UC-19 checks the recipient, connection, and share before returning the summary.

### 3.4 Use Cases

#### 3.4.1 Use Case Coverage Matrix

| Task | Requirements | Use cases | Scenarios |
|---|---|---|---|
| T-01 | FR-01–FR-09, CON-01 | UC-01–UC-05 | SC-01 |
| T-02 | FR-10–FR-12 | UC-06 | SC-02 |
| T-03 | FR-13–FR-17 | UC-07, UC-08 | SC-02 |
| T-04 | FR-18–FR-21, CON-02 | UC-09 | SC-02 |
| T-05 | FR-22, FR-23 | UC-11 | SC-03 |
| T-06 | FR-07, FR-08, FR-24–FR-28 | UC-04, UC-12 | SC-01, SC-03 |
| T-07 | FR-29–FR-35 | UC-13 | SC-03 |
| T-08 | FR-36–FR-44, CON-06 | UC-14–UC-16 | SC-04, SC-05 |
| T-09 | FR-45–FR-49 | UC-17–UC-19 | SC-06 |

In each flow, **A** means actor and **S** means system. UC-03–UC-09 and UC-11–UC-19 require a signed-in user unless a case specifies additional conditions.

#### 3.4.2 UC-01: Register or sign in

**Goal.** Establish an authenticated session.

**Actors.** UT-02, UT-01; supporting UT-06

**Traceability.** T-01; FR-01–FR-03, CON-01

**Precondition.** The app is installed and online; no session is active.

1. **A:** Selects *Continue with email* or *Continue with Google*.
2. **A:** Enters email and password, or completes the Google dialog.
3. **S:** Validates input and obtains an identity token from UT-06.
4. **S:** Verifies the token and opens onboarding (first sign-in) or the dashboard.

- **A1 — New email account (step 2):** A enters a new email; S creates the account and continues at step 4.
- **E1 — Invalid input (step 3):** Malformed, duplicate, or wrong credentials show a specific message; flow returns to step 2.
- **E2 — Token rejected (step 4):** S asks the user to sign in again; no session opens.

**Outcome.** A verified session exists; protected requests carry a valid token.

#### 3.4.3 UC-02: Complete onboarding

**Goal.** Record initial settings and the disclaimer acknowledgement.

**Actors.** UT-02

**Traceability.** T-01; FR-04, FR-05

**Precondition.** The account signed in for the first time.

1. **S:** Shows the onboarding form and medical disclaimer.
2. **A:** Enters display name and timezone, optionally level, equipment, and goals.
3. **A:** Acknowledges the disclaimer and selects *Finish*.
4. **S:** Saves the values and acknowledgement time and opens the dashboard.

- **A1 — Optional fields skipped (step 2):** Continues at step 3.
- **E1 — Required field missing or disclaimer unacknowledged (step 4):** S marks what is missing, keeps entries, returns to step 2.

**Outcome.** Profile stored; onboarding never shown again.

#### 3.4.4 UC-03: Edit profile

**Goal.** Keep profile details current.

**Actors.** UT-01

**Traceability.** T-01; FR-06

1. **A:** Opens Profile and selects *Edit*.
2. **S:** Shows display name, notes, and timezone.
3. **A:** Changes values and saves.
4. **S:** Validates, stores, and shows the updated profile.

- **A1 — Cancel (step 3):** No change; flow ends.
- **E1 — Invalid value (step 4):** S highlights it and returns to step 3.

**Outcome.** Changes persist after restart.

#### 3.4.5 UC-04: Log out

**Goal.** End the session with a chance to sync pending work.

**Actors.** UT-01

**Traceability.** T-01, T-06; FR-07, FR-08

1. **A:** Selects *Log out*.
2. **S:** Counts unsynchronized items; finding none, asks for confirmation.
3. **A:** Confirms.
4. **S:** Deletes local drafts, queue, and cache, then opens Account Access.

- **A1 — Pending items (step 2):** S shows the count with *Sync first* (online only), *Log out anyway*, *Cancel*. *Sync first* runs UC-12 then continues at step 4; *Log out anyway* continues at step 4.
- **A2 — Cancel (step 3 or A1):** Session and data unchanged.

**Outcome.** No local data remain for the user.

#### 3.4.6 UC-05: Delete account

**Goal.** Permanently erase the account and its data.

**Actors.** UT-01; supporting UT-06

**Traceability.** T-01; FR-09, NFR-03

**Precondition.** The user is signed in and online.

1. **A:** Selects *Delete account*.
2. **S:** Explains what will be deleted and asks for re-confirmation.
3. **A:** Re-confirms.
4. **S:** Deletes server records, connections, and shares, and the UT-06 identity.
5. **S:** Clears local data and opens Account Access.

- **A1 — Cancel (step 3):** Nothing changes.
- **E1 — Deletion fails (step 4):** S reports the error; the account stays intact and the user can retry.

**Outcome.** No records remain; former friends cannot open shares.

#### 3.4.7 UC-06: Manage goals and preferences

**Goal.** Keep goals, level, equipment, and preferences current.

**Actors.** UT-01

**Traceability.** T-02; FR-10–FR-12

1. **A:** Opens Profile.
2. **S:** Shows goals, level, equipment, and notification and privacy settings.
3. **A:** Adds, edits, or deletes a goal, or changes a setting.
4. **S:** Validates and saves the change.

- **A1 — AI suggestion (step 3):** A selects *Suggest with AI*; UC-15 runs and an accepted goal is saved at step 4.
- **E1 — Save fails (step 4):** S keeps the input and offers retry.

**Outcome.** Changes persist; disabled reminders stop dispatch.

#### 3.4.8 UC-07: Browse exercises and templates

**Goal.** Find suitable exercises or a starting template.

**Actors.** UT-01

**Traceability.** T-03; FR-13, FR-14

1. **A:** Opens the exercise catalogue.
2. **S:** Lists reviewed exercises.
3. **A:** Filters by primary muscle.
4. **S:** Shows exactly the matching exercises.

- **A1 — Templates (step 1):** A opens Templates; S lists them and opens one with its exercises and sets.
- **E1 — Load fails (step 2):** S shows an error with retry.

**Outcome.** No data change.

#### 3.4.9 UC-08: Create or edit program

**Goal.** Save a reusable training program.

**Actors.** UT-01

**Traceability.** T-03; FR-15–FR-17

1. **A:** Starts a new program or opens a saved one.
2. **A:** Adds exercises (UC-07) and sets, repetitions, and target load.
3. **A:** Selects *Save*.
4. **S:** Validates the values and stores a new immutable version.

- **A1 — From template (step 1):** S copies the template as an editable program.
- **A2 — AI proposal (step 1):** UC-15 fills the program; A reviews it at step 2.
- **E1 — Invalid values (step 4):** S marks non-positive repetitions or sets and negative loads; returns to step 2.

**Outcome.** A new version exists; earlier versions are unchanged.

#### 3.4.10 UC-09: Schedule, move, or cancel session

**Goal.** Plan training sessions with reminders.

**Actors.** UT-01; supporting UT-08

**Traceability.** T-04; FR-12, FR-17–FR-21, CON-02

1. **A:** Opens Plan in week or month view.
2. **S:** Shows sessions in the display timezone.
3. **A:** Adds a session with program, start time, and reminder lead time (default 30 min).
4. **S:** Stores the UTC start and schedules a reminder for the start minus the lead time.
5. **S:** At reminder time, checks that the session is still active, the start time matches the scheduled job, and reminders are enabled.
6. **S:** Sends the payload through UT-08 and records the dispatch outcome.

- **A1 — Move (step 3):** A changes the time; S stores it and reschedules the reminder.
- **A2 — Cancel (step 3):** A cancels the session; S removes its reminder.
- **A3 — Inactive session, stale reminder, or reminders disabled (step 5):** S skips dispatch.
- **E1 — Invalid time (step 4):** S explains the problem and returns to step 3.
- **E2 — Dispatch fails (step 6):** S records the failure and retains the session.

**Outcome.** Calendar changes persist. Only the current reminder for an active session with reminders enabled is dispatched.

#### 3.4.11 UC-11: Record, edit, or delete workout

**Goal.** Keep an accurate workout log.

**Actors.** UT-01

**Traceability.** T-05, T-07; FR-17, FR-22, FR-23, FR-35

1. **A:** Opens Workout, optionally choosing a saved program.
2. **S:** Shows the logger, prefilled from the program.
3. **A:** Enters exercises and sets (repetitions; kg except bodyweight).
4. **A:** Selects *Finish & save*.
5. **S:** Validates, saves, recalculates metrics, and shows the summary.

- **A1 — Edit or delete (step 1):** A opens a workout from history, changes or deletes it after confirmation; continues at step 5.
- **A2 — Offline (step 5):** UC-12 saves the workout on the device.
- **E1 — Invalid input (step 5):** S highlights fields without clearing them; returns to step 3.

**Outcome.** The change is stored or queued; metrics reflect accepted changes.

#### 3.4.12 UC-12: Save offline and synchronize

**Goal.** Never lose work when offline.

**Actors.** UT-01

**Traceability.** T-06; FR-24–FR-28

**Precondition.** A save in UC-11 cannot reach the server, or the user chooses *Sync first* online in UC-04.

1. **S:** Queues an offline change with a unique ID and shows *Saved on device*.
2. **S:** Detects restored connectivity.
3. **S:** Sends queued operations in creation order.
4. **S:** Marks acknowledged operations complete and updates the status.

- **A1 — Sync first (UC-04):** S starts at step 3 with the existing queue.
- **A2 — Duplicate replay (step 3):** The server returns its earlier acknowledgement; no record is duplicated.
- **E1 — Transient failure (step 3):** S retries five times with increasing delays, then shows *Sync failed* with *Retry now*; retries resume at the next connectivity change or start.

**Outcome.** Operations are applied at most once, in creation order. Failed operations remain queued.

#### 3.4.13 UC-13: View history and dashboard

**Goal.** Understand training progress.

**Actors.** UT-01

**Traceability.** T-07; FR-29–FR-34

1. **A:** Opens Progress and selects a period.
2. **S:** Shows session frequency, volume, sets per muscle, and PRs in at least two charts.
3. **A:** Opens History and selects a workout.
4. **S:** Shows its details.

- **A1 — Empty period (step 2):** S shows an empty state with guidance.
- **E1 — Retrieval fails (step 2):** S shows labelled cached history and an error with retry.

**Outcome.** No data change.

#### 3.4.14 UC-14: Convert note to workout draft

**Goal.** Log a workout from free text.

**Actors.** UT-01; supporting UT-07

**Traceability.** T-08; FR-36, FR-37, FR-42–FR-44

**Precondition.** The user is signed in; AI is within budget.

1. **A:** Types a workout note and submits it.
2. **S:** Shows progress with *Cancel*, sending minimized data to UT-07.
3. **S:** Validates the response and shows an editable draft beside the note.
4. **A:** Edits if needed and selects *Confirm & save*.
5. **S:** Saves the workout through UC-11.

- **A1 — Discard (step 4):** Nothing is saved.
- **A2 — Cancel (step 2):** The request stops; the note is kept.
- **E1 — Timeout (30 s), invalid output, quota, or outage (step 3):** S explains and opens manual entry with the note intact.

**Outcome.** Only a confirmed draft is stored.

#### 3.4.15 UC-15: Request goal or program proposal

**Goal.** Get an editable AI goal or program.

**Actors.** UT-01; supporting UT-07

**Traceability.** T-08; FR-37–FR-40, FR-42–FR-44

**Precondition.** Goals, level, and equipment are recorded.

1. **A:** Selects *Suggest with AI* (goal) or *Propose with AI* (program).
2. **S:** Sends only goals, level, and equipment, showing progress.
3. **S:** Validates and shows the editable proposal; programs include the disclaimer.
4. **A:** Edits and accepts.
5. **S:** Saves through UC-06 or UC-08.

- **A1 — Reject (step 4):** Nothing is saved.
- **E1 — AI failure (step 3):** As UC-14 E1; manual planning opens.

**Outcome.** Only an accepted proposal is stored.

#### 3.4.16 UC-16: Request progress explanation

**Goal.** Understand progress patterns.

**Actors.** UT-01; supporting UT-07

**Traceability.** T-08; FR-41–FR-44

**Precondition.** The dashboard shows computed metrics.

1. **A:** Selects *Explain my progress*.
2. **S:** Sends only the user's computed metrics and shows progress.
3. **S:** Validates and displays the explanation.

- **A1 — Cancel (step 2):** The request stops; charts remain.
- **E1 — AI failure (step 3):** S explains; charts remain usable.

**Outcome.** Nothing is stored; history is unchanged.

#### 3.4.17 UC-17: Manage friends

**Goal.** Create or end private training connections.

**Actors.** UT-01, UT-03

**Traceability.** T-09; FR-45, FR-46

**Precondition.** Both users are registered.

1. **A (UT-01):** Sends a friend request.
2. **S:** Shows it under the recipient's Requests.
3. **A (UT-03):** Accepts.
4. **S:** Creates the connection.

- **A1 — Reject (step 3):** No connection is created.
- **A2 — Remove (any time):** Either friend removes the connection; S ends all shares.
- **E1 — Unknown user (step 1):** S reports no match.

**Outcome.** Only accepted requests are connections.

#### 3.4.18 UC-18: Share or revoke summary

**Goal.** Share one workout privately.

**Actors.** UT-01

**Traceability.** T-09; FR-47, FR-48

**Precondition.** A completed workout and an active friend exist.

1. **A:** Selects *Share a completed workout*.
2. **S:** Lists completed workouts and connected friends only.
3. **A:** Chooses a workout and a friend.
4. **S:** Creates the share and lists it as *Active*.

- **A1 — Revoke (any time):** A selects *Revoke*; S ends access immediately.
- **E1 — Friendship ended (step 4):** S refuses the share.

**Outcome.** Only the chosen friend can view the summary.

#### 3.4.19 UC-19: View shared summary

**Goal.** See a friend's shared workout.

**Actors.** UT-03

**Traceability.** T-09; FR-49, NFR-01

**Precondition.** An active share exists for the viewer.

1. **A:** Opens *Shared with me*.
2. **S:** Lists active shares.
3. **A:** Opens one.
4. **S:** Checks friendship and share, then shows the summary.

- **E1 — Revoked, removed, or not the recipient (step 4):** S denies access; the owner's other records stay private.

**Outcome.** No data change.

---

## 4. User Interface Model

The nine Android portrait screens follow NFR-07. The signed-in navigation shows Progress, Plan, Workout, Friends, and Profile (US-01).

| Screen | Name | User stories | Plan components | Requirements / use cases |
|---|---|---|---|---|
| UI-01 | Account Access | US-02 | WBS-1.2, D-01 | FR-01–FR-03, UC-01 |
| UI-02 | Onboarding | US-02, US-05 | WBS-1.2, WBS-2.1 | FR-04, FR-05, FR-11, UC-02 |
| UI-03 | Profile and Settings | US-02, US-05, US-15 | WBS-1.2, WBS-2.1, WBS-6.1 | FR-06–FR-12, UC-03–UC-06 |
| UI-04 | Program Builder | US-07, US-09, US-24 | WBS-3.2, WBS-3.4, WBS-8.4 | FR-13–FR-17, FR-39, UC-07, UC-08, UC-15 |
| UI-05 | Plan (Calendar) | US-10 | WBS-4.1, D-03 | FR-17–FR-21, UC-09 |
| UI-06 | Workout Logger | US-13, US-15, US-17 | WBS-5.1, WBS-6.1, WBS-6.3, D-04 | FR-22–FR-26, UC-11, UC-12 |
| UI-07 | AI Draft Review | US-22, US-23 | WBS-8.2, WBS-8.3, D-05 | FR-36, FR-37, FR-42–FR-44, UC-14 |
| UI-08 | Progress Dashboard | US-20, US-24 | WBS-7.3, WBS-8.5, D-06 | FR-29–FR-34, FR-41, UC-13, UC-16 |
| UI-09 | Friends and Sharing | US-27 | WBS-9.2, D-07 | FR-45–FR-49, UC-17–UC-19 |

### 4.1 UI-01: Account Access

<img src="ui_mock/entry_screen.png" width="220" alt="Welcome screen"> <img src="ui_mock/create_account_screen.png" width="220" alt="Create-account options">

![Email sign-in with validation errors](ui_mock/ui01-email.png)

Shown at launch without a session; the email form shows validation and sign-in errors. Success opens UI-02 or UI-08.

### 4.2 UI-02: Onboarding

![Onboarding profile setup](ui_mock/ui02.png)

Collects required name and timezone, optional level, equipment, and goals, and the disclaimer acknowledgement; entries are kept on error.

### 4.3 UI-03: Profile and Settings

![Profile and settings with logout confirmation](ui_mock/ui03-profile.png)

Edits profile, goals (with *Suggest with AI*), equipment, reminders, and privacy. Logout with pending items shows the count and the three FR-07 options; deletion has its own re-confirmation.

### 4.4 UI-04: Program Builder

![Program builder with validation](ui_mock/ui04.png)

Builds a program from exercises, a template, or an AI proposal; invalid values are marked inline, and saving creates a new version.

### 4.5 UI-05: Plan (Calendar)

![Weekly calendar with selected session](ui_mock/ui05.png)

Week and month views in the display timezone. Selecting a session edits its program, time, and reminder lead time, or cancels it.

### 4.6 UI-06: Workout Logger

![Workout logger, offline state](ui_mock/ui06.png)

Logs a live or past workout; bodyweight exercises take repetitions only. The banner separates *Saved on device* from server acknowledgement and offers *Retry now*.

### 4.7 UI-07: AI Draft Review

![AI draft review](ui_mock/ui07.png)

Shows the original note beside the editable draft. Nothing is saved until *Confirm & save*; *Edit manually* opens UI-06 with the values.

### 4.8 UI-08: Progress Dashboard

![Progress dashboard](ui_mock/progress_screen.png)

The landing screen after sign-in. Shows frequency, volume, set counts, and PRs for the selected period, with two charts (FR-34). *Explain my progress* runs UC-16 while charts stay visible.

### 4.9 UI-09: Friends and Sharing

![Friends and sharing](ui_mock/ui09.png)

Handles requests, connections, and shares; each share shows its status and a *Revoke* action.

---

## 5. Flow Diagrams

### 5.1 General Data Model

ER relationship rows show multiplicity at both ends. Repeated names refer to the same entity.

![ER view for accounts, preferences, devices, and replay receipts](analysis_diagrams/er-accounts.svg)

![ER view for exercise catalogue, programs, and templates](analysis_diagrams/er-programs.svg)

![ER view for planned sessions, reminders, and workouts](analysis_diagrams/er-training.svg)

![ER view for friend connections and workout shares](analysis_diagrams/er-sharing.svg)

**Rules.** A profile is optional until onboarding. Sessions and workouts may reference one owned program version, which survives subsequent edits. Catalogue-linked sets drive metrics. Sync receipts return the prior result without replaying a write or delete. Sharing requires an accepted connection between distinct accounts. Reads also require an active share. Account deletion removes all dependent records. Drift/SQLite scopes drafts, queue, and history to the user. AI proposals remain transient.

### 5.2 Important Data Considerations

| Exchange | Format or mechanism | Reason | Validation |
|---|---|---|---|
| Android ↔ backend | Asynchronous REST, JSON over HTTPS, OpenAPI | Responsive UI; testable contract | Fields, references, ownership, ranges; TLS |
| Android/backend ↔ Firebase | ID tokens, App Check | Server derives identity from the token | Validity and expiry per request |
| Calendar ↔ API | UTC timestamps plus IANA timezone | Same instant on every device | TZ-1–TZ-4; timezone changes never rewrite UTC |
| Forms ↔ API | Catalogue and version IDs; kilograms | Forms, records, and metrics agree | Positive repetitions and sets; non-negative loads |
| Device queue ↔ backend | Ordered operations with client IDs | Offline use; safe replay | Creation order; five retries; last-write-wins |
| Backend ↔ AI provider | Adapter with structured JSON | Same boundary for provider and stub | Minimized input; schema, catalogue, and unit checks; 30 s timeout |
| Backend ↔ FCM | Device token and payload | Background reminders | Owner's token; current start and lead time |

### 5.3 Data Flow Diagrams

#### 5.3.1 Level 0

![Level 0 DFD showing the system and its five external entities](analysis_diagrams/dfd-context.svg)

#### 5.3.2 Level 1

Repeated nodes denote the same entity or store. E1 flows decompose Level 0's user exchanges. E2–E5 preserve the same flows.

![Level 1 DFD, processes 1.0 and 2.0](analysis_diagrams/dfd-access-planning.svg)

![Level 1 DFD, processes 3.0 through 5.0](analysis_diagrams/dfd-training.svg)

![Level 1 DFD, processes 6.0 and 7.0](analysis_diagrams/dfd-ai-sharing.svg)

Confirmed AI proposals return through E1 as ordinary goal, program, or workout saves.

#### 5.3.3 Level 2: Record and Synchronize (4.0)

![Level 2 DFD for recording and synchronization](analysis_diagrams/dfd-record-sync.svg)

4.3 validates ownership, units, and references. Duplicate operations receive their prior acknowledgement.

#### 5.3.4 Level 2: AI Assistance (6.0)

![Level 2 DFD for AI assistance](analysis_diagrams/dfd-ai.svg)

6.2 handles progress, cancellation, timeout (30 s), and quota. 6.3 validates schema, catalogue, units, and equipment.

---

## 6. Project Plan Traceability

T-10 covers WBS-10.1–10.4, T-11 covers WBS-11.1–11.10, and T-12 covers WBS-12.1–12.9.

| ID | Task | Deliverable | Project activity | Verification |
|---|---|---|---|---|
| CON-07 | T-10 | D-08, D-09 | The pilot runs in Docker Compose; CI builds and tests both codebases; the release tag reproducibly yields the APK and source archive. | Clean rebuild produces the artefacts. |
| CON-08 | T-10 | D-08 | A documented PostgreSQL backup and restore procedure exists. | Isolated restore within 60 minutes, checked against row counts and sample records. |
| PR-01 | T-11 | D-01–D-09 | Produce test evidence for all mandatory workflows, including negative and failure paths. | Evidence names commit, environment, and outcomes. |
| PR-02 | T-11 | D-01–D-09 | Measure NFR-05 and NFR-07 targets and record release scans. | Measurements in the Test Report. |
| PR-03 | T-11 | D-01–D-10 | Release requires met acceptance criteria, passing end-to-end scenarios, no open severity-1 or -2 defects, and no unreviewed critical scan findings. | Completed release checklist. |
| PR-04 | T-12 | D-10 | Produce the four course reports, user and administrator guides, and an AI-use record. | A second member reproduces setup from the guide. |
| PR-05 | T-12 | D-10 | Demonstrate the pilot from a seed dataset with a recorded fallback. | Demo covers plan–log–progress, an AI draft, and sharing. |
| PR-06 | T-12 | D-10 | Deliver the final presentation. | Outcome recorded. |
