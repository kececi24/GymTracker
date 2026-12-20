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
| **Submission date** | 20-12-2026 |
| **Document version** | 1.2 |

## Change Log

| Version | Date | Author(s) | Sections | Change | Description |
|---|---|---|---|---|---|
| 1.0 | 17-12-2026 | CSHA | All | Added | Documented the pilot architecture, component interfaces, use-case sequences, and synchronisation data flows. |
| 1.1 | 20-12-2026 | CSHA | §§1–3 | Updated | Aligned interfaces, sequences and data flows, including template caching and recovery paths. |
| 1.2 | 20-12-2026 | CSHA | §§2.1, 2.3, 3.1.5–3.1.7, 3.2.10–3.2.13, 3.3 | Updated | Aligned the design with the Requirements Specification: queued deletions, reminders for moved sessions, retry backoff and resumption, last-write-wins, backup rotation, the AI model, timezone display and zero lead time. |

## 1. Introduction

GymTracker is an Android application for planning training, recording workouts, reviewing progress, and sharing selected workout summaries with friends. The design also supports local workout drafts and AI-assisted planning and logging. A proposal remains editable until the user confirms it through the ordinary save workflow.

This design fulfils D-10 and WBS-12.3 of the Project Plan. The Requirements Specification governs use case identifiers and scope. The Requirements Analysis groups reminder delivery under scheduling. Here UC-09 covers the user's calendar actions and UC-10 describes the resulting background dispatch. Both belong to process 3.0.

### 1.1 Glossary

The **pilot** is the Android release defined by tasks T-01–T-09 and the T-10 deployment environment. A **stub** simulates a provider with controlled responses. The application programming interface (API) connects the client and server. A data flow diagram (DFD) shows exchanges between processes, stores and external entities.

| Actor | Role | Actor | Role |
|---|---|---|---|
| UT-01 | Registered user | UT-06 | Identity provider |
| UT-02 | Prospective user | UT-07 | AI provider |
| UT-03 | Connected friend | UT-08 | Push notification service |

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
    UI <-->|Drafts, queued writes and cached history| Local
    UI <-->|HTTPS JSON, bearer token and App Check token| API
    UI <-->|Sign-in and identity tokens| Auth
    UI <-->|Application attestation| Check
    API -->|Token verification and identity deletion| Auth
    API -->|Attestation verification| Check
    API <-->|Entity Framework Core queries and transactions| PG
    Tick <-->|Due sessions and dispatch state| PG
    Tick -->|Reminder payload| Push
    UI -->|Registration request| Push
    Push -->|Device token and notifications| UI
    API <-->|Minimised input and structured result| AI
```

#### Internal components

- Flutter renders screens and sends JSON requests over HTTPS. Drift stores account-specific drafts and queued writes in SQLite.
- The ASP.NET Core API verifies the caller's Firebase user identifier (UID) and checks ownership. Its hosted worker selects due reminders.
- PostgreSQL 17 holds server records on a persistent Docker Compose volume. Entity Framework Core (EF Core) and Npgsql handle database access.

#### External components

- Firebase Authentication and Google Sign-In supply identity credentials. Firebase App Check attests to the client instance.
- Firebase Cloud Messaging (FCM) receives reminder payloads and delivers notifications to devices.
- Google Gemini returns structured artificial intelligence (AI) proposals or explanations. The pilot uses the `gemini-2.5-flash` model (CON-06). Provider credentials stay on the server.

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
        Sync["CMP-07 Offline synchronisation"]
        Prog["CMP-08 History and progress"]
        AI["CMP-09 AI assistance"]
        Share["CMP-10 Friends and private sharing"]
    end
    Data["CMP-11 Server persistence"]
    App --> IAM & Goals & Cat & Plan & Work & Prog & AI & Share
    App --> Sync
    IAM --> Sync & Prog & Plan
    Work <--> Sync
    Plan --> Cat
    Work --> Cat & Plan
    Prog --> Work
    Prog --> AI
    AI --> Goals & Cat & Work
    Share --> Work
    IAM & Goals & Cat & Plan & Work & Prog & AI & Share --> Data
```

Arrows point from each caller to the component it uses. The shell invokes feature repositories over a shared HTTP transport. Account cleanup clears local data and unregisters reminders. Planning and logging consult program versions. Logging queues changes and synchronisation submits them to workout handlers. Progress and sharing read workout records. Logging updates session completion. The dashboard requests AI insights. The AI endpoint computes its own metrics from workout records and exercise categories. The bottom arrows denote access through the same EF Core context. These logical packages share one backend process.

| Component | Responsibility and principal output | Project Plan |
|---|---|---|
| CMP-01 Android shell and transport | The shell routes screens and provides Dio. | T-01, WBS-1.1–1.2, D-01 |
| CMP-02 Identity and account | The API manages sessions, profiles and account deletion. | T-01, WBS-1.2–1.4, D-01, D-08 |
| CMP-03 Goals and preferences | Users manage goals, equipment and preferences. | T-02, WBS-2.1, D-01 |
| CMP-04 Catalogue and programs | The catalogue supplies templates. Program edits create immutable versions. | T-03, WBS-3.1–3.4, D-02 |
| CMP-05 Scheduling and reminders | The scheduler manages sessions, device registration and reminders. | T-04, WBS-4.1–4.3, D-03 |
| CMP-06 Workout records | The API validates sets and updates workout records. | T-05, WBS-5.1–5.2, D-04 |
| CMP-07 Offline synchronisation | The client stores drafts and replays queued writes. | T-06, WBS-6.1–6.3, D-04 |
| CMP-08 History and progress | The dashboard presents history and metrics. | T-07, WBS-7.1–7.3, D-06 |
| CMP-09 AI assistance | The adapter returns validated proposals and explanations. | T-08, WBS-8.1–8.5, D-05 |
| CMP-10 Friends and private sharing | Friendship and share permissions govern access. | T-09, WBS-9.1–9.2, D-07 |
| CMP-11 Server persistence | EF Core maps entities and manages transactions. | T-10, WBS-10.1–10.2, D-08, D-09 |

### 2.3 Architectural Decisions and Constraints

**Identity and privacy.** Profile routes compare the requested UID with the authenticated caller. Shared reads require the named recipient, an accepted friendship and an unrevoked share. A deletion tombstone prevents stale tokens from recreating an erased account. Recovery procedures reapply deletions made since the backup before service resumes.

**Consistency.** Each program edit creates a version, preserving earlier workout prescriptions. A queued operation is a workout create, update or delete (FR-24). The server pairs the owner and operation ID with a request hash and result. Repeating the same request returns that result (FR-27). HTTP 409 has one meaning for these operations: the same operation ID arrived with a different method, workout or payload. The API never returns 409 for an edit conflict. An accepted edit replaces the stored record without asking the user to resolve anything (last-write-wins, FR-28). The server orders writes by when it accepts them, so device timestamps have no influence.

**Provider limits.** The single provider is the Google Gemini API with the `gemini-2.5-flash` model (CON-06). A different model requires an update to the provider decision record and this document. The provider decision record specifies USD 5 and 200 requests per budget period. The adapter enforces quota and a 30-second timeout. Domain validators check structured responses before display.

**Deployment.** Docker Compose hosts PostgreSQL and the API. Versioned migrations define the schema. GitHub Actions runs builds, integration tests and scans (WBS-10.1–10.4). The API exposes liveness at `/health` and its OpenAPI contract at `/openapi/v1.json`.

**Backup and recovery (CON-08).** A daily job writes a PostgreSQL custom-format dump with `pg_dump -Fc`. The rotation period is 14 days and older dumps are deleted. Data from an erased account can therefore remain in backups for at most 14 days after deletion. The restore target is 60 minutes for the pilot dataset. The restore rehearsal loads a dump into an isolated instance with `pg_restore`, compares row counts and sample records, and reports the elapsed time (WBS-10.2). Deletions made after the restored backup are reapplied before the service reopens.

**Performance (NFR-05).** The target for non-AI API calls is a 95th percentile of one second or less over five minutes with ten concurrent users. Cached screens should open within two seconds.

**Accessibility (NFR-07).** Primary screens support 200% text scaling, labelled controls and touch targets of at least 48 × 48 density-independent pixels. Minimum contrast is 4.5:1 for ordinary text and 3:1 for large text and controls.

## 3. Low Level Design

### 3.1 Class Diagrams

Dart uses `Future<T>` and C# uses `Task<T>`. Signatures omit cancellation and framework parameters. `Task` alone denotes completion without a result. `HttpResult` represents an HTTP response. Result types summarise successful payloads. `Json` denotes a JSON map and plural result names denote collections. Visibility follows UML conventions with `+` for public, `-` for private and `#` for protected members. Multiplicities describe stored associations. Dotted arrows indicate use or interface realisation. Repeated classes show selected members of one type. The diagrams describe the target design, including the NFR-09 history cache.

#### 3.1.1 CMP-01 Android shell and transport

```mermaid
classDiagram
AppShell ..> Dio
AppShell ..> AuthRepository
class AppShell {
  +ThemeMode themeMode
}
class Dio {
  +get(path) Future~Response~
  +post(path, data) Future~Response~
  +close() void
}
class AuthRepository {
  <<interface>>
  +authStateChanges() Stream~AuthUser~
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
AuthController ..> DevicePushService
class DevicePushService {
  +unregisterOnSignOut() Future~void~
}
ProfileRepository ..> IdentityAndProfileEndpoints
ProfileRepository ..> AccountDeletionEndpoints
AccountDeletionEndpoints ..> AccountDeletionService
FirebaseAuthenticationHandler ..> FirebaseTokenVerifier
class AuthRepository {
  <<interface>>
  +reauthenticateWithGoogle() Future~String~
  +reauthenticateWithPassword(password) Future~String~
  +registerWithEmail(email, password) Future~AuthUser~
  +signInWithEmail(email, password) Future~AuthUser~
  +signInWithGoogle() Future~AuthUser~
  +signOut() Future~void~
}
class FirebaseAuthRepository {
  +reauthenticateWithGoogle() Future~String~
  +reauthenticateWithPassword(password) Future~String~
  +signInWithEmail(email, password) Future~AuthUser~
  +registerWithEmail(email, password) Future~AuthUser~
  +signInWithGoogle() Future~AuthUser~
  +signOut() Future~void~
}
class OnboardingController {
  +submit(profile) Future~void~
}
class AuthController {
  +signOut() Future~bool~
  +deleteAccount(String? password) Future~AccountDeletionResult~
}
class ProfileRepository {
  +load() Future~Json~
  +completeOnboarding(profile) Future~Json~
  +save(profile) Future~Json~
  +deleteAccount(uid, idToken) Future~AccountDeletionReceipt~
}
class IdentityAndProfileEndpoints {
  -EstablishSessionAsync(principal) Task~Session~
  -GetProfileAsync(uid) Task~Profile~
  -UpdateProfileAsync(uid, request) Task~Profile~
  -CompleteOnboardingAsync(uid, request) Task~HttpResult~
}
class AccountDeletionEndpoints {
  -DeleteAccountAsync(uid) Task~DeletionReceipt~
}
class AccountDeletionService {
  +DeleteSelfAsync(principal, uid, requestChannel) Task~AccountDeletionOutcome~
}
class FirebaseAuthenticationHandler {
  #HandleAuthenticateAsync() Task~AuthenticateResult~
}
class FirebaseTokenVerifier {
  +VerifyAsync(idToken) Task~TokenVerificationResult~
}
```

Password accounts supply a password for reauthentication. Google-only accounts use the Google sign-in prompt and omit the optional password. The API authenticates the bearer token independently. The deletion service coordinates application erasure and provider deletion.

#### 3.1.3 CMP-03 Goals and preferences

```mermaid
classDiagram
GoalsPreferencesRepository ..> GoalsAndPreferencesEndpoints
GoalsAndPreferencesEndpoints ..> UserGoal
UserAccount "1" -- "0..*" UserGoal
class GoalsPreferencesRepository {
  +loadPreferences() Future~UserPreferences~
  +listGoals() Future~Goals~
  +createGoal(input) Future~UserGoal~
}
class GoalsAndPreferencesEndpoints {
  -UpdatePreferencesAsync(uid, request) Task~HttpResult~
  -CreateGoalAsync(uid, request) Task~UserGoal~
  -UpdateGoalAsync(uid, request) Task~UserGoal~
  -DeleteGoalAsync(uid, goalId) Task~NoContent~
  -ListGoalsAsync(uid) Task~Goals~
  -GetPreferencesAsync(uid) Task~Preferences~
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
  +exercises() Future~Exercises~
  +templates() Future~Templates~
  +saveProgram(payload, id) Future~Json~
}
class ProgramEndpoints {
  -ListExercisesAsync(filter) Task~HttpResult~
  -ListTemplatesAsync(reader) Task~HttpResult~
  -GetTemplateByIdAsync(templateId, reader) Task~HttpResult~
  -CreateProgramAsync(request) Task~ProgramVersion~
  -UpdateProgramAsync(programId, request) Task~HttpResult~
}
class ProgramTemplateReader {
  -TimeSpan ttl
  -SemaphoreSlim refreshLock
  +ReadAsync() Task~Templates~
}
class IMemoryCache {
  <<interface>>
  +TryGetValue(key, value) bool
  +CreateEntry(key) ICacheEntry
}
class ProgramTemplateCacheOptions {
  +int TtlSeconds
}
class GymTrackerDbContext {
  +DbSet~ProgramTemplate~ ProgramTemplates
}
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
class ProgramTemplate {
  +string Id
}
class ProgramTemplateExercise {
  +int DisplayOrder
}
```

An exercise can appear in many template and version entries. Saving an edit appends a snapshot and updates the program's current version pointer.

The list and detail endpoints for predefined program templates share one in-memory snapshot per API instance. `ProgramTemplateReader` loads the template data and its shared catalogue exercises from PostgreSQL. The snapshot expires 600 seconds after loading by default. A positive value for `ProgramTemplateCache__TtlSeconds` overrides that interval. The reader serialises refreshes and checks the cache again after acquiring the lock so concurrent requests can reuse a snapshot loaded by an earlier request.

#### 3.1.5 CMP-05 Scheduling and reminders

```mermaid
classDiagram
PlanRepository ..> SchedulingEndpoints
DevicePushService ..> DeviceTokenEndpoints
DeviceTokenEndpoints ..> DeviceToken
class DevicePushService {
  +registerReminders() Future~bool~
  +upsertDeviceToken(deviceToken) Future~void~
  +unregisterOnSignOut() Future~void~
}
class DeviceTokenEndpoints {
  -UpsertAsync(deviceId, request) Task~HttpResult~
  -RemoveAsync(deviceId) Task~HttpResult~
}
SchedulingEndpoints ..> ScheduledSession
FcmReminderService ..> ScheduledSession
FcmReminderService ..> DeviceToken
UserAccount "1" -- "0..*" ScheduledSession
UserAccount "1" -- "0..*" DeviceToken
ProgramVersion "0..1" -- "0..*" ScheduledSession
class ProgramVersion {
  +Guid Id
}
class UserAccount {
  +string FirebaseUid
  +string DisplayTimezone
  +bool WorkoutRemindersEnabled
}
class PlanRepository {
  +sessions(from, to) Future~Sessions~
  +create(input) Future~void~
  +move(id, input) Future~void~
  +cancel(id) Future~void~
}
class SchedulingEndpoints {
  -ListAsync(period) Task~Sessions~
  -CreateAsync(request) Task~HttpResult~
  -MoveAsync(sessionId, request) Task~HttpResult~
  -CancelAsync(sessionId) Task~HttpResult~
}
class FcmReminderService {
  +DispatchAsync() Task
}
class ScheduledSession {
  +Guid Id
  +string OwnerUid
  +Guid? ProgramVersionId
  +DateTimeOffset? CancelledAtUtc
  +Guid? CompletedWorkoutId
  +DateTimeOffset StartAtUtc
  +string DisplayTimezone
  +int ReminderLeadMinutes
  +DateTimeOffset? ReminderSentAtUtc
}
class DeviceToken {
  +Guid Id
  +string OwnerUid
  +string Token
}
```

The authenticated client registers each installation through `PUT /api/devices/{deviceId}`. Token refresh replaces the stored token. Sign-out requests removal through `DELETE` at the same path.

`UserAccount.DisplayTimezone` is the user's current display timezone. The calendar and reminder text convert `StartAtUtc` with this value. `ScheduledSession.DisplayTimezone` records the zone in which the session was entered or last moved. The API uses it once, to convert the entered local time to UTC, and keeps it for audit. It never drives display. After a profile timezone change every session appears in the new zone and no stored UTC value changes (TZ-2).

#### 3.1.6 CMP-06 Workout records

```mermaid
classDiagram
WorkoutRepository ..> WorkoutEndpoints
WorkoutEndpoints ..> WorkoutRecord
WorkoutRecord "1" *-- "1..*" WorkoutSet
ProgramVersion "0..1" -- "0..*" WorkoutRecord
class WorkoutRepository {
  +finish(parameters) Future~void~
  +workout(id) Future~Json~
  +deleteWorkout(id) Future~void~
}
class WorkoutEndpoints {
  -CreateAsync(request) Task~HttpResult~
  -FindOperationAsync(owner, operationId) Task~WorkoutSyncOperation~
  -UpdateAsync(workoutId, request) Task~HttpResult~
  -DeleteAsync(workoutId) Task~HttpResult~
}
class WorkoutRecord {
  +Guid Id
  +string OwnerUid
  +Guid? ProgramVersionId
  +DateTimeOffset PerformedAtUtc
}
class WorkoutSet {
  +int DisplayOrder
  +string ExerciseId
  +int Repetitions
  +decimal? LoadKg
}
class ProgramVersion {
  +Guid Id
}
```

CMP-04 and CMP-06 show two views of the same Dart `WorkoutRepository`. A committed `WorkoutRecord` represents a completed workout. `PerformedAtUtc` dates the session and `DisplayOrder` orders its sets. Local drafts are excluded from metrics and shares. The client generates `WorkoutRecord.Id` when it queues a creation, so later queued edits and deletions can name the record before the server acknowledges it.

#### 3.1.7 CMP-07 Offline synchronisation

```mermaid
classDiagram
WorkoutSyncService ..> ConnectivityMonitor
WorkoutSyncService --> LocalWorkoutRepository
WorkoutSyncService ..> WorkoutEndpoints
LocalWorkoutRepository --> WorkoutDatabase
LocalWorkoutRepository ..> LocalWorkoutDraft
LocalWorkoutRepository ..> QueuedWorkoutOperation
class WorkoutSyncService {
  +setActiveUser(uid) Future~void~
  +sync(ownerUid, manual) Future~SyncRunResult~
}
class ConnectivityMonitor {
  <<interface>>
  +isOnline() Future~bool~
  +onStatusChange() Stream~bool~
}
class LocalWorkoutRepository {
  +saveDraft(input) Future~void~
  +enqueueWrite(input) Future~String~
  +recordFailedAttempt(ownerUid, operationId, error) Future~void~
  +resetAttempts(ownerUid) Future~void~
  +deleteQueuedWrite(ownerUid, operationId) Future~void~
  +pendingWritesFor(ownerUid) Future~Operations~
  +clearAccountData(ownerUid) Future~void~
}
class WorkoutDatabase {
  +int schemaVersion
}
class LocalWorkoutDraft {
  +String ownerUid
}
class QueuedWorkoutOperation {
  +String operationId
  +String ownerUid
  +String kind
  +String workoutId
  +Json? payload
  +String? lastError
  +int attemptCount
  +DateTime? nextAttemptAt
}
class WorkoutEndpoints {
  -CreateAsync(request) Task~HttpResult~
  -FindOperationAsync(owner, operationId) Task~WorkoutSyncOperation~
  -UpdateAsync(workoutId, request) Task~HttpResult~
  -DeleteAsync(workoutId) Task~HttpResult~
}
```

`kind` is create, update or delete. A delete carries no payload. The client derives queue status from connectivity, replay activity, `lastError` and `attemptCount`.

A transient failure is a connection error, a timeout or an HTTP 5xx response. The service sends each operation at most five times in a row. It waits 2, 4, 8 and 16 seconds between those attempts and stores the next time in `nextAttemptAt` (FR-26). After the fifth failure the operation stays queued and the client shows *sync failed* with a manual retry option. The next connectivity change or app start calls `resetAttempts` and automatic replay resumes. A permanent rejection is never retried automatically. It blocks the queue until the user discards the item.

#### 3.1.8 CMP-08 History and progress

```mermaid
classDiagram
ProgressRepository ..> ProgressEndpoints
ProgressRepository ..> ProgressData
ProgressEndpoints ..> WorkoutRecord
ProgressData "1" *-- "0..*" WorkoutHistory
ProgressRepository --> HistoryCache
class HistoryCache {
  +read(uid, period) Future~History~
  +write(uid, period, history) Future~void~
  +clear(uid) Future~void~
}
class ProgressRepository {
  +load(weeks) Future~ProgressData~
  +homeSummary() Future~HomeSummaryData~
  +insight() Future~String~
}
class ProgressEndpoints {
  -GetProgressAsync(weeks) Task~HttpResult~
  -GetHomeSummaryAsync(principal) Task~HttpResult~
}
class ProgressData {
  +List~WorkoutHistory~ history
  +List~ProgressWeek~ weeks
}
class WorkoutHistory {
  +String? id
  +DateTime performedAtUtc
}
class WorkoutRecord {
  +Guid Id
  +string OwnerUid
}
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
  -GenerateWorkoutDraftPreviewAsync(request) Task~HttpResult~
  -GenerateGoalSuggestionAsync(request) Task~HttpResult~
  -GenerateProgramProposalAsync(request) Task~HttpResult~
  -GenerateProgressInsightAsync(request) Task~HttpResult~
}
class IAiProviderAdapter {
  <<interface>>
  +GenerateStructuredAsync(request, validator) Task~AiResult~
}
class GeminiAiProviderAdapter {
  +GenerateStructuredAsync(request, validator) Task~AiResult~
}
class StubAiProviderAdapter {
  +GenerateStructuredAsync(request, validator) Task~AiResult~
}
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
  +sendRequest(friendCode) Future~void~
  +removeConnection(id) Future~void~
  +revokeShare(workoutId, shareId) Future~void~
  +respond(id, accept) Future~void~
  +shareWorkout(workoutId, recipientUid) Future~void~
  +receivedWorkout(shareId) Future~SharedWorkout~
}
class FriendEndpoints {
  -SendAsync(request) Task~Connection~
  -RemoveAsync(connectionId) Task~NoContent~
  -RespondAsync(connectionId, request) Task~HttpResult~
}
class WorkoutShareEndpoints {
  -CreateAsync(workoutId, request) Task~Share~
  -RevokeAsync(workoutId, shareId) Task~HttpResult~
  -GetReceivedAsync(shareId) Task~HttpResult~
}
class FriendConnection {
  +Guid Id
  +string FirstUid
  +string SecondUid
  +bool RequestedByFirst
  +FriendConnectionStatus Status
}
class WorkoutShare {
  +Guid Id
  +DateTimeOffset? RevokedAtUtc
  +Guid WorkoutId
  +Guid FriendConnectionId
  +string RecipientUid
}
class WorkoutRecord {
  +Guid Id
  +string OwnerUid
}
```

Each share connects a workout to a recipient through an accepted friendship. `RequestedByFirst` identifies which of the two ordered UIDs sent the request. The other received it. A read requires a matching recipient, an accepted friendship and a null `RevokedAtUtc`.

#### 3.1.11 CMP-11 Server persistence

```mermaid
classDiagram
GymTrackerDbContext --|> DbContext
UserAccount "1" -- "0..*" WorkoutRecord
UserAccount "1" -- "0..*" WorkoutSyncOperation
UserAccount "1" -- "0..*" ScheduledSession
ScheduledSession "0..1" -- "0..1" WorkoutRecord : completion
WorkoutRecord "1" -- "0..*" WorkoutShare
GymTrackerDbContext ..> UserAccount
GymTrackerDbContext ..> WorkoutRecord
GymTrackerDbContext ..> WorkoutSyncOperation
GymTrackerDbContext ..> ScheduledSession
GymTrackerDbContext ..> WorkoutShare
class DbContext {
  +SaveChangesAsync() Task~int~
}
class GymTrackerDbContext {
  +DbSet~UserAccount~ UserAccounts
  +DbSet~WorkoutRecord~ WorkoutRecords
  +DbSet~WorkoutSyncOperation~ WorkoutSyncOperations
  #OnModelCreating(modelBuilder) void
}
class UserAccount {
  +string FirebaseUid
}
class WorkoutRecord {
  +Guid Id
  +string OwnerUid
}
class WorkoutSyncOperation {
  +Guid OperationId
  +string OwnerUid
  +string RequestHash
  +int ResponseStatusCode
  +string ResponseJson
}
class ScheduledSession {
  +Guid Id
  +string OwnerUid
}
class WorkoutShare {
  +Guid Id
  +string RecipientUid
}
```

The context exposes entity sets and applies EF Core mappings. The migrations define foreign keys, indexes, and uniqueness constraints. Write handlers choose where a group of changes needs a single transaction.

### 3.2 Sequence Diagrams

The matrix lists direct participants. UC-04 and UC-05 use the CMP-08 cache interface to clear history. User messages pass through CMP-01, which supplies the screen and HTTP transport. A call to another use case ends at its entry point. CMP-11 represents access through GymTrackerDbContext.

#### 3.2.1 Use Case Design Coverage Matrix

| Use case | Name | Requirements | Components | Section |
|---|---|---|---|---|
| UC-01 | Register an account or sign in | FR-01–FR-03 | CMP-01, CMP-02, CMP-11 | 3.2.2 |
| UC-02 | Complete first-time user onboarding | FR-04, FR-05 | CMP-01, CMP-02, CMP-11 | 3.2.3 |
| UC-03 | View and edit user profile | FR-03, FR-06 | CMP-01, CMP-02, CMP-11 | 3.2.4 |
| UC-04 | Log out and clear user-scoped local data | FR-07, FR-08, FR-24–FR-26 | CMP-01, CMP-02, CMP-05, CMP-07, CMP-08 | 3.2.5 |
| UC-05 | Permanently delete user account and personal data | FR-03, FR-09 | CMP-01, CMP-02, CMP-07, CMP-08, CMP-11 | 3.2.6 |
| UC-06 | Manage fitness goals, equipment, and preferences | FR-10–FR-12 | CMP-01, CMP-03, CMP-11 | 3.2.7 |
| UC-07 | Browse exercise catalogue and predefined program templates | FR-13, FR-14 | CMP-01, CMP-04, CMP-11 | 3.2.8 |
| UC-08 | Create or edit a reusable training program | FR-15–FR-17 | CMP-01, CMP-04, CMP-11 | 3.2.9 |
| UC-09 | Schedule, reschedule, or cancel a planned training session | FR-17–FR-21 | CMP-01, CMP-05, CMP-11 | 3.2.10 |
| UC-10 | Dispatch scheduled workout push reminder | FR-12, FR-20, FR-21 | CMP-01, CMP-05, CMP-11 | 3.2.11 |
| UC-11 | Record, edit, or delete a workout log | FR-17, FR-22, FR-23, FR-35 | CMP-01, CMP-06, CMP-07, CMP-11 | 3.2.12 |
| UC-12 | Save workout draft offline and synchronise queued operations | FR-24–FR-28 | CMP-01, CMP-06, CMP-07, CMP-11 | 3.2.13 |
| UC-13 | Browse workout history and inspect progress dashboard | FR-29–FR-35 | CMP-01, CMP-08, CMP-11 | 3.2.14 |
| UC-14 | Convert a natural-language workout description into an editable draft | FR-36, FR-37, FR-42–FR-44 | CMP-01, CMP-06, CMP-09, CMP-11 | 3.2.15 |
| UC-15 | Request and review an AI goal or training program proposal | FR-37–FR-40, FR-42–FR-44 | CMP-01, CMP-03, CMP-04, CMP-09, CMP-11 | 3.2.16 |
| UC-16 | Request an AI explanation of computed progress patterns | FR-41–FR-44 | CMP-01, CMP-08, CMP-09, CMP-11 | 3.2.17 |
| UC-17 | Send, accept, reject, or remove a friend connection | FR-45, FR-46 | CMP-01, CMP-10, CMP-11 | 3.2.18 |
| UC-18 | Share a completed-workout summary with a friend or revoke access | FR-47–FR-49 | CMP-01, CMP-10, CMP-11 | 3.2.19 |
| UC-19 | View a workout summary shared by a connected friend | FR-47–FR-49 | CMP-01, CMP-10, CMP-11 | 3.2.20 |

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
U->>R: registerWithEmail, signInWithEmail or signInWithGoogle
R->>F: Authentication request
alt Valid credentials
 F-->>R: Identity token
 R->>A: EstablishSessionAsync via POST /api/auth/session
 A->>D: Account lookup or creation
 A-->>U: Onboarding or dashboard
else Cancelled or invalid
 R-->>U: Sign-in screen
end
```

**Main success flow.** Firebase authenticates the user and the API loads the account.

**Alternative flows.** Cancellation or invalid credentials return to sign-in.

#### 3.2.3 UC-02 Complete first-time user onboarding

**Traceability.** T-01 · WBS-1.2–1.3. UT-02.

**Precondition.** A verified session exists and onboarding is incomplete. **Outcome.** The server profile marks onboarding complete.

```mermaid
sequenceDiagram
actor U as Prospective user
participant O as OnboardingController
participant R as ProfileRepository
participant A as IdentityAndProfileEndpoints
participant D as GymTrackerDbContext
U->>O: Details and acknowledgement
alt Complete
 O->>R: completeOnboarding(profile)
 R->>A: CompleteOnboardingAsync
 A->>D: Onboarding update
 A-->>U: Dashboard
else Missing input
 O-->>U: Retained draft with highlighted omissions
end
```

**Main success flow.** The controller submits the profile after disclaimer acknowledgement (FR-05).

**Alternative flows.** Missing fields or acknowledgement keep the draft open.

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
R->>A: GetProfileAsync
A->>D: Profile query
A-->>U: Profile fields
U->>R: save(profile)
R->>A: UpdateProfileAsync
alt Valid owner and input
 A->>D: SaveChangesAsync()
 A-->>U: Updated profile
else Invalid or forbidden
 A-->>U: Change rejected
end
```

**Main success flow.** The owner reads and updates the profile.

**Alternative flows.** Invalid input preserves saved values. An ownership mismatch denies access.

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
participant H as HistoryCache
U->>A: Logout request
A->>L: Draft count and pendingWritesFor(uid)
opt Pending items
 A-->>U: Count and available choices
 opt Sync first online
  A->>S: sync(ownerUid, manual)
  S-->>A: Result and remaining count
 end
end
alt Confirm logout or discard
 A->>S: setActiveUser(null)
 A->>P: unregisterOnSignOut()
 A->>L: clearAccountData(uid)
 A->>H: clear(uid)
 A->>A: Onboarding draft removed
 A->>F: signOut()
 A-->>U: Account access
else Cancel or sync failure
 A-->>U: Session retained
end
```

**Main success flow.** Confirmation stops sync, unregisters push delivery and clears local data.

**Alternative flows.** FR-07 lets users cancel, discard pending items or sync online before logout. Failed sync returns to the choice.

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
participant H as HistoryCache
participant C as AuthController
participant B as FirebaseAuthRepository
participant L as LocalWorkoutRepository
U->>C: Deletion confirmation
C->>B: reauthenticateWithPassword or reauthenticateWithGoogle
B->>F: Credential check
F-->>B: New token or rejection
B-->>C: Reauthentication result
alt Fresh token
 C->>R: deleteAccount(uid, idToken)
 R->>A: DELETE /api/users/{uid}
 A->>S: DeleteSelfAsync
 S->>D: Data erasure and tombstone
 S->>F: Identity deletion
 opt Provider unavailable
  S->>D: Pending deletion record
 end
 S-->>C: Receipt
 C->>L: clearAccountData(uid)
 C->>H: clear(uid)
 C->>B: signOut()
else Stale credentials
 C-->>U: Reauthentication required
end
```

**Main success flow.** Reauthentication precedes server erasure and local cleanup.

**Alternative flows.** A stale token prompts reauthentication. Firebase outages defer identity removal to reconciliation.

#### 3.2.7 UC-06 Manage fitness goals, equipment, and preferences

**Traceability.** T-02 · WBS-2.1. UT-01.

**Precondition.** The user is signed in. **Outcome.** Owned goals or preferences reflect the accepted change.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as GoalsPreferencesRepository
participant A as GoalsAndPreferencesEndpoints
participant D as GymTrackerDbContext
U->>R: Goal or preference changes
R->>A: Updated values
alt Valid owner and fields
 A->>D: SaveChangesAsync()
 A-->>U: Saved values
else Invalid
 A-->>U: Field errors
end
```

**Main success flow.** The API saves the owner’s goals or preferences.

**Alternative flows.** Validation errors preserve input for correction.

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
U->>R: Catalogue or template request
alt Catalogue
    R->>A: GET /api/exercises with optional filter
    A->>D: Filtered exercise query
    D-->>A: Matching exercises
else Templates
    R->>A: GET /api/program-templates or /api/program-templates/{id}
    A->>T: ReadAsync()
    T->>C: Snapshot lookup
    alt Cache hit
        C-->>T: Cached snapshot
    else Cache miss or expiry
        T->>T: Cache recheck under refresh lock
        opt Snapshot is still missing
            T->>D: Template and exercise query
            D-->>T: Template data
            T->>C: Snapshot with absolute expiry
        end
        T->>T: Lock released
    end
    T-->>A: Template snapshot
    alt List or known ID
        A->>A: List or individual template
    else Unknown ID
        A->>A: HTTP 404
    end
end
A-->>R: Response
R-->>U: Results or error
```

**Main success flow.** Both template routes reuse one snapshot. Catalogue filters query exercises directly.

**Alternative flows.** Expiry triggers a locked refresh. Unknown template IDs return HTTP 404.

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
R->>A: CreateProgramAsync or UpdateProgramAsync
A->>D: Catalogue and ownership checks
alt Valid
 A->>D: New version and updated pointer
 A-->>U: Current version
else Invalid
 A-->>U: Changes rejected
end
```

**Main success flow.** Saving appends an immutable version and advances the current pointer.

**Alternative flows.** Invalid sets or foreign references leave earlier versions intact.

#### 3.2.10 UC-09 Schedule, reschedule, or cancel a planned training session

**Traceability.** T-04 · WBS-4.1–4.2. UT-01, UT-08 (delivery).

**Precondition.** The user has an authenticated session and display timezone. **Outcome.** The owned session has the new start time, lead time, or cancellation state.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as PlanRepository
participant A as SchedulingEndpoints
participant D as GymTrackerDbContext
U->>R: Calendar request
R->>A: ListAsync, CreateAsync, MoveAsync or CancelAsync
A->>D: Ownership and session checks
alt Valid
 A->>D: Schedule query or update
 A-->>U: Local calendar
else Invalid time, version or state
 A-->>U: Request rejected
end
```

**Main success flow.** The API converts the entered local time with the user's current display timezone and stores the UTC start. The calendar renders every session in the current profile timezone (§3.1.5, TZ-2).

**Alternative flows.** Invalid changes fail. Cancellation suppresses dispatch. Moving a session or changing its lead time clears `ReminderSentAtUtc`. The worker then dispatches a reminder at the new start time minus the lead time, even when the session was already reminded for its original time (FR-21). A session moved before its reminder was sent produces no dispatch at the original time.

#### 3.2.11 UC-10 Dispatch scheduled workout push reminder

**Traceability.** T-04 · WBS-4.3. UT-01 (recipient), UT-08 (delivery).

**Precondition.** The user has signed in. **Outcome.** The worker records each dispatch accepted by FCM.

```mermaid
sequenceDiagram
participant J as FcmReminderService
participant D as GymTrackerDbContext
participant F as Firebase Cloud Messaging
actor U as Recipient
participant P as DevicePushService
participant T as DeviceTokenEndpoints
opt Initial registration or token refresh
 opt Initial request
  U->>P: registerReminders()
  P->>F: Registration request
 end
 alt Token available
  F-->>P: Device token
  P->>P: upsertDeviceToken(deviceToken)
  P->>T: UpsertAsync(deviceId, request)
  T->>D: Device ID, owner and token
  T-->>P: Registration status
 else Permission denied or unavailable
  P-->>U: Reminders unavailable
 end
end
J->>J: DispatchAsync()
J->>D: Eligible session query
alt Eligible
 J->>F: Reminder for registered device
 F-->>J: Dispatch result
 alt Accepted
  J->>D: ReminderSentAtUtc update
  F-->>U: Notification
 else Permanent token failure
  J->>D: Registration removal
 end
else Ineligible
 J->>J: No dispatch
end
```

**Main success flow.** Every 30 seconds the worker checks due sessions and records successful FCM dispatches. A session is due once the current time reaches `StartAtUtc` minus `ReminderLeadMinutes`. A zero lead time sends the reminder at the start time.

**Alternative flows.** Cancellation, completion, a previous dispatch for the current start time or disabled reminders suppress sending. Permanent token errors remove the registration.

#### 3.2.12 UC-11 Record, edit, or delete a workout log

**Traceability.** T-05 · WBS-5.1–5.2. UT-01.

**Precondition.** The signed-in user has entered workout data or selected an owned record. **Outcome.** A valid change is stored or an eligible write is queued.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as WorkoutRepository
participant S as WorkoutSyncService
participant L as LocalWorkoutRepository
participant A as WorkoutEndpoints
participant D as GymTrackerDbContext
U->>R: Confirmed create, edit or deletion
R->>L: enqueueWrite(input)
alt Online
 R->>S: sync(ownerUid, manual)
 S->>A: CreateAsync, UpdateAsync or DeleteAsync
 alt Valid operation
  A->>D: Workout change, receipt and session completion link
  A-->>S: Saved workout or HTTP 204
 else Rejected
  A-->>S: Validation, ownership or operation ID error
 end
 S-->>R: UC-12 replay result
 R-->>U: Saved, deleted, pending or failed with reason
else Offline
 R-->>U: Queued locally
end
```

**Main success flow.** Every create, edit and deletion enters the queue with its own operation ID and the client-generated workout ID. Creation with an eligible `ScheduledSessionId` sets the owned session’s `CompletedWorkoutId`. Deletion clears that link and cascades to all associated `WorkoutShare` rows. The API commits each change and its receipt in one transaction.

**Alternative flows.** Offline, the change stays queued and the screen shows it as saved on device. A workout whose creation is still pending can be edited or deleted. Those operations queue behind the creation and UC-12 replays them in creation order (FR-25). A record with a queued deletion appears as pending deletion until the server acknowledges it. A missing or foreign record fails with a reason.

#### 3.2.13 UC-12 Save workout draft offline and synchronise queued operations

**Traceability.** T-06 · WBS-6.1–6.3. UT-01.

**Precondition.** There is an offline draft or a queued create, update or delete. **Outcome.** Acknowledged entries leave the queue. Unacknowledged entries remain available.

```mermaid
sequenceDiagram
actor U as Registered user
participant L as LocalWorkoutRepository
participant S as WorkoutSyncService
participant A as WorkoutEndpoints
participant D as GymTrackerDbContext
participant C as ConnectivityMonitor
U->>L: saveDraft or enqueueWrite
L-->>U: Saved on device
alt Connectivity change or app start
 C-->>S: Online
 S->>L: resetAttempts(ownerUid)
else Manual retry
 U->>S: sync(ownerUid, true)
end
S->>L: pendingWritesFor(ownerUid)
loop Until the queue is empty or replay stops
 S->>A: POST, PUT or DELETE with operation ID
 A->>D: Receipt lookup by owner and operation ID
 alt New valid operation
  A->>D: Workout change and receipt
  A-->>S: Saved result
 else Identical replay
  D-->>A: Stored response
  A-->>S: Original status and body
 else Permanent rejection
  A-->>S: HTTP 409 or validation error
 else Transient failure
  S->>S: Connection error, timeout or HTTP 5xx
 end
 alt Acknowledged
  S->>L: deleteQueuedWrite
 else Transient failure before the fifth attempt
  S->>L: recordFailedAttempt(ownerUid, operationId, error)
  S->>S: Wait 2, 4, 8 or 16 seconds and resend the same operation
 else Fifth failure or permanent rejection
  S->>L: recordFailedAttempt(ownerUid, operationId, error)
  S-->>U: Sync failed with reason and manual retry
 end
end
opt Confirmed discard after permanent rejection
 U->>L: deleteQueuedWrite(ownerUid, operationId)
 U->>S: sync(ownerUid, true)
end
```

**Main success flow.** The service replays creates, updates and deletes in the order they were queued (FR-25). Drafts remain editable outside the queue. An accepted edit replaces the stored record. The server applies writes in the order it accepts them, so a queued edit that arrives after a newer online edit still wins (FR-28).

**Alternative flows.** Each failed attempt increments `attemptCount` and records `lastError`. A transient failure is retried up to five attempts with delays of 2, 4, 8 and 16 seconds. Later operations wait behind it, which preserves order. After the fifth failure the operation stays queued with a *sync failed* status. Manual retry resends the unchanged request at once. The next connectivity change or app start resets the attempt count and resumes automatic retries (FR-26). A 409 means the operation ID was reused with a different method, workout or payload. It never signals an edit conflict. A 409 or validation error blocks later writes without automatic retry. The recovery design lets the user check server history and discard the rejected local item before replay resumes. A corrected submission receives a new operation ID. Discard leaves server data intact.

#### 3.2.14 UC-13 Browse workout history and inspect progress dashboard

**Traceability.** T-07 · WBS-7.1–7.3. UT-01.

**Precondition.** The user is signed in and has selected a history period. **Outcome.** History and the dashboard show the results for that period.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as ProgressRepository
participant A as ProgressEndpoints
participant D as GymTrackerDbContext
participant H as HistoryCache
U->>R: load(weeks)
R->>A: GetProgressAsync
alt Online
 A->>D: Owned sets and exercises
 A-->>R: ProgressData
 R->>H: write(uid, period, history)
 R-->>U: Charts and history
else Unreachable
 R->>H: read(uid, period)
 R-->>U: Cached history or retry
end
```

**Main success flow.** Completed records determine frequency. Resistance volume sums repetitions times external kilograms. The repository caches history by account and period.

**Alternative flows.** An empty period yields zero totals. Offline, show labelled cached history or offer retry.

#### 3.2.15 UC-14 Convert a natural-language workout description into an editable draft

**Traceability.** T-08 · WBS-8.1–8.3. UT-01, UT-07.

**Precondition.** The user is signed in and supplies a workout description. **Outcome.** The approved draft enters normal workout logging.

```mermaid
sequenceDiagram
actor U as Registered user
participant A as AiAdapterEndpoints
participant G as IAiProviderAdapter
participant R as WorkoutRepository
participant D as GymTrackerDbContext
U->>A: GenerateWorkoutDraftPreviewAsync
A->>D: Eligible exercise query
A->>G: GenerateStructuredAsync
alt Valid preview
 A-->>U: Draft alongside note
 opt Confirm
  U->>R: finish(edited workout)
 end
else Cancelled or failed
 A-->>U: Manual entry with original note
end
```

**Main success flow.** Confirmation passes the edited preview to UC-11.

**Alternative flows.** Discard saves nothing. Cancellation, invalid output, timeout or quota exhaustion preserves the note for manual entry.

#### 3.2.16 UC-15 Request and review an AI goal or training program proposal

**Traceability.** T-08 · WBS-8.1, WBS-8.4–8.5. UT-01, UT-07.

**Precondition.** The signed-in user requests help with a goal or program. **Outcome.** An accepted proposal is submitted to the normal save endpoint.

```mermaid
sequenceDiagram
actor U as Registered user
participant A as AiAdapterEndpoints
participant D as GymTrackerDbContext
participant G as IAiProviderAdapter
participant W as GoalsAndPreferencesEndpoints
participant P as ProgramEndpoints
U->>A: GenerateGoalSuggestionAsync or GenerateProgramProposalAsync
A->>D: Preference and catalogue query
A->>G: GenerateStructuredAsync
alt Valid proposal
 A-->>U: Editable proposal
 alt Accept goal
  U->>W: CreateGoalAsync
  W->>D: New goal
 else Accept program with disclaimer
  U->>P: CreateProgramAsync
  P->>D: New version
 else Reject
  U->>U: Proposal discarded
 end
else Provider failure
 A-->>U: Manual planning
end
```

**Main success flow.** The user reviews a goal or equipment-compatible program. FR-40 places the disclaimer beside program confirmation.

**Alternative flows.** Rejection discards the proposal. Provider failure restores manual planning.

#### 3.2.17 UC-16 Request an AI explanation of computed progress patterns

**Traceability.** T-08 · WBS-8.4–8.5. UT-01, UT-07.

**Precondition.** The signed-in user requests an explanation. **Outcome.** The explanation appears alongside the existing metrics.

```mermaid
sequenceDiagram
actor U as Registered user
participant R as ProgressRepository
participant A as AiAdapterEndpoints
participant D as GymTrackerDbContext
participant G as IAiProviderAdapter
U->>R: insight()
R->>A: GenerateProgressInsightAsync
A->>D: Owned sets and exercise categories over 60 days
alt Recent records
 A->>G: GenerateStructuredAsync
 G-->>A: Explanation or failure
 A-->>U: Explanation or notice
else Empty history
 A-->>U: Prompt to log a workout
end
```

**Main success flow.** The endpoint aggregates session counts, resistance volume and bodyweight repetitions over consecutive 30-day periods. The provider explains the differences.

**Alternative flows.** Insufficient data or provider failure leaves charts available.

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
R->>A: SendAsync
alt Eligible pair
 A->>D: Pending connection
 V->>R: respond(id, accept)
 R->>A: RespondAsync
 A->>D: Acceptance or rejection
 opt Remove accepted connection
  R->>A: RemoveAsync
  A->>D: Connection and share removal
 end
else Duplicate
 A-->>U: Request rejected
end
```

**Main success flow.** Only the recipient can accept a pending request.

**Alternative flows.** Duplicates fail. Rejection prevents connection and removal ends shared access.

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
R->>A: CreateAsync
A->>D: Ownership and friendship checks
alt Eligible
 A->>D: New share
 A-->>U: Share acknowledgement
 opt Revoke
  U->>R: revokeShare(workoutId, shareId)
  R->>A: RevokeAsync
  A->>D: RevokedAtUtc update
 end
else Ineligible
 A-->>U: Share rejected
end
```

**Main success flow.** An owner grants one friend access to a completed workout.

**Alternative flows.** An inactive connection prevents sharing. Revocation ends access.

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
R->>A: GetReceivedAsync via GET /api/shared-workouts/{shareId}
A->>D: Eligible share and workout query
alt Recipient, friendship and share are valid
    A-->>R: Workout summary projection
    R-->>U: Shared summary
else Access check fails
    A-->>U: Share unavailable
end
```

**Main success flow.** The API returns the permitted summary to its recipient.

**Alternative flows.** A different recipient, revoked share or removed friendship prevents disclosure.

### 3.3 Data Flow Diagrams

#### 3.3.1 Level 0 — Context Diagram

```mermaid
flowchart LR
 E1[Registered or prospective user E1] -->|Account, plan, workout, progress, AI and sharing requests| G((0 GymTracker))
 G -->|Results, status, metrics and proposals| E1
 E2[Friend E2] -->|Responses and shared reads| G
 G -->|Connection status and summaries| E2
 G -->|Authentication and deletion requests| E3[Identity provider E3]
 E3 -->|Identity tokens and deletion status| G
 G -->|Registration request and reminder payload| E4[Push service E4]
 E4 -->|Device token and dispatch status| G
 G -->|Minimised request| E5[AI provider E5]
 E5 -->|Structured reply or error| G
 G -->|Attestation requests and token checks| E6[Firebase App Check E6]
 E6 -->|Attestation tokens and verdicts| G
```

The boundary includes Android, local storage, the API, the worker and PostgreSQL. E1 and E2 distinguish user roles. E3 establishes identity, E4 transports notifications, E5 generates suggestions and E6 attests to the app instance.

#### 3.3.2 Level 1 — Main System Processes

Repeated identifiers denote the same process, entity or store across views.

```mermaid
flowchart LR
 P1(["1.0 Manage access"])
 E1[E1]
 E3[E3]
 E6[E6]
 D1[("D1 Accounts")]
 D7[("D7 Device storage")]
 D3[("D3 Programs")]
 D4[("D4 Sessions")]
 D5[("D5 Workouts")]
 D6[("D6 Connections and shares")]
 D8[("D8 Sync receipts")]
 E1 -->|Account actions| P1
 E3 -->|Identity tokens and deletion status| P1
 E6 -->|Attestation tokens and verdicts| P1
 D1 -->|Account state| P1
 D7 -->|Pending count| P1
 P1 -->|Session or account result| E1
 P1 -->|Authentication and deletion requests| E3
 P1 -->|Attestation requests and token checks| E6
 P1 -->|Account changes and deletion state| D1
 P1 -->|Local cleanup| D7
 P1 -->|Owned program removal| D3
 P1 -->|Session removal| D4
 P1 -->|Workout removal| D5
 P1 -->|Connection and share removal| D6
 P1 -->|Receipt removal| D8
```

```mermaid
flowchart LR
 P2(["2.0 Goals and programs"])
 E1[E1]
 D1[("D1 Accounts")]
 D2[("D2 Catalogue")]
 D3[("D3 Programs")]
 P3(["3.0 Sessions and reminders"])
 D4[("D4 Sessions")]
 E4[E4]
 E1 -->|Preferences and program requests| P2
 D1 -->|Preferences and goals| P2
 D2 -->|Exercises and templates| P2
 D3 -->|Saved versions| P2
 P2 -->|Settings and program results| E1
 P2 -->|Updated settings and goals| D1
 P2 -->|Program snapshots| D3
 E1 -->|Schedule actions| P3
 D1 -->|Preferences and device tokens| P3
 D3 -->|Version references| P3
 D4 -->|Due sessions| P3
 E4 -->|Device token and dispatch status| P3
 P3 -->|Device registration| D1
 P3 -->|Calendar and status| E1
 P3 -->|Session and reminder state| D4
 P3 -->|Registration request and reminder payload| E4
```

```mermaid
flowchart LR
 P4(["4.0 Record and sync"])
 E1[E1]
 D2[("D2 Catalogue")]
 D3[("D3 Programs")]
 D5[("D5 Workouts")]
 D7[("D7 Device storage")]
 D8[("D8 Sync receipts")]
 E1 -->|Workout change| P4
 D2 -->|Exercise references and units| P4
 D3 -->|Program version references| P4
 D4[("D4 Sessions")] <-->|Session and completion link| P4
 P4 -->|Share deletion| D6[("D6 Connections and shares")]
 D5 -->|Owned workout records| P4
 D7 -->|Saved drafts and queued changes| P4
 D8 -->|Prior operation acknowledgement| P4
 P4 -->|Workout result and sync status| E1
 P4 -->|Workout writes and deletes| D5
 P4 -->|Draft and queue updates| D7
 P4 -->|Operation receipt| D8
```

```mermaid
flowchart LR
 P5(["5.0 History and progress"])
 E1[E1]
 D2[("D2 Catalogue")]
 D3[("D3 Programs")]
 D5[("D5 Workouts")]
 D7[("D7 Device storage")]
 P6(["6.0 AI assistance"])
 D1[("D1 Accounts")]
 E5[E5]
 E1 -->|History or progress query| P5
 D2 -->|Exercise categories| P5
 D3 -->|Version details| P5
 D5 -->|Committed sets| P5
 D7 -->|Cached history| P5
 P5 -->|History and metrics| E1
 P5 -->|History cache update| D7
 D5 -->|Owned workouts and sets| P6
 E1 -->|AI request or cancellation| P6
 D1 -->|Goals and preferences| P6
 D2 -->|Catalogue references| P6
 E5 -->|Structured reply or error| P6
 P6 -->|Proposal, explanation or fallback| E1
 P6 -->|Minimised request| E5
```

```mermaid
flowchart LR
 P7(["7.0 Connections and shares"])
 E1[E1]
 E2[E2]
 D1[("D1 Accounts")]
 D5[("D5 Workouts")]
 D6[("D6 Connections and shares")]
 E1 -->|Friend and sharing actions| P7
 E2 -->|Responses and shared reads| P7
 D1 -->|Account settings| P7
 D5 -->|Completed workout| P7
 D6 -->|Friendship and share state| P7
 P7 -->|Sharing status| E1
 P7 -->|Connection status and summaries| E2
 P7 -->|Connection and share changes| D6
```

| Process | Input | Output | Stores | Requirements and cases |
|---|---|---|---|---|
| 1.0 Manage access | Credentials, attestation, account changes | Session, cleanup and deletion commands | D1, D3–D8 | FR-01–FR-09, UC-01–UC-05 |
| 2.0 Goals and programs | Settings, catalogue and version queries | Goals, templates and versions | D1–D3 | FR-10–FR-17, UC-06–UC-08 |
| 3.0 Sessions and reminders | Device tokens and calendar actions | Registration, schedule and dispatch results | D1, D3, D4 | FR-18–FR-21, UC-09–UC-10 |
| 4.0 Record and sync | Changes, references and receipts | Committed or queued results | D2–D8 | FR-22–FR-28, UC-11–UC-12 |
| 5.0 History and progress | Period and workout data | History and metrics | D2, D3, D5, D7 | FR-29–FR-35, UC-13 |
| 6.0 AI assistance | User context and workouts | Validated content or fallback | D1, D2, D5 | FR-36–FR-44, UC-14–UC-16 |
| 7.0 Connections and shares | Requests and permissions | Access changes and summaries | D1, D5, D6 | FR-45–FR-49, UC-17–UC-19 |

Process 1.0 authenticates requests and coordinates deletion across owner-specific stores. Process 2.0 combines personal preferences with catalogue data and versions each program. Process 3.0 checks due sessions against current preferences. Process 4.0 reconciles local changes with server receipts. Process 5.0 computes progress and caches history in D7. Process 6.0 computes its own metrics from D5 and D2 for AI explanations. Confirmed edits re-enter 2.0 or 4.0 through E1. Process 7.0 checks friendship and share permissions before returning a summary.

**Balance.** The seven E1 paths partition Level 0 requests and results. E2–E6 each retain their incoming and outgoing flows. Store exchanges remain internal.

#### 3.3.3 Level 2 — Record and Synchronise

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
    P41 -->|Create, update or delete with operation ID| P42
    D7 -->|Saved drafts and queued changes| P42
    P42 -->|Draft and queue updates| D7
    P42 -->|Next queued POST, PUT or DELETE| P43
    D2 -->|Exercise references and units| P43
    D3 -->|Program version references| P43
    D4[("D4 Sessions")] <-->|Session and completion link| P43
    P43 -->|Share deletion| D6[("D6 Connections and shares")]
    D5 -->|Owned workout records| P43
    P43 -->|Workout writes and deletes| D5
    D8 -->|Prior operation acknowledgement| P43
    P43 -->|Operation receipt| D8
    P43 -->|Acknowledgement, conflict or error| P42
    P42 -->|Local save or replay outcome| P44
    P43 -->|Server result or validation error| P44
    P44 -->|Workout result and sync status| E1
```

| Subprocess | Input | Output | Purpose |
|---|---|---|---|
| 4.1 Receive change | Confirmed form or deletion | Create, update or delete with an operation ID | The client identifies each change before queuing it. |
| 4.2 Manage draft and ordered replay | Draft, queue, acknowledgement or failure | Next operation, queue update and local status | Replay keeps creation order. It retries transient failures with backoff and stops at a fifth failure or a permanent rejection. |
| 4.3 Verify and apply | Create, update or delete, references, owned records and receipts | Database changes, receipt, acknowledgement or error | The API checks ownership, detects replays and applies accepted edits as last-write-wins. |
| 4.4 Report outcome | Local status or server result | Workout result and sync status | The result distinguishes local and server saves. |

**Balance.** The E1 change enters 4.1 and the result leaves 4.4. Process 4.2 reads and updates D7. Process 4.3 reads D2 and D3, updates D4–D6 and exchanges receipts with D8. These are exactly the external flows of 4.0.

#### DFD Updates from Requirements Analysis

| View | Change and rationale | Traceability |
|---|---|---|
| Levels 0 and 1 | E6 makes application attestation explicit. | CMP-02 |
| 1.0 | Deletion reaches dependent records and local copies. | FR-09 |
| 5.0 | D7 device storage supplies offline history. | NFR-09 |
| 4.0 and Level 2 | Creates, edits and deletions all pass through the device queue and leave a receipt, so a deletion can be queued offline. | FR-24, FR-25, FR-27, CMP-06, CMP-07 |

## 4. References

- The [Project Plan](https://github.com/kececi24/GymTracker/blob/main/docs/Project_Plan.md) defines tasks and deliverables. The [Requirements Specification](https://github.com/kececi24/GymTracker/blob/0ca13c2/docs/Requirements_Specification.md) defines requirements and cases. The [Requirements Analysis](https://github.com/kececi24/GymTracker/blob/0e5a9c1/docs/Requirements_Analysis.md) supplies the original data flows.
- The [API reference](https://github.com/kececi24/GymTracker/blob/97703d5/docs/API_Reference.md) documents routes and response formats. The [deletion checklist](https://github.com/kececi24/GymTracker/blob/97703d5/docs/Account_Deletion_And_Release_Checklist.md) describes account erasure and recovery controls.
- The [provider decision record](https://github.com/kececi24/GymTracker/blob/97703d5/docs/AI_Provider_Feasibility.md) records model selection, quota and data handling.
