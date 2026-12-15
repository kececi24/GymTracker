# Graph Report - Project  (2026-12-15)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 5686 nodes · 11620 edges · 230 communities (162 shown, 68 thin omitted)
- Extraction: 94% EXTRACTED · 6% INFERRED · 0% AMBIGUOUS · INFERRED: 728 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9d402291`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Community 1
- Community 2
- Community 3
- Community 4
- Community 5
- Community 6
- Community 7
- Community 8
- Community 9
- Community 10
- Community 11
- Community 12
- Community 13
- Community 14
- Community 15
- Community 16
- Community 17
- Community 18
- Community 19
- Community 20
- Community 21
- Community 22
- Community 23
- Community 24
- Community 25
- Community 26
- Community 27
- Community 28
- Community 29
- Community 30
- Community 31
- Community 32
- Community 33
- Community 34
- Community 35
- Community 36
- Community 37
- Community 38
- Community 39
- Community 40
- Community 41
- Community 42
- Community 43
- Community 44
- Community 45
- Community 46
- Community 47
- Community 48
- Community 49
- Community 50
- Community 51
- Community 52
- Community 53
- Community 54
- Community 55
- Community 56
- Community 57
- Community 58
- Community 59
- Community 60
- Community 61
- Community 62
- Community 63
- Community 64
- Community 65
- Community 66
- Community 67
- Community 68
- Community 69
- Community 70
- Community 71
- Community 72
- Community 73
- Community 74
- Community 75
- Community 76
- Community 77
- Community 78
- Community 79
- Community 80
- Community 81
- Community 82
- Community 83
- Community 84
- Community 85
- Community 86
- Community 87
- Community 88
- Community 89
- Community 90
- Community 91
- Community 92
- Community 93
- Community 94
- Community 95
- Community 96
- Community 97
- Community 98
- Community 99
- Community 100
- Community 101
- Community 102
- Community 103
- Community 104
- Community 105
- Community 106
- Community 107
- Community 108
- Community 109
- Community 110
- Community 111
- Community 112
- Community 113
- Community 114
- Community 115
- Community 116
- Community 117
- Community 118
- Community 119
- Community 120
- Community 121
- Community 122
- Community 123
- Community 124
- Community 125
- Community 126
- Community 127
- Community 128
- Community 129
- Community 130
- Community 131
- Community 132
- Community 133
- Community 134
- Community 135
- Community 136
- Community 137
- Community 138
- Community 139
- Community 140
- Community 141
- Community 142
- Community 143
- Community 144
- Community 145
- Community 146
- Community 147
- Community 148
- Community 149
- Community 150
- Community 151
- Community 152
- Community 153
- Community 154
- Community 155
- Community 156
- Community 157
- Community 158
- Community 159
- Community 160
- Community 161
- Community 162
- Community 163
- Community 165
- Community 166
- Community 167
- Community 168
- Community 169
- Community 170
- Community 171
- Community 172
- Community 173
- Community 174
- Community 175
- Community 176
- Community 177
- Community 178
- Community 179
- Community 180
- Community 181
- Community 182
- Community 183
- Community 184
- Community 185
- Community 186
- Community 187
- Community 188
- Community 189
- Community 190
- Community 191
- Community 192
- Community 193
- Community 194
- Community 195
- Community 196
- Community 197
- Community 198
- Community 199
- Community 200
- Community 201
- Community 202
- Community 203

## God Nodes (most connected - your core abstractions)
1. `GymTrackerDbContext` - 173 edges
2. `b()` - 90 edges
3. `ApiErrorResponse` - 80 edges
4. `GymTracker.Api.Data` - 66 edges
5. `q()` - 63 edges
6. `_` - 56 edges
7. `UserAccount` - 50 edges
8. `ProgramEndpointsTests` - 37 edges
9. `GymTracker.Api.Data.Migrations` - 36 edges
10. `GymTracker.Api.Endpoints` - 33 edges

## Surprising Connections (you probably didn't know these)
- `GymTracker.Api.Tests` --references--> `Microsoft.NET.Sdk`  [EXTRACTED]
  backend/GymTracker.Api.Tests/GymTracker.Api.Tests.csproj → scripts/wbs-11.7/load-client/LoadClient.csproj
- `build` --references--> `authControllerProvider`  [EXTRACTED]
  mobile/lib/features/auth/email_verification_screen.dart → mobile/lib/features/auth/auth_controller.dart
- `_resendEmail` --references--> `authControllerProvider`  [EXTRACTED]
  mobile/lib/features/auth/email_verification_screen.dart → mobile/lib/features/auth/auth_controller.dart
- `_signOut` --references--> `authControllerProvider`  [EXTRACTED]
  mobile/lib/features/auth/email_verification_screen.dart → mobile/lib/features/auth/auth_controller.dart
- `AccountDeletionService` --references--> `IAuthEmailSender`  [EXTRACTED]
  backend/GymTracker.Api/AccountDeletion/AccountDeletionService.cs → backend/GymTracker.Api/Auth/FirebaseAuthEmailAdminClient.cs

## Import Cycles
- None detected.

## Communities (230 total, 68 thin omitted)

### Community 1 - "Community 1"
Cohesion: 0.04
Nodes (30): InitialAccounts, IdentityCatalogueAndPrograms, WorkoutRecords, ScheduledSessions, WorkoutSyncOperations, JointWorkoutInvitations, PublicProgramSharing, ProgressPhotos (+22 more)

### Community 2 - "Community 2"
Cohesion: 0.02
Nodes (93): _auth, bestLoadKg, bestRepetitions, bestStreakDays, bodyMap, BodyMapGroup, bodyweightRepetitions, bodyweightReps (+85 more)

### Community 3 - "Community 3"
Cohesion: 0.02
Nodes (84): workoutSyncStateProvider, accent, _actionInFlight, _apply, bars, build, closeDetail, color (+76 more)

### Community 4 - "Community 4"
Cohesion: 0.03
Nodes (73): _actionButton, _addExercise, _addSet, asNew, build, _buildWorkout, _catalogue, _coachAvailable (+65 more)

### Community 5 - "Community 5"
Cohesion: 0.06
Nodes (25): AuthEmailRateLimiter, RateLimitDecision, BodyMapMuscle, BodyMapResponse, ExerciseMetric, HistorySet, HomeConsistency, HomeDailyActivity (+17 more)

### Community 6 - "Community 6"
Cohesion: 0.03
Nodes (77): an(), aQ(), aY(), b(), b0(), b8(), bg(), bn() (+69 more)

### Community 7 - "Community 7"
Cohesion: 0.03
Nodes (70): authStateChanges, bodyMap, buildTestApp, _controller, currentOnline, _currentUser, currentWeekBodyMap, _customSummary (+62 more)

### Community 8 - "Community 8"
Cohesion: 0.04
Nodes (60): _, actualTableName, _alias, aliasedName, allSchemaEntities, allTables, attachedDatabase, _attemptCountMeta (+52 more)

### Community 9 - "Community 9"
Cohesion: 0.04
Nodes (50): build, StartupScreen, age, AgeStepScreen, build, onAgeChanged, scale, build (+42 more)

### Community 10 - "Community 10"
Cohesion: 0.06
Nodes (66): $0(), $1(), $2(), a1(), a2(), a3(), aJ(), bA() (+58 more)

### Community 11 - "Community 11"
Cohesion: 0.07
Nodes (17): FirebaseAuthConstants, GoalSuggestion, GymStoryReviewProposal, ProgressInsight, CoachReply, DeviceRegistrationRequest, RespondToFriendRequest, SendFriendRequest (+9 more)

### Community 12 - "Community 12"
Cohesion: 0.06
Nodes (34): AiAdapterResult, AiBudgetTracker, AiFailureReason, Cancelled, Disabled, InputTooLarge, MalformedOutput, None (+26 more)

### Community 13 - "Community 13"
Cohesion: 0.04
Nodes (60): _CompactKpiRow, ConsistencyCard, _DayPill, HomeSmartBanners, ThisWeekActivityCard, TodayWorkoutCard, WeeklyBentoRow, _BodyweightSummaryCard (+52 more)

### Community 14 - "Community 14"
Cohesion: 0.03
Nodes (52): action, build, ComingSoonView, icon, message, showComingSoonSnackBar, title, actionKey (+44 more)

### Community 15 - "Community 15"
Cohesion: 0.03
Nodes (52): _confirmResumeExistingGrants, _continueToSharing, createState, _dontShowAgain, _error, _explanationDismissedThisOpen, _friendLabel, _friends (+44 more)

### Community 16 - "Community 16"
Cohesion: 0.03
Nodes (56): activeUid, attempted, _cancelRetryTimer, client, completer, connectivityMonitor, _connectivitySubscription, copyWith (+48 more)

### Community 17 - "Community 17"
Cohesion: 0.10
Nodes (11): ClaimsPrincipalOwnershipExtensions, GymTrackerDbContext, CoachEndpoints, DeviceTokenEndpoints, FriendEndpoints, ProgressEndpoints, ReceivedWorkoutResponse, WorkoutShareEndpoints (+3 more)

### Community 18 - "Community 18"
Cohesion: 0.03
Nodes (57): abs, clamped, _cleanTick, computeNiceYAxisTicks, computeRangeYAxisTicks, count, countStride, exponent (+49 more)

### Community 19 - "Community 19"
Cohesion: 0.03
Nodes (53): accent, _age, child, createState, date, _deleting, _displayName, dispose (+45 more)

### Community 20 - "Community 20"
Cohesion: 0.09
Nodes (9): AiWorkoutDraftPreviewRequest, ExerciseDto, ProgramTemplateDto, GoalsAndPreferencesValidatorTests, ProgramEndpointsTests, BlankMuscleGroupFilters, InvalidExerciseIds, InvalidTemplateIds (+1 more)

### Community 21 - "Community 21"
Cohesion: 0.04
Nodes (55): ao(), au(), aw(), az(), be(), bj(), bk(), bm() (+47 more)

### Community 22 - "Community 22"
Cohesion: 0.04
Nodes (50): progressRepositoryProvider, _deleteWorkout, _editWorkout, _reloadPendingWorkouts, _retryPending, _bodyGender, _bodyGenderOverridden, _bodyMap (+42 more)

### Community 23 - "Community 23"
Cohesion: 0.14
Nodes (7): ApiErrorResponse, AvatarResponse, GoalsAndPreferencesEndpoints, UserGoalResponse, UserPreferencesResponse, ProgramEndpoints, ProgramPublicationResponse

### Community 24 - "Community 24"
Cohesion: 0.04
Nodes (46): active, baselineColor, build, _buildBars, consistency, _Delta, fillBottom, fillTop (+38 more)

### Community 25 - "Community 25"
Cohesion: 0.05
Nodes (45): didChangeAppLifecycleState, devicePushServiceProvider, build, workoutSyncServiceProvider, WorkoutSyncState, WorkoutSyncStateNotifier, accountDeletedNotice, _actionInFlight (+37 more)

### Community 26 - "Community 26"
Cohesion: 0.08
Nodes (9): ReviewGymStoryRequest, CompleteOnboardingRequest, UpdateProfileRequest, PhotoInput, PhotoResponse, AuthorizationNegativeMatrixTests, DeviceTokenEndpointsTests, IdentityAndProfileTests (+1 more)

### Community 27 - "Community 27"
Cohesion: 0.04
Nodes (45): _activePose, _aligned, _brightness, build, _collage, _collageKey, _compare, createState (+37 more)

### Community 28 - "Community 28"
Cohesion: 0.04
Nodes (49): apiType, bodyGenderFromBackend, cmFromFeetAndInches, contains, defaultTemplate, description, equipmentBackendValue, equipmentIdsFromBackend (+41 more)

### Community 29 - "Community 29"
Cohesion: 0.05
Nodes (43): goalsPreferencesRepositoryProvider, aiSuggestion, build, child, createState, defaultPrimary, _deleteGoal, dispose (+35 more)

### Community 30 - "Community 30"
Cohesion: 0.04
Nodes (44): age, applyDraft, bodyWeight, buildCompletedProfile, canContinue, canGoBack, copyWith, editComplete (+36 more)

### Community 31 - "Community 31"
Cohesion: 0.04
Nodes (40): backLabel, build, _choice, createState, data, _defaultUnavailableMessage, _gender, initialGender (+32 more)

### Community 32 - "Community 32"
Cohesion: 0.05
Nodes (36): accent, build, GymHeroBackdrop, _HeroGridPainter, paint, shouldRepaint, showAccentGlow, _MusclePainter (+28 more)

### Community 33 - "Community 33"
Cohesion: 0.05
Nodes (38): _AuthUnavailableException, apiClient, _auth, AuthCancelled, AuthFailure, AuthRepository, authStateChanges, currentUser (+30 more)

### Community 34 - "Community 34"
Cohesion: 0.05
Nodes (42): active, activeSetIndex, allowCompletion, build, completed, controller, createState, decimal (+34 more)

### Community 35 - "Community 35"
Cohesion: 0.05
Nodes (38): _authOptions, _cachedId, client, _defaultGetAuthToken, _defaultRead, _defaultWrite, _detectPlatform, DeviceIdStore (+30 more)

### Community 36 - "Community 36"
Cohesion: 0.05
Nodes (39): AccountDeletionAuditLog, ActorType, AuthProvider, CompletedAtUtc, DbErasedAtUtc, DeletionId, EmailHash, ErasureManifestJson (+31 more)

### Community 38 - "Community 38"
Cohesion: 0.05
Nodes (33): authStateChanges, bodyMap, bodyMapUnavailable, brightness, _controller, _currentUser, dispose, emitUser (+25 more)

### Community 39 - "Community 39"
Cohesion: 0.05
Nodes (40): PlanRepository, FakePlanRepository, _AccountPlanRepository, authStateChanges, backend, _counter, create, createSession (+32 more)

### Community 40 - "Community 40"
Cohesion: 0.07
Nodes (31): AuthEmailRateLimit, ExpiresAtUtc, Kind, LimitKey, RequestMsJson, UpdatedAtUtc, AuthEmailRateLimitConfiguration, DeviceToken (+23 more)

### Community 41 - "Community 41"
Cohesion: 0.18
Nodes (3): PostgresApiCollection, GymTracker.Api.Notifications, GymTracker.Api.Tests

### Community 42 - "Community 42"
Cohesion: 0.05
Nodes (40): build, depends_on, environment, image, ports, context, dockerfile, condition (+32 more)

### Community 43 - "Community 43"
Cohesion: 0.05
Nodes (35): FriendSharingRepository, _AccountFriendSharingRepository, authStateChanges, currentUser, failPrefUpdate, failShare, friends, _FriendSharingServer (+27 more)

### Community 44 - "Community 44"
Cohesion: 0.13
Nodes (10): AiStructuredRequest, IAiProviderAdapter, AiAdapterEndpoints, AiWorkoutDraftErrorResponse, AiWorkoutDraftPreviewResponse, PlanningProfile, ProgressMetrics, AiPlanningError (+2 more)

### Community 45 - "Community 45"
Cohesion: 0.05
Nodes (39): JointWorkoutInvitations, UserAccounts, UserAccount, Age, AiInternalReview, AiInternalReviewUpdatedAtUtc, AllowFriendRequests, AllowWorkoutSharing (+31 more)

### Community 46 - "Community 46"
Cohesion: 0.05
Nodes (30): SessionResponse, apiHealthProvider, client, configured, resolveApiBaseUrl, response, acknowledgeGymStoryViewed, client (+22 more)

### Community 47 - "Community 47"
Cohesion: 0.05
Nodes (37): apiClientProvider, _auth, _available, build, _client, CoachChatScreen, _CoachChatScreenState, _composer (+29 more)

### Community 48 - "Community 48"
Cohesion: 0.05
Nodes (32): a, b, _compactPhone, darker, ensureVisible, enterText, _expectContrast, _expectMinTouchTarget (+24 more)

### Community 49 - "Community 49"
Cohesion: 0.17
Nodes (3): FriendConnectionResponse, FriendSharingEndpointsTests, WholeProductIntegrationTests

### Community 50 - "Community 50"
Cohesion: 0.06
Nodes (32): RadarChart, ProgressData, ProgressRepository, CustomProgressRepository, deleteCalls, deleteWorkout, EmptyProgressRepository, failDelete (+24 more)

### Community 51 - "Community 51"
Cohesion: 0.08
Nodes (36): build, GymTrackerApp, _GymTrackerAppState, initState, _showAccountDeletedDialog, authControllerProvider, AuthScreen, _AuthScreenState (+28 more)

### Community 52 - "Community 52"
Cohesion: 0.05
Nodes (36): bodyGender, _BodyGenderToggle, bodyMap, bodyMapUnavailable, build, _buildDualMuscleMap, createState, data (+28 more)

### Community 53 - "Community 53"
Cohesion: 0.05
Nodes (35): homeProgressMetrics, homeWeekActivity, homeWorkouts, activity, borderColor, build, centerLabel, child (+27 more)

### Community 54 - "Community 54"
Cohesion: 0.09
Nodes (3): MainActivity, EventChannel.StreamHandler, ConnectivityManager.NetworkCallback

### Community 55 - "Community 55"
Cohesion: 0.05
Nodes (35): _acceptNavigation, back, beginEdit, describeOnboardingSaveError, dispose, _disposed, _draftStore, _goalsPreferencesRepository (+27 more)

### Community 56 - "Community 56"
Cohesion: 0.05
Nodes (37): dependencies, dio, drift, drift_flutter, firebase_app_check, firebase_auth, firebase_core, firebase_messaging (+29 more)

### Community 57 - "Community 57"
Cohesion: 0.11
Nodes (10): AccountDeletionMaintenanceService, AuthEmailRateLimitCleanupService, AuthEmailRateLimitStore, PasswordResetReservation, FcmReminderService, FcmSendOutcome, PermanentTokenFailure, Sent (+2 more)

### Community 58 - "Community 58"
Cohesion: 0.05
Nodes (28): acknowledgedStoryCount, acknowledgeGymStoryViewed, completeOnboarding, createGoal, deleteGoal, failGoalSuggestion, failLoads, FakeLegalUrlLauncher (+20 more)

### Community 59 - "Community 59"
Cohesion: 0.06
Nodes (32): build, _calendar, _calendarCard, _calendarLegend, createState, _day, _defaultReminderLeadMinutes, _edit (+24 more)

### Community 60 - "Community 60"
Cohesion: 0.06
Nodes (31): attemptCount, clearAccountData, createdAt, database, deleteDraft, deleteQueuedWrite, draftId, draftsFor (+23 more)

### Community 61 - "Community 61"
Cohesion: 0.07
Nodes (28): createState, dispose, _emailController, initialEmail, initState, _sendResetEmail, build, canSend (+20 more)

### Community 62 - "Community 62"
Cohesion: 0.08
Nodes (27): ProgramVersions, TrainingPrograms, ProgramVersion, CreatedAtUtc, Description, Exercises, Id, Name (+19 more)

### Community 63 - "Community 63"
Cohesion: 0.06
Nodes (31): accent, amber, background, base, buildGymTheme, card, chip, colors (+23 more)

### Community 64 - "Community 64"
Cohesion: 0.06
Nodes (19): onboardingDraftStoreProvider, build, _buildStepScreen, _controller, createState, currentTheme, didChangeAppLifecycleState, dispose (+11 more)

### Community 65 - "Community 65"
Cohesion: 0.06
Nodes (28): authorizationStatus, close, data, emitToken, failDelete, _FakeHttpAdapter, fetch, getAuthorizationStatus (+20 more)

### Community 66 - "Community 66"
Cohesion: 0.06
Nodes (28): BodyGender, BodySide, box, build, colorsBySlug, createState, gender, _handleTap (+20 more)

### Community 67 - "Community 67"
Cohesion: 0.16
Nodes (5): AiFeatureEndpointsTests, DraftProposal, DraftSet, WorkoutPreviewResponse, WorkoutSet

### Community 68 - "Community 68"
Cohesion: 0.06
Nodes (31): _auth, _client, displayName, enabled, exerciseCount, fallback, FriendConnection, friendDisplayName (+23 more)

### Community 69 - "Community 69"
Cohesion: 0.06
Nodes (29): _back, _browse, build, color, createState, _detail, dispose, _filter (+21 more)

### Community 70 - "Community 70"
Cohesion: 0.07
Nodes (23): OnboardingState, build, onBeginEdit, onSelectReminderLead, onSelectTheme, scale, state, SummaryStepScreen (+15 more)

### Community 71 - "Community 71"
Cohesion: 0.22
Nodes (7): UserProfileResponse, ProgramDetailResponse, ProgramExerciseInput, ProgramSummaryResponse, UpsertProgramRequest, ProgramPublicationRequest, ProgramSharingEndpointsTests

### Community 72 - "Community 72"
Cohesion: 0.15
Nodes (4): Program, AdversarialAiInputTests, FoundationTests, PostgresApiFactory

### Community 73 - "Community 73"
Cohesion: 0.06
Nodes (29): BodyDetailsStepScreen, bodyWeight, build, heightCm, heightFeet, heightInches, heightUnit, _imperialHeightBoxes (+21 more)

### Community 74 - "Community 74"
Cohesion: 0.07
Nodes (26): LocalWorkoutRepository, WorkoutSyncService, _auth, authOptions, client, deleteDraft, deleteWorkout, dispose (+18 more)

### Community 75 - "Community 75"
Cohesion: 0.07
Nodes (23): _BrandHeader, createState, dispose, _emailController, _formKey, initialRegistering, isBusy, _isRegistering (+15 more)

### Community 76 - "Community 76"
Cohesion: 0.10
Nodes (30): a4(), a5(), ak(), aV(), b1(), bC(), bf(), bU() (+22 more)

### Community 77 - "Community 77"
Cohesion: 0.08
Nodes (21): Exercise, Category, DefaultEquipment, Description, Id, Name, PrimaryMuscleGroup, Exercises (+13 more)

### Community 78 - "Community 78"
Cohesion: 0.07
Nodes (18): blob, deleteSavedCollage, saveCollage, url, authorization, close, fetch, _jsonResponse (+10 more)

### Community 79 - "Community 79"
Cohesion: 0.07
Nodes (12): ProfileRepository, FakeProfileRepository, completeOnboarding, errorToThrow, lastPayload, main, _memoryDraftStore, reviewedStories (+4 more)

### Community 80 - "Community 80"
Cohesion: 0.08
Nodes (22): AnimatedGymTrackerBrand, _AnimatedGymTrackerBrandState, _AnimatedLogo, _AnimatedTitle, asset, build, compact, createState (+14 more)

### Community 81 - "Community 81"
Cohesion: 0.11
Nodes (10): FirebaseAuthenticationHandler, FirebaseTokenVerifier, IFirebaseTokenVerifier, TokenVerificationResult, TokenVerificationStatus, Expired, Invalid, Missing (+2 more)

### Community 82 - "Community 82"
Cohesion: 0.08
Nodes (19): localWorkoutRepositoryProvider, WorkoutRepository, main, _RichWorkoutRepository, main, main, ConfigurableWorkoutRepository, main (+11 more)

### Community 83 - "Community 83"
Cohesion: 0.08
Nodes (24): allowFriendRequests, allowWorkoutSharing, apiValue, availableEquipment, copyWith, defaultReminderLeadMinutes, displayLabel, displayTimezone (+16 more)

### Community 84 - "Community 84"
Cohesion: 0.11
Nodes (24): AuthEntryFlow, _AuthEntryFlowState, _HomeHero, _HomeHeroState, _EditSetDialog, _EditSetDialogState, GymStoryEditor, _GymStoryEditorState (+16 more)

### Community 85 - "Community 85"
Cohesion: 0.08
Nodes (25): FriendConnections, WorkoutShares, FriendConnection, FirstUid, FirstUser, Id, RequestedAtUtc, RequestedByFirst (+17 more)

### Community 86 - "Community 86"
Cohesion: 0.08
Nodes (22): acceptLabel, AiRequestSheet, _AiRequestSheetState, build, _cancel, _cancelToken, _confirm, _controller (+14 more)

### Community 87 - "Community 87"
Cohesion: 0.09
Nodes (11): main, openProfileDeleteSheet, main, signInWithEmail, main, main, openSignIn, pumpApp (+3 more)

### Community 88 - "Community 88"
Cohesion: 0.14
Nodes (4): IFirebaseAppCheckVerifier, AuthEmailEndpoints, PasswordResetResponse, VerificationEmailResponse

### Community 89 - "Community 89"
Cohesion: 0.11
Nodes (8): Endpoint, Endpoints, EndpointStats, HostInfo, JsonOptions, LoadResult, Sample, Stats

### Community 90 - "Community 90"
Cohesion: 0.13
Nodes (4): FirebaseAdminAuthEmailClient, IsConfigured, IFirebaseAccountAdminClient, IsConfigured

### Community 91 - "Community 91"
Cohesion: 0.09
Nodes (4): AccountDeletionAuditListResponse, AccountDeletionEndpoints, AccountDeletionErrorResponse, AccountDeletionIntegrityResponse

### Community 93 - "Community 93"
Cohesion: 0.29
Nodes (3): WorkoutResponse, WorkoutEndpointsTests, WorkoutSetInput

### Community 94 - "Community 94"
Cohesion: 0.09
Nodes (17): ConnectivityMonitor, connectivityMonitorProvider, _controller, dispose, _disposed, _eventChannel, isOnline, _lastKnownOnline (+9 more)

### Community 95 - "Community 95"
Cohesion: 0.10
Nodes (21): SyncRunResult, AccountDeletionResult, AuthUser, colorRole, label, MuscleColorRole, MuscleFocusValue, muscles (+13 more)

### Community 96 - "Community 96"
Cohesion: 0.20
Nodes (8): FirebaseAuthUserInfo, IFirebaseAuthEmailAdminClient, AuthEmailEndpointsTests, FakeAuthEmailSender, Sent, FakeFirebaseAuthEmailAdminClient, UsersByEmail, UsersByUid

### Community 97 - "Community 97"
Cohesion: 0.22
Nodes (4): CoachSendRequest, CoachEndpointsTests, Conversation, SendError

### Community 98 - "Community 98"
Cohesion: 0.09
Nodes (11): createState, dispose, _fallbackDisplayName, _loadAccountGate, _loadedProfile, _loadingProfile, _navigatorKey, _profileUid (+3 more)

### Community 99 - "Community 99"
Cohesion: 0.15
Nodes (7): AppCheckVerificationResult, FirebaseAppCheckVerifier, FirebaseAuthOptions, AllowDevelopmentTokens, ProjectId, VerifySignatureAndRevocation, StubHttpClientFactory

### Community 100 - "Community 100"
Cohesion: 0.16
Nodes (12): IAuthEmailSender, AccountDeletionAuditRecordResponse, AccountDeletionVerificationResponse, VerifyAccountDeletionRequest, AccountDeletionTests, RecordingAuthEmailSender, Sent, RecordingFirebaseAccountAdminClient (+4 more)

### Community 101 - "Community 101"
Cohesion: 0.19
Nodes (6): StubHttpMessageHandler, StubHttpMessageHandler, FcmReminderDispatchTests, FcmTestHandler, MessageCount, FcmTestHttpClientFactory

### Community 103 - "Community 103"
Cohesion: 0.10
Nodes (8): AvatarWebpEncoder, _channel, compressToWebp, initializeApp, main, android, DefaultFirebaseOptions, web

### Community 104 - "Community 104"
Cohesion: 0.10
Nodes (13): build, email, EmailSentScreen, _AuthEntryStep, build, createState, EntryScreen, onCreateAccount (+5 more)

### Community 105 - "Community 105"
Cohesion: 0.10
Nodes (20): CatalogSeedData, ProgramTemplateExercises, ProgramTemplates, ProgramTemplate, Description, Exercises, Id, Name (+12 more)

### Community 106 - "Community 106"
Cohesion: 0.10
Nodes (19): accent, calories, category, date, description, exerciseIds, fromApi, id (+11 more)

### Community 107 - "Community 107"
Cohesion: 0.15
Nodes (6): AuthEmailKind, AccountDeleted, ResetPassword, VerifyEmail, AuthEmailTemplates, AuthEmailUnitTests

### Community 108 - "Community 108"
Cohesion: 0.12
Nodes (18): CoachConversation, CreatedAtUtc, Id, Messages, OwnerUid, UpdatedAtUtc, CoachConversationConfiguration, CoachMessage (+10 more)

### Community 109 - "Community 109"
Cohesion: 0.18
Nodes (4): AccountDeletionAuditHasher, AccountDeletionOutcome, AccountDeletionReceiptResponse, AccountDeletionService

### Community 110 - "Community 110"
Cohesion: 0.15
Nodes (12): AuthEmailDeliveryException, Code, AuthEmailOptions, ActionPageUrl, EnforceAppCheck, FirebaseProjectNumber, FirebaseServiceAccountJson, From (+4 more)

### Community 111 - "Community 111"
Cohesion: 0.12
Nodes (18): WorkoutRecords, WorkoutSets, WorkoutRecord, CreatedAtUtc, Id, OwnerUid, PerformedAtUtc, ProgramVersionId (+10 more)

### Community 112 - "Community 112"
Cohesion: 0.11
Nodes (13): deleteSavedCollage, dir, path, saveCollage, clear, _defaultDelete, _defaultRead, _defaultWrite (+5 more)

### Community 113 - "Community 113"
Cohesion: 0.11
Nodes (17): build, color, createState, DashboardBottomNavigationBar, DashboardNavIcon, destinations, filled, _focused (+9 more)

### Community 114 - "Community 114"
Cohesion: 0.11
Nodes (10): build, createState, _homeKey, onThemeChanged, _planKey, _profileKey, _progressKey, _selectedIndex (+2 more)

### Community 115 - "Community 115"
Cohesion: 0.11
Nodes (16): copyWith, date, empty, fat, fromJson, imageData, isSaved, keepImage (+8 more)

### Community 116 - "Community 116"
Cohesion: 0.12
Nodes (19): a7(), ab(), am(), b5(), b6(), b7(), bo(), dT() (+11 more)

### Community 117 - "Community 117"
Cohesion: 0.11
Nodes (14): build, _checking, _checkVerified, createState, didChangeAppLifecycleState, dispose, initState, _pollTimer (+6 more)

### Community 118 - "Community 118"
Cohesion: 0.24
Nodes (3): JointWorkoutInvitationStatus, UserAccountPersistence, GymTracker.Api.Data

### Community 121 - "Community 121"
Cohesion: 0.26
Nodes (3): ScheduledSessionResponse, SchedulingEndpoints, ProfileReminderSettings

### Community 122 - "Community 122"
Cohesion: 0.12
Nodes (17): with, channel, distribution, dotnet-version, exit-code, flutter-version, if-no-files-found, image-ref (+9 more)

### Community 123 - "Community 123"
Cohesion: 0.12
Nodes (14): clear, deadlineFor, _deadlineMs, _defaultDelete, _defaultRead, _defaultWrite, _fileName, hydrate (+6 more)

### Community 124 - "Community 124"
Cohesion: 0.12
Nodes (13): Options, BaseUrl, DurationSeconds, Mode, OutputDirectory, SeedConcurrency, SessionsPerUser, SetsPerWorkout (+5 more)

### Community 125 - "Community 125"
Cohesion: 0.15
Nodes (14): GymTracker.Api, net10.0, GymTracker.Api.Tests, FirebaseAdmin (3.7.1), Microsoft.AspNetCore.Mvc.Testing (10.0.14), Microsoft.AspNetCore.OpenApi (10.0.14), Microsoft.EntityFrameworkCore.Design (10.0.14), Microsoft.EntityFrameworkCore.Relational (10.0.14) (+6 more)

### Community 126 - "Community 126"
Cohesion: 0.29
Nodes (5): UpdateAvatarRequest, UpdatePreferencesRequest, UpsertGoalRequest, ScheduleSessionRequest, GoalsAndPreferencesEndpointsTests

### Community 127 - "Community 127"
Cohesion: 0.13
Nodes (13): DevicePushService, _auth, cancel, client, create, _localIso, move, programs (+5 more)

### Community 128 - "Community 128"
Cohesion: 0.13
Nodes (14): description, label, options, placeholder, body, attributes, id, type (+6 more)

### Community 129 - "Community 129"
Cohesion: 0.13
Nodes (14): description, label, options, placeholder, body, attributes, id, type (+6 more)

### Community 131 - "Community 131"
Cohesion: 0.24
Nodes (10): Assert-DockerAvailable(), Get-MigrationState(), Get-TableNames(), Get-TableStats(), Invoke-Docker(), Invoke-DockerChecked(), Invoke-Native(), Invoke-Psql() (+2 more)

### Community 132 - "Community 132"
Cohesion: 0.17
Nodes (12): ScheduledSessions, ScheduledSession, CancelledAtUtc, CompletedWorkoutId, DisplayTimezone, Id, OwnerUid, ProgramVersionId (+4 more)

### Community 133 - "Community 133"
Cohesion: 0.18
Nodes (12): applyLanguage(), descriptionMeta, english, homeLink, languageToggle, menuToggle, navigation, themeMeta (+4 more)

### Community 134 - "Community 134"
Cohesion: 0.18
Nodes (11): TransformationPhotos, TransformationPhotoRecord, FatPercent, ImageBytes, OwnerUid, Pose, Score, Slot (+3 more)

### Community 135 - "Community 135"
Cohesion: 0.17
Nodes (12): UserGoals, UserGoal, CreatedAtUtc, GoalType, Id, IsActive, IsPrimary, OwnerUid (+4 more)

### Community 136 - "Community 136"
Cohesion: 0.18
Nodes (12): a0(), a6(), ap(), b_(), co(), dL(), dr(), fq() (+4 more)

### Community 137 - "Community 137"
Cohesion: 0.18
Nodes (10): AccountDeletionOptions, AllowLocalStubFirebaseDeletion, AuditHmacKey, ComplianceApiKey, EnforceRecentReauth, PolicyVersion, PrivacyPolicyUrl, ReauthMaxAgeSeconds (+2 more)

### Community 138 - "Community 138"
Cohesion: 0.27
Nodes (4): ProgramImportResponse, ProgramSharingEndpoints, SharedProgramPageResponse, SharedProgramSummaryResponse

### Community 139 - "Community 139"
Cohesion: 0.18
Nodes (11): env, runs-on, POSTGRES_DB, POSTGRES_PASSWORD, POSTGRES_USER, compose, env, image (+3 more)

### Community 140 - "Community 140"
Cohesion: 0.18
Nodes (8): kFemaleBackBox, kFemaleBackPaths, kFemaleFrontBox, kFemaleFrontPaths, kMaleBackBox, kMaleBackPaths, kMaleFrontBox, kMaleFrontPaths

### Community 141 - "Community 141"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 142 - "Community 142"
Cohesion: 0.29
Nodes (3): FailAfterWorkoutWriteInterceptor, WriteExecuted, InjectedWorkoutWriteException

### Community 143 - "Community 143"
Cohesion: 0.20
Nodes (9): environment, Ai__ApiKey, Ai__Enabled, Ai__ModelId, Ai__UseStub, FirebaseAuth__AllowDevelopmentTokens, FirebaseAuth__ProjectId, services (+1 more)

### Community 144 - "Community 144"
Cohesion: 0.20
Nodes (10): aA(), ac(), aD(), bx(), cI(), fT(), geF(), lp() (+2 more)

### Community 145 - "Community 145"
Cohesion: 0.22
Nodes (8): jobs, name, on, pull_request, push, permissions, contents, branches

### Community 146 - "Community 146"
Cohesion: 0.39
Nodes (9): steps, steps, steps, id, if, name, run, shell (+1 more)

### Community 147 - "Community 147"
Cohesion: 0.33
Nodes (5): Get-ComposeNetwork(), Get-DatabaseCounts(), Invoke-Native(), Invoke-NativeChecked(), Stop-ApiContainer()

### Community 148 - "Community 148"
Cohesion: 0.25
Nodes (8): AI_TEST_PROVIDER, FIREBASE_OPTIONS_DART_B64, GOOGLE_SERVICES_JSON_B64, MIGRATION_OUTCOME, RUN_URL, TEST_OUTCOME, TESTED_COMMIT, env

### Community 149 - "Community 149"
Cohesion: 0.29
Nodes (7): ProgramImportOperations, ProgramImportOperation, CreatedAtUtc, IdempotencyKey, ImportedProgramId, OwnerUid, SourceProgramId

### Community 150 - "Community 150"
Cohesion: 0.29
Nodes (4): UpsertWorkoutRequest, WorkoutSetInput, WorkoutInput, WorkoutResponse

### Community 151 - "Community 151"
Cohesion: 0.38
Nodes (5): DataClass, QueuedWorkoutWrite, QueuedWorkoutWritesCompanion, WorkoutDraftEntriesCompanion, WorkoutDraftEntry

### Community 152 - "Community 152"
Cohesion: 0.29
Nodes (7): GoalsPreferencesRepository, _GoalsRepository, _AccountPreferencesRepository, FakeGoalsPreferencesRepository, _RecordingGoalsPreferencesRepository, _StubGoalsRepository, FakeHarnessGoalsPreferencesRepository

### Community 153 - "Community 153"
Cohesion: 0.38
Nodes (3): Get-ApkCertificate(), Invoke-Native(), Invoke-NativeChecked()

### Community 154 - "Community 154"
Cohesion: 0.52
Nodes (6): Assert-DockerAvailable(), Get-OptionalProperty(), Invoke-Docker(), Invoke-Native(), Invoke-TrivyScan(), Write-Utf8File()

### Community 155 - "Community 155"
Cohesion: 0.33
Nodes (6): env, runs-on, services, ConnectionStrings__GymTracker, PGPASSWORD, backend

### Community 156 - "Community 156"
Cohesion: 0.33
Nodes (3): build, workoutKey, WorkoutsPage

### Community 157 - "Community 157"
Cohesion: 0.33
Nodes (6): copyProperties(), inherit(), inheritMany(), setOrUpdateInterceptorsByTag(), setOrUpdateLeafTags(), updateHolder()

### Community 159 - "Community 159"
Cohesion: 0.40
Nodes (5): defaults, runs-on, run, android, working-directory

### Community 160 - "Community 160"
Cohesion: 0.40
Nodes (5): b2(), fE(), fF(), ig(), iY()

### Community 161 - "Community 161"
Cohesion: 0.40
Nodes (5): bY(), c3(), fn(), gfA(), jq()

### Community 162 - "Community 162"
Cohesion: 0.40
Nodes (5): installInstanceTearOff(), installStaticTearOff(), instanceTearOffGetter(), staticTearOffGetter(), tearOffParameters()

### Community 163 - "Community 163"
Cohesion: 0.83
Nodes (3): Get-ApplicationTableCount(), Invoke-CheckedDocker(), Invoke-Sdk()

### Community 165 - "Community 165"
Cohesion: 0.50
Nodes (3): analyzer, exclude, include

### Community 166 - "Community 166"
Cohesion: 0.50
Nodes (3): buildAppTheme, colorScheme, _seedColor

### Community 167 - "Community 167"
Cohesion: 0.50
Nodes (3): body, display, GymTypography

### Community 168 - "Community 168"
Cohesion: 0.50
Nodes (4): aE(), dU(), dv(), eZ()

### Community 169 - "Community 169"
Cohesion: 0.50
Nodes (4): bH(), el(), j1(), lz()

### Community 170 - "Community 170"
Cohesion: 0.50
Nodes (4): getTag(), getTagFirefox(), getTagFixed(), getTagIE()

## Knowledge Gaps
- **2339 isolated node(s):** `UtcNow`, `Sent`, `DeletedUids`, `IsConfigured`, `RevokedUids` (+2334 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 3338 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **68 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `GymTrackerDbContext` connect `Community 17` to `Community 130`, `Community 132`, `Community 5`, `Community 134`, `Community 135`, `Community 138`, `Community 149`, `Community 23`, `Community 26`, `Community 36`, `Community 40`, `Community 44`, `Community 45`, `Community 57`, `Community 62`, `Community 71`, `Community 72`, `Community 77`, `Community 85`, `Community 91`, `Community 92`, `Community 93`, `Community 100`, `Community 101`, `Community 105`, `Community 108`, `Community 109`, `Community 111`, `Community 118`, `Community 119`, `Community 120`, `Community 121`?**
  _High betweenness centrality (0.037) - this node is a cross-community bridge._
- **What connects `UtcNow`, `Sent`, `DeletedUids` to the rest of the system?**
  _2339 weakly-connected nodes found - possible missing edges._
- **Should `Community 0` be split into smaller, more focused modules?**
  _Cohesion score 0.0041753653444676405 - nodes in this community are weakly interconnected._
- **Why does `WorkoutRecord` connect `Community 111` to `Community 1`, `Community 132`, `Community 100`, `Community 40`, `Community 17`, `Community 20`, `Community 85`, `Community 118`, `Community 120`?**
  _High betweenness centrality (0.028) - this node is a cross-community bridge._
- **Should `Community 1` be split into smaller, more focused modules?**
  _Cohesion score 0.04230769230769231 - nodes in this community are weakly interconnected._
- **Why does `CoachConversation` connect `Community 108` to `Community 1`, `Community 100`, `Community 17`, `Community 20`, `Community 118`?**
  _High betweenness centrality (0.020) - this node is a cross-community bridge._
- **Should `Community 2` be split into smaller, more focused modules?**
  _Cohesion score 0.02127659574468085 - nodes in this community are weakly interconnected._