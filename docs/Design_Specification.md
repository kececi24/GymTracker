# Software Engineering — Design Specification

## Cover Page

| Field | Details |
|---|---|
| **Course** | BLG 411E Software Engineering |
| **Report name** | Design Specification |
| **Project title** | GymTracker: AI-assisted Fitness Planning and Tracking |
| **Group name / number** | CSHA |
| **Group members** | Ahmet Abalı (150240052), Can Sei Keçeci (150240007), Hamza Çevikbaş (150240025), Selim Efe Aytemur (150230070) |
| **Instructor** | Prof. Dr. Tolga Ovatman and Assoc. Prof. Dr. Ayşe Tosun |
| **Report date** | 17 December 2026 |
| **Document version** | 1.0 |

## Change Log

| Version | Date | Author(s) | Sections | Change | Description |
|---|---|---|---|---|---|
| 1.0 | 2026-12-17 | CSHA | All | Added | Documented the pilot architecture, component interfaces, use-case sequences, and synchronization data flows. |

## 1. Introduction

GymTracker is an Android application for planning training, recording workouts, reviewing progress, and sharing selected workout summaries with friends. The design also supports local workout drafts and AI-assisted planning and logging. A proposal remains editable until the user confirms it through the ordinary save workflow.

This report fulfils D-10 and WBS-12.3 of the [Project Plan](Project_Plan.md). It covers the pilot requirements T-01–T-09 and the deployment decisions in T-10. The design traces to the [Requirements Specification](https://github.com/kececi24/GymTracker/blob/0ca13c2/docs/Requirements_Specification.md) and [Requirements Analysis](Requirements_Analysis.md). The [API reference](https://github.com/kececi24/GymTracker/blob/93b4430/docs/API_Reference.md) describes request bodies and response codes.

## 2. System Architecture

### 2.1 System Architecture Diagram

```mermaid
flowchart LR
    U[Android user]
    subgraph GT[GymTracker]
        UI[Flutter application]
        Local[(On-device Drift / SQLite)]
        API[ASP.NET Core API]
        Tick[Hosted reminder worker]
        PG[(PostgreSQL)]
    end
    Auth[Firebase Authentication / Google Sign-In]
    Check[Firebase App Check]
    Push[Firebase Cloud Messaging]
    AI[Google Gemini]
    U <--> UI
    UI <-->|Drafts and queued writes| Local
    UI <-->|HTTPS JSON and bearer token| API
    UI <-->|Sign-in and identity tokens| Auth
    UI <-->|Application attestation| Check
    API -->|Token verification and identity deletion| Auth
    API -->|Attestation verification| Check
    API <-->|Entity Framework Core queries and transactions| PG
    Tick <-->|Due sessions and dispatch state| PG
    Tick -->|Reminder payload| Push
    Push -->|Device notification| UI
    API <-->|Minimised input and structured result| AI
```

The Flutter application keeps screen state and presents loading, validation, and retry feedback. Drift persists drafts and pending workout writes in a local SQLite database. The client sends the user's Firebase ID token to the API with private requests. The server verifies the token and checks ownership against its authenticated user identifier (UID). App Check attests to the application instance. Firebase Cloud Messaging (FCM) delivers reminder payloads to registered devices. The API uses the Gemini adapter for structured suggestions and progress explanations.

Entity Framework Core (EF Core) maps the server schema to PostgreSQL through Npgsql. The API and the reminder worker share the same backend host and database. Docker Compose starts the API and a PostgreSQL 17 service with a persistent volume. The mobile application receives the deployment base URL at build time. The emulator can use the local debug endpoint. Traffic outside local development uses HTTPS. AI and FCM credentials remain in server configuration.

### 2.2 Component (Package) Diagram

```mermaid
flowchart TB
    App["CMP-01 Android shell and transport"]
    subgraph Features[Feature components]
        IAM["CMP-02 Identity and account"]
        Goals["CMP-03 Goals and preferences"]
        Cat["CMP-04 Catalogue and programs"]
        Plan["CMP-05 Scheduling and reminders"]
        Work["CMP-06 Workout records"]
        Sync["CMP-07 Offline synchronization"]
        Prog["CMP-08 History and progress"]
        AI["CMP-09 AI assistance"]
        Share["CMP-10 Friends and private sharing"]
    end
    Data["CMP-11 Server persistence"]
    App --> IAM & Goals & Cat & Plan & Work & Prog & AI & Share
    App --> Sync
    Work <--> Sync
    Plan --> Cat
    Work --> Cat
    Prog --> Work
    AI --> Goals & Cat & Prog
    Share --> Work
    IAM & Goals & Cat & Plan & Work & Prog & AI & Share --> Data
```

Each feature component groups Flutter entry points and API handlers for a particular responsibility. The arrows show dependencies between these groups. Requests between the client and server pass through the HTTP boundary in §2.1. In particular, the AI handler reads application data and returns a proposal. Confirmation submits a new request to the component that owns the write.

| Component | Responsibility and principal output | Project Plan |
|---|---|---|
| CMP-01 Android shell and transport | Route screens and provide the shared Dio HTTP client. | T-01, WBS-1.1–1.2, D-01 |
| CMP-02 Identity and account | Establish sessions, store profiles, clear session data, and coordinate account deletion. | T-01, WBS-1.2–1.4, D-01, D-08 |
| CMP-03 Goals and preferences | Read and write owned goals, equipment, experience, and preferences. | T-02, WBS-2.1, D-01 |
| CMP-04 Catalogue and programs | Return catalogue entries and templates. Save immutable versions of owned programs. | T-03, WBS-3.1–3.4, D-02 |
| CMP-05 Scheduling and reminders | Store session changes and dispatch due reminders. | T-04, WBS-4.1–4.3, D-03 |
| CMP-06 Workout records | Validate sets and references. Return or change owned records. | T-05, WBS-5.1–5.2, D-04 |
| CMP-07 Offline synchronization | Store local drafts, replay queued writes, and expose synchronization status. | T-06, WBS-6.1–6.3, D-04 |
| CMP-08 History and progress | Return workout history and compute metrics for the dashboard. | T-07, WBS-7.1–7.3, D-06 |
| CMP-09 AI assistance | Return validated previews, suggestions, and explanations through a bounded provider adapter. | T-08, WBS-8.1–8.5, D-05 |
| CMP-10 Friends and private sharing | Maintain relationships and enforce access to individual shared summaries. | T-09, WBS-9.1–9.2, D-07 |
| CMP-11 Server persistence | Map entities and constraints, apply schema migrations, and support transactional writes. | T-10, WBS-10.1–10.2, D-08, D-09 |

### 2.3 Architectural Decisions and Constraints

**Identity and privacy.** A route UID or record identifier identifies the requested resource. The authenticated principal identifies the caller. Handlers compare the two where access depends on ownership. A shared-summary read additionally checks the recipient, current friendship, and revocation status. The deletion workflow uses a tombstone and a pending identity-deletion record to support reconciliation across PostgreSQL and Firebase. After an isolated restore, deletions made since the backup must be reapplied before reopening the service. The seeded backup rehearsal establishes schema and sample-record recovery. See the [deletion checklist](https://github.com/kececi24/GymTracker/blob/93b4430/docs/Account_Deletion_And_Release_Checklist.md) and [restore rehearsal](https://github.com/kececi24/GymTracker/blob/93b4430/docs/evidence/WBS-10.2-backup-restore.md).

**Record consistency.** Saved workouts and sessions refer to a program version. A program edit creates another version so earlier records retain their original exercise prescription. Workout sets store repetitions and optional external load in kilograms. Progress reads committed sets, so a later query reflects a successful edit or deletion. For queued workout creates and updates, the server stores an operation receipt scoped to the authenticated owner and operation ID. A repeated request with the same payload returns its earlier result. Reusing the ID with a different payload produces a conflict. The queue carries POST and PUT requests. Workout deletion uses its own resource endpoint.

**External services.** The [provider decision record](https://github.com/kececi24/GymTracker/blob/93b4430/docs/AI_Provider_Feasibility.md) selects `gemini-2.5-flash` and records a pilot cap of USD 5 and 200 requests per configured period. The adapter checks quota before calling the provider and applies the 30-second request bound. The feature validates structured replies against the applicable schema and catalogue. Provider policy and account configuration determine retention. User identifiers stay out of the structured provider payloads for the flows documented here. The stub supports local verification. FCM is an external delivery dependency. A dispatch result records the server's attempt and controlled-device testing establishes receipt.

**Deployment and verification.** Version-controlled migrations define the server schema. Docker Compose and GitHub Actions support repeatable builds, PostgreSQL-backed tests, and release scans (WBS-10.1–10.4). `GET /health` checks API liveness. `GET /openapi/v1.json` exposes the generated contract. The pilot runs a single reminder worker. Its 30-second polling interval places dispatch on a server tick at or after the due time. NFR-05 and NFR-07 define the latency and accessibility acceptance thresholds.

## 3. Low Level Design

### 3.1 Class Diagrams

The diagrams show selected fields and operations. Signatures omit framework and cancellation parameters where the omission leaves the interface clear. Private endpoint handlers are marked with `-`. Public attributes and operations are marked with `+`.

#### 3.1.1 CMP-01 Android shell and transport

```mermaid
classDiagram
AppShell ..> Dio
AppShell ..> AuthRepository
class AppShell
class Dio {
  +get(path) Future
  +post(path, data) Future
  +close()
}
class AuthRepository {
  <<interface>>
  +authStateChanges() Stream
}
```

The signed-in shell presents feature screens. Riverpod provides the shared Dio instance and disposes it with its provider. Feature repositories attach the session token to their requests.

#### 3.1.2 CMP-02 Identity and account

```mermaid
classDiagram
FirebaseAuthRepository ..|> AuthRepository
OnboardingController ..> ProfileRepository
AuthController ..> AuthRepository
AuthController ..> ProfileRepository
ProfileRepository ..> IdentityAndProfileEndpoints
ProfileRepository ..> AccountDeletionEndpoints
AccountDeletionEndpoints ..> AccountDeletionService
FirebaseAuthenticationHandler ..> FirebaseTokenVerifier
class AuthRepository {
  <<interface>>
  +signInWithGoogle() Future~AuthUser~
  +signOut() Future
}
class FirebaseAuthRepository
class OnboardingController
class AuthController {
  +signOut() Future~bool~
  +deleteAccount(password) Future~AccountDeletionResult~
}
class ProfileRepository {
  +load() Future
  +save(profile) Future
  +deleteAccount(parameters) Future~AccountDeletionReceipt~
}
class IdentityAndProfileEndpoints {
  -EstablishSessionAsync(principal) Task
  -CompleteOnboardingAsync(uid, request) Task
}
class AccountDeletionEndpoints
class AccountDeletionService {
  +DeleteSelfAsync(principal, uid, requestChannel, token) Task~AccountDeletionOutcome~
}
class FirebaseAuthenticationHandler
class FirebaseTokenVerifier
```

The identity adapter manages Firebase sign-in. The API authenticates the bearer token independently. The deletion service coordinates application erasure and provider deletion.

#### 3.1.3 CMP-03 Goals and preferences

```mermaid
classDiagram
GoalsPreferencesRepository ..> GoalsAndPreferencesEndpoints
GoalsAndPreferencesEndpoints ..> UserGoal
UserAccount "1" -- "0..*" UserGoal
class GoalsPreferencesRepository
class GoalsAndPreferencesEndpoints {
  -UpdatePreferencesAsync(uid, request) Task
  -CreateGoalAsync(uid, request) Task
}
class UserAccount {
  +string FirebaseUid
  +string AvailableEquipment
  +bool WorkoutRemindersEnabled
}
class UserGoal {
  +Guid Id
  +string OwnerUid
  +string Title
  +bool IsActive
}
```

An account owns its manual goals and stores its preferences. The handlers validate data and reject a path UID that differs from the caller.

#### 3.1.4 CMP-04 Catalogue and programs

```mermaid
classDiagram
WorkoutRepository ..> ProgramEndpoints
ProgramEndpoints ..> ProgramTemplateReader
ProgramEndpoints ..> TrainingProgram
ProgramTemplateReader ..> IMemoryCache
ProgramTemplateReader ..> ProgramTemplateCacheOptions
ProgramTemplateReader ..> GymTrackerDbContext
GymTrackerDbContext ..> ProgramTemplate
TrainingProgram "1" *-- "1..*" ProgramVersion
ProgramVersion "1" *-- "1..*" ProgramVersionExercise
Exercise "1" -- "0..*" ProgramVersionExercise
ProgramTemplate "1" *-- "1..*" ProgramTemplateExercise
Exercise "1" -- "0..*" ProgramTemplateExercise
class WorkoutRepository {
  +exercises() Future
  +templates() Future
  +saveProgram(payload, id) Future
}
class ProgramEndpoints {
  -ListExercisesAsync(filter) Task
  -ListTemplatesAsync(reader) Task
  -GetTemplateByIdAsync(templateId, reader) Task
  -UpdateProgramAsync(programId, request) Task
}
class ProgramTemplateReader {
  -TimeSpan ttl
  -SemaphoreSlim refreshLock
  +ReadAsync(cancellationToken) Task
}
class IMemoryCache {
  <<interface>>
}
class ProgramTemplateCacheOptions {
  +int TtlSeconds
}
class GymTrackerDbContext
class TrainingProgram {
  +Guid CurrentVersionId
  +string OwnerUid
}
class ProgramVersion {
  +Guid Id
  +int VersionNumber
}
class ProgramVersionExercise {
  +int TargetSets
  +int TargetReps
}
class Exercise {
  +string Id
  +string PrimaryMuscleGroup
}
class ProgramTemplate
class ProgramTemplateExercise
```

An exercise can appear in many template and version entries. Saving an edit appends a snapshot and updates the program's current version pointer.

The list and detail endpoints for predefined program templates share one in-memory snapshot per API instance. `ProgramTemplateReader` loads the template data and its shared catalogue exercises from PostgreSQL. The snapshot expires 600 seconds after loading by default. A positive value for `ProgramTemplateCache__TtlSeconds` overrides that interval. The reader serializes refreshes and checks the cache again after acquiring the lock so concurrent requests can reuse a snapshot loaded by an earlier request.

#### 3.1.5 CMP-05 Scheduling and reminders

```mermaid
classDiagram
PlanRepository ..> SchedulingEndpoints
SchedulingEndpoints ..> ScheduledSession
FcmReminderService ..> ScheduledSession
FcmReminderService ..> DeviceToken
class PlanRepository {
  +sessions(from, to) Future
  +cancel(id) Future
}
class SchedulingEndpoints {
  -CreateAsync(request) Task
  -MoveAsync(sessionId, request) Task
  -CancelAsync(sessionId) Task
}
class FcmReminderService {
  +DispatchAsync(token) Task
}
class ScheduledSession {
  +DateTimeOffset StartAtUtc
  +string DisplayTimezone
  +int ReminderLeadMinutes
  +DateTimeOffset? ReminderSentAtUtc
}
class DeviceToken
```

The API applies session changes. The worker checks the scheduled state and notification preferences before using the account's device registrations.

#### 3.1.6 CMP-06 Workout records

```mermaid
classDiagram
WorkoutRepository ..> WorkoutEndpoints
WorkoutEndpoints ..> WorkoutRecord
WorkoutRecord "1" *-- "1..*" WorkoutSet
ProgramVersion "0..1" -- "0..*" WorkoutRecord
class WorkoutRepository {
  +finish(parameters) Future
  +workout(id) Future
  +deleteWorkout(id) Future
}
class WorkoutEndpoints {
  -CreateAsync(request) Task
  -UpdateAsync(workoutId, request) Task
  -DeleteAsync(workoutId) Task
}
class WorkoutRecord {
  +Guid Id
  +string OwnerUid
  +DateTimeOffset PerformedAtUtc
}
class WorkoutSet {
  +string ExerciseId
  +int Repetitions
  +decimal? LoadKg
}
class ProgramVersion
```

A workout contains ordered sets and may reference a program version. External load is optional. The server validates the changes before touching persisted sets.

#### 3.1.7 CMP-07 Offline synchronization

```mermaid
classDiagram
WorkoutSyncService ..> ConnectivityMonitor
WorkoutSyncService --> LocalWorkoutRepository
WorkoutSyncService ..> WorkoutEndpoints
LocalWorkoutRepository --> WorkoutDatabase
LocalWorkoutRepository ..> LocalWorkoutDraft
LocalWorkoutRepository ..> QueuedWorkoutOperation
class WorkoutSyncService {
  +setActiveUser(uid) Future
  +sync(ownerUid, manual) Future~SyncRunResult~
}
class ConnectivityMonitor {
  <<interface>>
  +isOnline() Future~bool~
}
class LocalWorkoutRepository {
  +pendingWritesFor(ownerUid) Future
  +clearAccountData(ownerUid) Future
}
class WorkoutDatabase
class LocalWorkoutDraft
class QueuedWorkoutOperation {
  +String operationId
  +int attemptCount
}
class WorkoutEndpoints
```

The local repository scopes storage queries to an owner. The synchronization service sends writes in order, records failures, and removes acknowledged operations.

#### 3.1.8 CMP-08 History and progress

```mermaid
classDiagram
ProgressRepository ..> ProgressEndpoints
ProgressRepository ..> ProgressData
ProgressEndpoints ..> WorkoutRecord
ProgressData ..> WorkoutHistory
class ProgressRepository {
  +load(weeks) Future~ProgressData~
  +homeSummary() Future~HomeSummaryData~
  +insight(cancelToken) Future~String~
}
class ProgressEndpoints {
  -GetProgressAsync(weeks) Task
  -GetHomeSummaryAsync(principal) Task
}
class ProgressData
class WorkoutHistory
class WorkoutRecord
```

Progress responses contain aggregate metrics and history for the requested period. The dashboard renders these values. The server reads committed workout records to compute them.

#### 3.1.9 CMP-09 AI assistance

```mermaid
classDiagram
AiAdapterEndpoints ..> IAiProviderAdapter
GeminiAiProviderAdapter ..|> IAiProviderAdapter
StubAiProviderAdapter ..|> IAiProviderAdapter
GeminiAiProviderAdapter ..> AiBudgetTracker
StubAiProviderAdapter ..> AiBudgetTracker
class AiAdapterEndpoints {
  -GenerateWorkoutDraftPreviewAsync(request) Task
  -GenerateGoalSuggestionAsync(request) Task
  -GenerateProgramProposalAsync(request) Task
  -GenerateProgressInsightAsync(request) Task
}
class IAiProviderAdapter {
  <<interface>>
  +GenerateStructuredAsync(request, validator, token) Task
}
class GeminiAiProviderAdapter
class StubAiProviderAdapter
class AiBudgetTracker {
  +TryReserveRequest(options, denialMessage) bool
}
```

Both adapters expose the same typed generation boundary. The quota tracker reserves provider usage. The endpoint supplies the operation-specific domain validator.

#### 3.1.10 CMP-10 Friends and private sharing

```mermaid
classDiagram
FriendSharingRepository ..> FriendEndpoints
FriendSharingRepository ..> WorkoutShareEndpoints
FriendEndpoints ..> FriendConnection
WorkoutShareEndpoints ..> WorkoutShare
FriendConnection "1" -- "0..*" WorkoutShare
WorkoutRecord "1" -- "0..*" WorkoutShare
class FriendSharingRepository {
  +respond(id, accept) Future
  +shareWorkout(workoutId, recipientUid) Future
  +receivedWorkout(shareId) Future~SharedWorkout~
}
class FriendEndpoints {
  -RespondAsync(connectionId, request) Task
}
class WorkoutShareEndpoints {
  -RevokeAsync(workoutId, shareId) Task
  -GetReceivedAsync(shareId) Task
}
class FriendConnection {
  +Guid Id
  +FriendConnectionStatus Status
}
class WorkoutShare {
  +Guid WorkoutId
  +Guid FriendConnectionId
  +string RecipientUid
}
class WorkoutRecord
```

Each share connects a workout to a recipient through an accepted friendship. The recipient read path checks all three records before constructing the summary.

#### 3.1.11 CMP-11 Server persistence

```mermaid
classDiagram
GymTrackerDbContext --|> DbContext
GymTrackerDbContext ..> UserAccount
GymTrackerDbContext ..> WorkoutRecord
GymTrackerDbContext ..> WorkoutSyncOperation
GymTrackerDbContext ..> ScheduledSession
GymTrackerDbContext ..> WorkoutShare
class DbContext {
  +SaveChangesAsync(token) Task~int~
}
class GymTrackerDbContext {
  +DbSet UserAccounts
  +DbSet WorkoutRecords
  +DbSet WorkoutSyncOperations
  #OnModelCreating(modelBuilder)
}
class UserAccount
class WorkoutRecord
class WorkoutSyncOperation
class ScheduledSession
class WorkoutShare
```

The context exposes entity sets and applies EF Core mappings. The migrations define foreign keys, indexes, and uniqueness constraints. Write handlers choose where a group of changes needs a single transaction.

### 3.2 Sequence or Collaboration Diagrams

The sequences follow the specification's use case names. The analysis places reminder dispatch inside UC-09. The design retains UC-10 as the corresponding background interaction for specification traceability. CMP-01 supplies Android presentation and HTTP transport for user-initiated cases. CMP-11 denotes server persistence where a sequence queries or modifies system records.

#### 3.2.1 Use Case Design Coverage Matrix

| Use case | Name | Requirements | Components | Section |
|---|---|---|---|---|
| UC-01 | Register an account or sign in | FR-01–FR-03 | CMP-01, CMP-02, CMP-11 | 3.2.2 |
| UC-02 | Complete first-time user onboarding | FR-04, FR-05 | CMP-01, CMP-02, CMP-11 | 3.2.3 |
| UC-03 | View and edit user profile | FR-03, FR-06 | CMP-01, CMP-02, CMP-11 | 3.2.4 |
| UC-04 | Log out and clear user-scoped local data | FR-07, FR-08, FR-24–FR-26 | CMP-01, CMP-02, CMP-07 | 3.2.5 |
| UC-05 | Permanently delete user account and personal data | FR-03, FR-09 | CMP-01, CMP-02, CMP-07, CMP-11 | 3.2.6 |
| UC-06 | Manage fitness goals, equipment, and preferences | FR-10–FR-12 | CMP-01, CMP-03, CMP-11 | 3.2.7 |
| UC-07 | Browse exercise catalogue and predefined program templates | FR-13, FR-14 | CMP-01, CMP-04, CMP-11 | 3.2.8 |
| UC-08 | Create or edit a reusable training program | FR-15–FR-17 | CMP-01, CMP-04, CMP-11 | 3.2.9 |
| UC-09 | Schedule, reschedule, or cancel a planned training session | FR-17–FR-21 | CMP-01, CMP-04, CMP-05, CMP-11 | 3.2.10 |
| UC-10 | Dispatch scheduled workout push reminder | FR-12, FR-20, FR-21 | CMP-05, CMP-11 | 3.2.11 |
| UC-11 | Record, edit, or delete a workout log | FR-17, FR-22, FR-23, FR-35 | CMP-01, CMP-04, CMP-06, CMP-07, CMP-08, CMP-11 | 3.2.12 |
| UC-12 | Save workout draft offline and synchronize queued operations | FR-24–FR-28 | CMP-01, CMP-06, CMP-07, CMP-11 | 3.2.13 |
| UC-13 | Browse workout history and inspect progress dashboard | FR-29–FR-35 | CMP-01, CMP-06, CMP-08, CMP-11 | 3.2.14 |
| UC-14 | Convert a natural-language workout description into an editable draft | FR-36, FR-37, FR-42–FR-44 | CMP-01, CMP-06, CMP-07, CMP-09, CMP-11 | 3.2.15 |
| UC-15 | Request and review an AI goal or training program proposal | FR-37–FR-40, FR-42–FR-44 | CMP-01, CMP-03, CMP-04, CMP-09, CMP-11 | 3.2.16 |
| UC-16 | Request an AI explanation of computed progress patterns | FR-41–FR-44 | CMP-01, CMP-08, CMP-09, CMP-11 | 3.2.17 |
| UC-17 | Send, accept, reject, or remove a friend connection | FR-45, FR-46 | CMP-01, CMP-10, CMP-11 | 3.2.18 |
| UC-18 | Share a completed-workout summary with a friend or revoke access | FR-47–FR-49 | CMP-01, CMP-06, CMP-10, CMP-11 | 3.2.19 |
| UC-19 | View a workout summary shared by a connected friend | FR-47–FR-49 | CMP-01, CMP-06, CMP-10, CMP-11 | 3.2.20 |

#### 3.2.2 UC-01 Register an account or sign in

**Traceability.** T-01 · WBS-1.2–1.4. UT-01, UT-02, UT-06.

**Precondition.** The application is online and the caller has no active session. **Outcome.** The API accepts the Firebase identity and the app opens onboarding or the signed-in shell.

```mermaid
sequenceDiagram
actor U as User
participant R as FirebaseAuthRepository
participant F as Firebase Authentication
participant A as IdentityAndProfileEndpoints
participant D as GymTrackerDbContext
U->>R: registerWithEmail or signInWithEmail or signInWithGoogle
R->>F: Create account or sign in
F-->>R: Firebase identity
R-->>U: Auth state and email verification step if required
U->>A: POST /api/auth/session with ID token
A->>D: EstablishSessionAsync loads account state
A-->>U: Profile and onboarding status
```

The application obtains the ID token after sign-in and passes it through API authentication. Invalid credentials, a cancelled Google dialog, or a rejected token leave the user at account access.

#### 3.2.3 UC-02 Complete first-time user onboarding

**Traceability.** T-01 · WBS-1.2–1.3. UT-02.

**Precondition.** A verified session exists and onboarding is incomplete. **Outcome.** Server profile marks onboarding complete.

```mermaid
sequenceDiagram
actor U as Prospective user
participant O as OnboardingController
participant R as ProfileRepository
participant A as IdentityAndProfileEndpoints
participant D as GymTrackerDbContext
U->>O: Complete profile steps and submit
O->>R: completeOnboarding(profile)
R->>A: PUT /api/users/{uid}/onboarding
A->>D: CompleteOnboardingAsync saves profile and completion status
A-->>O: Updated profile
O-->>U: Open signed-in shell
```

The client can retain a local onboarding draft and validation failures keep the form open. FR-05 specifies acknowledgement of the medical-advice disclaimer before onboarding is complete.

#### 3.2.4 UC-03 View and edit user profile

**Traceability.** T-01 · WBS-1.2–1.3. UT-01.

**Precondition.** A signed-in user owns the requested profile. **Outcome.** The saved profile is returned to its owner.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as ProfileRepository
participant A as IdentityAndProfileEndpoints
participant D as GymTrackerDbContext
U->>R: load()
R->>A: GET /api/users/{uid}/profile
A->>D: GetProfileAsync queries owner profile
A-->>U: Profile fields
U->>R: save(profile)
R->>A: PUT /api/users/{uid}/profile
A->>D: UpdateProfileAsync validates and commits fields
A-->>U: Updated profile
```

The server rejects another user's UID before performing a write. Invalid input returns field feedback and preserves the stored profile.

#### 3.2.5 UC-04 Log out and clear user-scoped local data

**Traceability.** T-01, T-06 · WBS-1.2, WBS-6.1, WBS-6.3. UT-01.

**Precondition.** A local session is active. **Outcome.** Sign-out clears the user's local workout data and onboarding draft, then ends the session.

```mermaid
sequenceDiagram
actor U as Registered user
participant A as AuthController
participant S as WorkoutSyncService
participant P as DevicePushService
participant L as LocalWorkoutRepository
participant F as FirebaseAuthRepository
U->>A: Confirm sign-out
A->>S: setActiveUser(null)
A->>P: unregisterOnSignOut()
A->>L: clearAccountData(uid)
A->>F: signOut()
A-->>U: Return to account access or show sign-out error
```

FR-07 specifies a prompt before `AuthController.signOut()` when local items are pending. The prompt shows the count and offers *Sync first* when online, *Log out anyway*, and *Cancel*. If synchronization fails, the user can choose whether to discard the remaining items.

#### 3.2.6 UC-05 Permanently delete user account and personal data

**Traceability.** T-01 · WBS-1.2–1.3. UT-01, UT-06.

**Precondition.** The account owner is online and can reauthenticate. **Outcome.** Live application data is erased and the client clears the local session.

```mermaid
sequenceDiagram
actor U as Account owner
participant R as ProfileRepository
participant A as AccountDeletionEndpoints
participant S as AccountDeletionService
participant D as GymTrackerDbContext
participant F as Firebase Authentication
U->>R: Reauthenticate and confirm deletion
R->>A: DELETE /api/users/{uid} with fresh ID token
A->>S: DeleteSelfAsync(principal, uid)
S->>D: Erase account data and record deletion state
S->>F: Delete Firebase identity
alt Provider unavailable
    S->>D: Keep pending identity deletion for reconciliation
end
S-->>R: Deletion outcome
R-->>U: Show receipt and return to account access
```

The backend checks ownership and recent reauthentication before erasure. A tombstone guards session setup against a replayed token during its configured lifetime. The maintenance service retries a pending identity deletion.

#### 3.2.7 UC-06 Manage fitness goals, equipment, and preferences

**Traceability.** T-02 · WBS-2.1. UT-01.

**Precondition.** The user is signed in. **Outcome.** Owned goals or preferences reflect the accepted change.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as GoalsPreferencesRepository
participant A as GoalsAndPreferencesEndpoints
participant D as GymTrackerDbContext
U->>R: View or edit goals and preferences
R->>A: GET /api/users/{uid}/goals or /preferences
A->>D: ListGoalsAsync or GetPreferencesAsync
A-->>U: Current values
U->>R: Confirm changes
R->>A: POST, PUT, or DELETE goal or PUT preferences
A->>D: Validate and apply owner-scoped change
A-->>U: Saved values or deletion acknowledgement
```

The preference record supplies equipment and experience for proposal generation and a notification setting for the reminder worker. Invalid fields stay in the form for correction.

#### 3.2.8 UC-07 Browse exercise catalogue and predefined program templates

**Traceability.** T-03 · WBS-3.1–3.2. UT-01.

**Precondition.** The user has an authenticated session. **Outcome.** Catalogue or template content is displayed.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as WorkoutRepository
participant A as ProgramEndpoints
participant T as ProgramTemplateReader
participant C as IMemoryCache
participant D as GymTrackerDbContext
U->>R: Open catalogue or templates
alt Catalogue
    R->>A: GET /api/exercises with optional filter
    A->>D: ListExercisesAsync queries matching exercises
    D-->>A: Matching exercises
else Templates
    R->>A: GET /api/program-templates or /api/program-templates/{id}
    A->>T: ReadAsync()
    T->>C: Look up the template snapshot
    alt Cache hit
        C-->>T: Cached snapshot
    else Cache miss or expiry
        T->>T: Acquire refresh lock and check cache again
        opt Snapshot is still missing
            T->>D: Load predefined templates with shared exercises
            D-->>T: Template data
            T->>C: Store the snapshot with absolute expiry
        end
        T->>T: Release refresh lock
    end
    T-->>A: Template snapshot
    A->>A: Return the list or select the requested template
end
A-->>R: Response
R-->>U: Display results or an error
```

Catalogue filters apply to the exercise query. Template detail requests look up the requested ID in the same snapshot that supplies the list. An unknown or invalid template ID returns HTTP 404.

#### 3.2.9 UC-08 Create or edit a reusable training program

**Traceability.** T-03 · WBS-3.3–3.4. UT-01.

**Precondition.** An authenticated user has an editable program draft. **Outcome.** The program points to a new immutable version.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as WorkoutRepository
participant A as ProgramEndpoints
participant D as GymTrackerDbContext
U->>R: saveProgram(payload, id)
R->>A: POST /api/programs or PUT /api/programs/{id}
A->>D: Read catalogue and validate ownership
A->>D: CreateProgramAsync or UpdateProgramAsync saves version
A-->>R: Program and current version ID
R-->>U: Show saved program
```

The draft may come from the catalogue, a template, or a confirmed AI proposal. Invalid set data receives validation feedback. Earlier sessions and workouts retain their version references.

#### 3.2.10 UC-09 Schedule, reschedule, or cancel a planned training session

**Traceability.** T-04 · WBS-4.1–4.2. UT-01, UT-08 (delivery).

**Precondition.** The user has an authenticated session and display timezone. **Outcome.** The owned session has the new start time, lead time, or cancellation state.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as PlanRepository
participant A as SchedulingEndpoints
participant D as GymTrackerDbContext
U->>R: View calendar or confirm session change
R->>A: GET, POST, PUT or DELETE /api/scheduled-sessions
A->>D: Check owner and selected program version
A->>D: ListAsync, CreateAsync, MoveAsync or CancelAsync
A-->>R: Sessions or mutation acknowledgement
R-->>U: Render in display timezone
```

The API converts a local start into UTC and stores the display timezone. A move changes the timestamp used by reminder polling. Cancelling records the cancellation. Invalid timestamps and non-owned versions are rejected. The subsequent reminder steps appear under UC-10.

#### 3.2.11 UC-10 Dispatch scheduled workout push reminder

**Traceability.** T-04 · WBS-4.3. UT-01 (recipient), UT-08 (delivery).

**Precondition.** A due session and valid device registration exist. **Outcome.** A successful dispatch is recorded.

```mermaid
sequenceDiagram
participant J as FcmReminderService
participant D as GymTrackerDbContext
participant F as Firebase Cloud Messaging
actor U as Recipient
J->>J: DispatchAsync on the 30-second timer
J->>D: Read due sessions, preferences and device tokens
J->>D: Recheck current eligibility
alt Session is still eligible
    J->>F: Send reminder payload
    F-->>J: Dispatch response
    J->>D: Record ReminderSentAtUtc on successful send
    F-->>U: Deliver notification to registered device
else Session is ineligible
    J->>J: Skip dispatch
end
```

The timer initiates the sequence. Cancellation, completion, a superseded due time, disabled preferences, or a zero lead time suppress dispatch. Permanent token errors cause token removal. The server timestamp records successful dispatch to FCM.

#### 3.2.12 UC-11 Record, edit, or delete a workout log

**Traceability.** T-05 · WBS-5.1–5.2. UT-01.

**Precondition.** The signed-in user has entered workout data or selected an owned record. **Outcome.** A valid change is stored or an eligible write is queued.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as WorkoutRepository
participant S as WorkoutSyncService
participant A as WorkoutEndpoints
participant D as GymTrackerDbContext
U->>R: finish(workout) or confirm deleteWorkout(id)
alt Create or edit
    R->>S: Queue and attempt write
    S->>A: POST or PUT /api/workouts with operationId
    A->>D: Validate and save workout with receipt
else Delete online
    R->>A: DELETE /api/workouts/{id}
    A->>D: DeleteAsync clears session link and removes workout
end
A-->>R: Saved record or deletion acknowledgement
R-->>U: Show workout status
```

The server checks catalogue references, units, program versions, and ownership. A transient create or edit failure enters UC-12. Subsequent progress reads reflect accepted changes.

#### 3.2.13 UC-12 Save workout draft offline and synchronize queued operations

**Traceability.** T-06 · WBS-6.1–6.3. UT-01.

**Precondition.** There is an offline draft or a queued create or update. **Outcome.** Acknowledged entries leave the queue. Unacknowledged entries remain available.

```mermaid
sequenceDiagram
actor U as Registered user
participant L as LocalWorkoutRepository
participant S as WorkoutSyncService
participant A as WorkoutEndpoints
participant D as GymTrackerDbContext
U->>L: Save draft or enqueueWrite
L-->>U: Saved on device
S->>L: pendingWritesFor(ownerUid) on reconnect or manual retry
loop In creation order
    S->>A: POST or PUT with stable operationId
    A->>D: FindOperationAsync(owner, operationId)
    alt First accepted request
        A->>D: Save workout and receipt
    else Matching replay
        D-->>A: Prior result
    end
    A-->>S: Acknowledgement or error
end
S->>L: Remove acknowledged rows and retain failures
S-->>U: Expose synchronization status
```

Retries stop after the configured bound of five for transient failures. Manual retry or a later reconnection resumes eligible work. The server applies accepted edits in arrival order. A payload conflict stops automatic retry of the affected operation.

#### 3.2.14 UC-13 Browse workout history and inspect progress dashboard

**Traceability.** T-07 · WBS-7.1–7.3. UT-01.

**Precondition.** The user is signed in and has selected a history period. **Outcome.** History and the dashboard show the results for that period.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as ProgressRepository
participant A as ProgressEndpoints
participant D as GymTrackerDbContext
U->>R: load(weeks)
R->>A: GET /api/progress
A->>D: Query owned workouts, sets and exercise labels
A->>A: GetProgressAsync builds history and metrics
A-->>R: ProgressData
R-->>U: Render charts, records and history
```

Resistance volume sums repetitions multiplied by external kilograms for eligible sets. Frequency counts completed workouts. The dashboard also shows muscle-group workload and personal records. An empty period yields empty history and zero totals. The ProgressRepository reads history and metrics from the API. NFR-09 specifies cached history when the backend is unavailable.

#### 3.2.15 UC-14 Convert a natural-language workout description into an editable draft

**Traceability.** T-08 · WBS-8.1–8.3. UT-01, UT-07.

**Precondition.** The user is signed in and supplies a workout description. **Outcome.** The approved draft enters normal workout logging.

```mermaid
sequenceDiagram
actor U as Registered user
participant A as AiAdapterEndpoints
participant G as IAiProviderAdapter
participant R as WorkoutRepository
U->>A: POST /api/ai/workout-draft-preview
A->>G: GenerateStructuredAsync(input, catalogue validator)
G-->>A: Validated draft or typed failure
A-->>U: Draft beside original input or manual fallback
opt User edits and confirms draft
    U->>R: finish(confirmed workout)
end
```

The client retains the original text while the request runs. Cancelling or discarding the preview keeps it outside workout history. Timeout, quota exhaustion, or invalid exercises lead back to manual logging.

#### 3.2.16 UC-15 Request and review an AI goal or training program proposal

**Traceability.** T-08 · WBS-8.1, WBS-8.4–8.5. UT-01, UT-07.

**Precondition.** The signed-in user requests help with a goal or program. **Outcome.** An accepted proposal is submitted to the normal save endpoint.

```mermaid
sequenceDiagram
actor U as Registered user
participant A as AiPlanningEndpoints
participant D as GymTrackerDbContext
participant G as IAiProviderAdapter
participant W as GoalsAndPreferencesEndpoints or ProgramEndpoints
U->>A: POST /api/ai/goal-suggestion or /program-proposal
A->>D: Load caller context and allowed catalogue
A->>G: GenerateStructuredAsync(request, domain validator)
G-->>A: Editable proposal or failure
A-->>U: Review result or manual fallback
opt User confirms
    U->>W: Save reviewed goal or program
    W->>D: Commit ordinary application write
end
```

Goals use the applicable preferences. Program validation checks catalogue references and equipment. FR-40 requires a visible medical-advice disclaimer at program confirmation.

#### 3.2.17 UC-16 Request an AI explanation of computed progress patterns

**Traceability.** T-08 · WBS-8.4–8.5. UT-01, UT-07.

**Precondition.** The signed-in user requests an explanation and has recent workout data. **Outcome.** The explanation appears alongside the existing metrics.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as ProgressRepository
participant A as AiPlanningEndpoints
participant D as GymTrackerDbContext
participant G as IAiProviderAdapter
U->>R: insight(cancelToken)
R->>A: POST /api/ai/progress-insight
A->>D: Aggregate two 30-day periods for caller
A->>G: GenerateStructuredAsync(aggregate metrics)
G-->>A: Validated explanation or error
A-->>U: Explanation or recoverable notice
```

The baseline prompt contains session counts, resistance volume, and bodyweight repetitions from the caller's recent aggregate data. There is no workout write. If recent data are absent or the provider fails, the existing charts remain available.

#### 3.2.18 UC-17 Send, accept, reject, or remove a friend connection

**Traceability.** T-09 · WBS-9.1–9.2. UT-01, UT-03.

**Precondition.** Both accounts exist and the recipient permits friend requests. **Outcome.** The relationship reflects the accepted action.

```mermaid
sequenceDiagram
actor U as Requester
actor V as Recipient
participant R as FriendSharingRepository
participant A as FriendEndpoints
participant D as GymTrackerDbContext
U->>R: sendRequest(friendCode)
R->>A: POST /api/friend-requests
A->>D: SendAsync stores pending request
V->>R: respond(connectionId, accept)
R->>A: PUT /api/friend-requests/{id}/response
A->>D: RespondAsync updates relationship
opt Either friend removes the connection
    R->>A: DELETE /api/friends/{id}
    A->>D: RemoveAsync removes access through the connection
end
```

The server normalizes the account pair and checks who can respond. Duplicate requests and unauthorized responses fail. Removing an accepted connection ends access to summaries granted through it.

#### 3.2.19 UC-18 Share a completed-workout summary with a friend or revoke access

**Traceability.** T-09 · WBS-9.1–9.2. UT-01.

**Precondition.** The owner has a completed workout and an accepted friendship. **Outcome.** The share is active for the selected friend or revoked.

```mermaid
sequenceDiagram
actor U as Workout owner
participant R as FriendSharingRepository
participant A as WorkoutShareEndpoints
participant D as GymTrackerDbContext
U->>R: shareWorkout(workoutId, recipientUid)
R->>A: POST /api/workouts/{id}/shares
A->>D: CreateAsync checks owner and accepted connection
A-->>U: Share acknowledgement
opt Owner revokes access
    R->>A: DELETE /api/workouts/{id}/shares/{shareId}
    A->>D: RevokeAsync marks revocation
end
```

The endpoint scopes management to the owner and checks sharing settings. A stale or removed connection prevents creating a new share.

#### 3.2.20 UC-19 View a workout summary shared by a connected friend

**Traceability.** T-09 · WBS-9.1–9.2. UT-03.

**Precondition.** A signed-in recipient selects a shared summary. **Outcome.** An authorised recipient sees only the permitted summary.

```mermaid
sequenceDiagram
actor U as Friend account
participant R as FriendSharingRepository
participant A as WorkoutShareEndpoints
participant D as GymTrackerDbContext
U->>R: receivedWorkout(shareId)
R->>A: GET /api/shared-workouts/{shareId}
A->>D: GetReceivedAsync queries eligible share and workout
alt Recipient, friendship and share are valid
    A-->>R: Workout summary projection
    R-->>U: Display summary
else Access check fails
    A-->>U: Share unavailable
end
```

The read checks the stored recipient and current access state for each request. Revocation or friendship removal prevents subsequent reads.

### 3.3 Data Flow Diagram

#### 3.3.1 Level 0 — Context Diagram

![Level 0 DFD for GymTracker](analysis_diagrams/dfd-context.svg)

The application and API are inside the same logical process. E1 supplies account, plan, workout, AI, and sharing requests and receives results, status, and metrics. E2 performs connection actions and requests shared summaries. E3 exchanges authentication and identity-deletion data. E4 receives reminder payloads and returns dispatch status. E5 receives minimised AI inputs and returns a structured result or error. App Check is part of request authentication at this level. Client caches and PostgreSQL remain inside the system boundary.

#### 3.3.2 Level 1 — Main System Processes

![Level 1 processes 1.0 and 2.0](analysis_diagrams/dfd-access-planning.svg)

![Level 1 processes 3.0 to 5.0](analysis_diagrams/dfd-training.svg)

![Level 1 processes 6.0 and 7.0](analysis_diagrams/dfd-ai-sharing.svg)

| Process | Input | Output | Stores | Traceability |
|---|---|---|---|---|
| 1.0 Manage access | Credentials or identity token, profile updates, logout or deletion requests | Session/profile state, warning or deletion result | D1 accounts and preferences, D7 device storage | FR-01–FR-09, UC-01–UC-05 |
| 2.0 Goals and programs | Preference changes, catalogue queries, program data | Personal settings, catalogue results, saved versions | D1 accounts/goals/preferences, D2 catalogue, D3 programs | FR-10–FR-17, UC-06–UC-08 |
| 3.0 Sessions and reminders | Session changes, owner preferences, due times and dispatch status | Calendar data, schedule changes, outbound reminder payloads | D1 accounts/preferences, D3 programs, D4 sessions and reminders | FR-18–FR-21, UC-09 and UC-10 |
| 4.0 Record and sync | Workout change, queued data and server references | Workout result, synchronization status, changed records and receipts | D2 catalogue, D3 programs, D5 workouts, D7 device storage, D8 sync receipts | FR-22–FR-28, UC-11 and UC-12 |
| 5.0 History and progress | History query, records and catalogue references | History details and computed metrics | D2 catalogue, D3 programs, D5 workouts, D7 history cache | FR-29–FR-35, UC-13 |
| 6.0 AI assistance | Request or cancel, context, computed metrics and provider result | Minimized provider request and review content or failure | D1 accounts/preferences, D2 catalogue | FR-36–FR-44, UC-14–UC-16 |
| 7.0 Connections and shares | Friendship and share actions, account and workout references | Connection status and permitted summaries | D1 accounts/preferences, D5 workouts, D6 connections and shares | FR-45–FR-49, UC-17–UC-19 |

The Level 1 views retain the paired exchanges with E2–E5. The seven E1 exchanges decompose the grouped requests and responses in Level 0. Process 5.0 supplies computed metrics to 6.0. A confirmed proposal returns through E1 as an ordinary goal, program, or workout save. D1–D6 and D8 denote logical server stores within PostgreSQL. D7 denotes local user-scoped data.

#### 3.3.3 Level 2 — Record and Synchronize

| Field | Description |
|---|---|
| **Parent** | 4.0 Record and sync |
| **Project Plan** | T-05 and T-06, WBS-5.2 and WBS-6.1–6.3 |
| **Requirements** | UC-11 and UC-12, FR-22–FR-28 |
| **Reason for decomposition** | A local save can precede server acceptance. Replay must preserve operation order and avoid duplicate writes. |

```mermaid
flowchart LR
    E1["E1 GymTracker user"]
    P41(["4.1 Receive change"])
    P42(["4.2 Manage draft and ordered replay"])
    P43(["4.3 Verify and apply"])
    P44(["4.4 Report outcome"])
    D2[("D2 Catalogue")]
    D3[("D3 Programs")]
    D5[("D5 Workouts")]
    D7[("D7 Device storage")]
    D8[("D8 Sync receipts")]
    E1 -->|Workout change| P41
    P41 -->|Create or update with operation ID| P42
    P41 -->|Online delete request| P43
    D7 -->|Saved drafts and queued changes| P42
    P42 -->|Draft and queue updates| D7
    P42 -->|Next queued POST or PUT| P43
    D2 -->|Exercise references and units| P43
    D3 -->|Program version references| P43
    D5 -->|Owned workout records| P43
    P43 -->|Workout writes and deletes| D5
    D8 -->|Prior operation acknowledgement| P43
    P43 -->|Operation receipt for create or update| D8
    P43 -->|Acknowledgement or retryable error| P42
    P42 -->|Local save or replay outcome| P44
    P43 -->|Server result or validation error| P44
    P44 -->|Workout result and sync status| E1
```

| Subprocess | Transformation |
|---|---|
| 4.1 Receive change | Converts the confirmed form into a workout change. Routes online deletes directly to the API. |
| 4.2 Manage draft and ordered replay | Persists drafts and queued creates or updates. Replays one operation at a time and retains failures for retry. |
| 4.3 Verify and apply | Checks ownership and references. For a first create or update, saves the write and its receipt. For a matching replay, returns the recorded result. |
| 4.4 Report outcome | Presents pending, saved, or failed status using the acknowledgement currently available. |

E1, D2, D3, D5, D7, and D8 are the parent process boundaries. The detailed arrows distinguish acceptance on the device from acceptance by the server. D8 holds receipts for workout creates and edits. Deleting a workout uses the owned resource route and is part of the D5 write flow.

#### DFD Updates from Requirements Analysis

| View | Design decision | Traceability |
|---|---|---|
| Level 0 | Retain the external exchanges. Firebase identity and attestation support the authentication boundary shown in §2.1. | CMP-02 |
| Level 1, process 3.0 | Retain one scheduling process. The scheduled worker implements the dispatch part of UC-09, identified as UC-10 in the specification. | CMP-05, FR-21 |
| Level 1, process 5.0 | D7 represents the cached history exchange specified by NFR-09. | CMP-08, FR-29, NFR-09 |
| Level 2, process 4.0 | Show create and update replay separately from online deletion and identify when the server writes an operation receipt. | CMP-06, CMP-07, FR-24–FR-28 |
