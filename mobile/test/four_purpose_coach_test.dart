import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/storage/workout_database.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/coach/application/coach_models.dart';
import 'package:gymtracker/features/coach/application/coach_purpose.dart';
import 'package:gymtracker/features/coach/data/coach_conversation_link_store.dart';
import 'package:gymtracker/features/coach/data/coach_logging_draft_store.dart';
import 'package:gymtracker/features/coach/data/coach_program_draft_store.dart';
import 'package:gymtracker/features/coach/data/coach_repository.dart';
import 'package:gymtracker/features/coach/presentation/screens/coach_chat_screen.dart';
import 'package:gymtracker/features/coach/presentation/screens/coach_hub_screen.dart';
import 'package:gymtracker/features/coach/presentation/screens/legacy_coach_chats_screen.dart';
import 'package:gymtracker/features/moderation/data/moderation_repository.dart';
import 'package:gymtracker/features/profile/presentation/unit_preference.dart';
import 'package:gymtracker/features/workouts/data/local_workout_session_repository.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:gymtracker/features/workouts/domain/training_programs.dart';
import 'package:gymtracker/features/workouts/domain/workout_library_repository.dart';
import 'package:gymtracker/features/workouts/presentation/controllers/workout_providers.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_screen.dart';

import 'support/test_harness.dart';

class _FakeCoachServer implements HttpClientAdapter {
  final Map<String, Map<String, dynamic>> conversations = {
    'conv-legacy-1': {
      'id': 'conv-legacy-1',
      'purpose': 'legacy',
      'createdAtUtc': '2026-12-01T10:00:00Z',
      'updatedAtUtc': '2026-12-01T10:05:00Z',
      'messages': [
        {
          'id': 'm-leg-1',
          'role': 'user',
          'text': 'Old coach question',
          'createdAtUtc': '2026-12-01T10:00:00Z',
        },
        {
          'id': 'm-leg-2',
          'role': 'assistant',
          'text': 'Old coach answer',
          'createdAtUtc': '2026-12-01T10:00:01Z',
        },
      ],
    },
  };

  final Map<String, String> permissions = {
    'logging': 'unset',
    'insights': 'unset',
    'nutrition': 'unset',
    'program_creation': 'unset',
  };

  final List<Map<String, dynamic>> customExercisesCreated = [];
  final List<Map<String, dynamic>> programProposalCalls = [];
  final List<String> coachProgramRequests = [];
  final List<Map<String, dynamic>> programSaves = [];
  bool failNextProgramSave = false;
  bool loseNextDraftResponse = false;
  final List<Map<String, dynamic>> messageSendCalls = [];
  bool returnUnmatchedKnownRegion = false;
  bool unavailable = false;
  final List<Map<String, dynamic>> loggingDraftCalls = [];
  final List<String> historyImportCalls = [];
  Completer<void>? loggingResponseGate;
  bool failLogging = false;
  String loggingReply = 'Three sets can fit your plan.';

  ResponseBody _json(Object body, {int statusCode = 200}) =>
      ResponseBody.fromString(
        jsonEncode(body),
        statusCode,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final method = options.method.toUpperCase();

    if (method == 'GET' && path == '/api/coach/conversations/status') {
      if (unavailable) {
        return _json({'error': 'Coach offline'}, statusCode: 503);
      }
      return _json({
        'available': true,
        'purposes': ['logging', 'insights', 'nutrition', 'program_creation'],
      });
    }

    if (method == 'GET' && path == '/api/coach/conversations') {
      final filterPurpose = options.queryParameters['purpose'] as String?;
      final list = conversations.values
          .where((c) => filterPurpose == null || c['purpose'] == filterPurpose)
          .map(
            (c) => {
              'id': c['id'],
              'purpose': c['purpose'],
              'createdAtUtc': c['createdAtUtc'],
              'updatedAtUtc': c['updatedAtUtc'],
            },
          )
          .toList();
      return _json(list);
    }

    if (method == 'POST' && path == '/api/coach/conversations') {
      final data = options.data is Map ? options.data as Map : const {};
      final purpose = data['purpose'] as String? ?? 'legacy';
      final existing = conversations.values
          .where((c) => c['purpose'] == purpose && purpose != 'legacy')
          .toList();
      if (existing.isNotEmpty) {
        return _json({
          'id': existing.first['id'],
          'purpose': purpose,
          'createdAtUtc': existing.first['createdAtUtc'],
          'updatedAtUtc': existing.first['updatedAtUtc'],
        });
      }
      final id = 'conv-$purpose';
      final now = '2026-12-18T00:00:00Z';
      conversations[id] = {
        'id': id,
        'purpose': purpose,
        'createdAtUtc': now,
        'updatedAtUtc': now,
        'messages': <Map<String, dynamic>>[],
      };
      return _json({
        'id': id,
        'purpose': purpose,
        'createdAtUtc': now,
        'updatedAtUtc': now,
      }, statusCode: 201);
    }

    if (method == 'GET' && path.startsWith('/api/coach/conversations/')) {
      final id = path.split('/').last;
      final conv = conversations[id];
      if (conv == null) return _json({'error': 'Not found'}, statusCode: 404);
      return _json(conv);
    }

    if (method == 'POST' && path.endsWith('/program-draft')) {
      final message = (options.data as Map)['text'] as String;
      coachProgramRequests.add(message);
      final names = switch (message) {
        'Build a Push / Pull / Legs split' => ['Push', 'Pull', 'Legs'],
        'Chest and Back, then Legs and Core' => ['Chest & Back', 'Legs & Core'],
        'Make a quick workout' => ['Quick workout'],
        _ => <String>[],
      };
      final conv = conversations[path.split('/')[4]]!;
      final pending = conv.putIfAbsent(
        'pendingProgramDrafts',
        () => <Map<String, dynamic>>[],
      ) as List<Map<String, dynamic>>;
      final drafts = [
        for (var i = 0; i < names.length; i++)
          {
            'draftId': 'draft-${coachProgramRequests.length}-$i',
            'name': names[i],
            'exercises': [
              {'exerciseId': 'push-up', 'targetSets': 3, 'targetReps': 8},
            ],
          },
      ];
      pending.addAll(drafts);
      if (loseNextDraftResponse) {
        loseNextDraftResponse = false;
        return _json({'error': 'Response interrupted'}, statusCode: 503);
      }
      return _json({
        'text': names.isEmpty
            ? 'How much time do you have?'
            : 'Your workouts are ready to review.',
        'programs': drafts,
      });
    }

    if (method == 'DELETE' && path.contains('/program-drafts/')) {
      final pieces = path.split('/');
      final pending =
          conversations[pieces[4]]?['pendingProgramDrafts'] as List?;
      pending?.removeWhere((d) => d['draftId'] == pieces.last);
      return ResponseBody.fromString('', 204);
    }

    if (method == 'POST' && path == '/api/programs') {
      final data = Map<String, dynamic>.from(options.data as Map);
      programSaves.add(data);
      if (failNextProgramSave) {
        failNextProgramSave = false;
        return _json({
          'error': 'Program save failed. Try again.',
        }, statusCode: 503);
      }
      final pending =
          conversations[data['coachConversationId']]?['pendingProgramDrafts']
              as List?;
      pending?.removeWhere((d) => d['draftId'] == data['clientProgramId']);
      return _json({'id': data['clientProgramId']}, statusCode: 201);
    }

    if (method == 'POST' && path.endsWith('/messages')) {
      final segments = path.split('/');
      final id = segments[segments.length - 2];
      final conv = conversations[id];
      if (conv == null) return _json({'error': 'Not found'}, statusCode: 404);
      final data = Map<String, dynamic>.from(options.data as Map);
      final purpose = conv['purpose'] as String;
      messageSendCalls.add({'conversationId': id, 'purpose': purpose, ...data});
      final text = data['text'] as String? ?? '';
      final replyText = switch (purpose) {
        'nutrition' => 'Try Greek yogurt and fruit 60 minutes pre-workout. Advice stays in chat only.',
        'insights' =>
          permissions['insights'] == 'granted'
              ? 'You have logged 1 workout so far — too little history yet to claim a trend.'
              : 'Limited context mode: allow history access for personalized metrics.',
        'program_creation' => 'Great 3-day preference! Tap Generate an editable program when ready.',
        _ => 'Got your note: $text',
      };
      final messages = conv['messages'] as List<Map<String, dynamic>>;
      messages.add({
        'id': 'u-${messages.length}',
        'role': 'user',
        'text': text,
        'createdAtUtc': '2026-12-18T00:01:00Z',
      });
      final assistantMessageId = 'a-${messages.length}';
      messages.add({
        'id': assistantMessageId,
        'role': 'assistant',
        'text': replyText,
        'createdAtUtc': '2026-12-18T00:01:01Z',
      });
      return _json({
        'assistantMessageId': assistantMessageId,
        'text': replyText,
        'createdAtUtc': '2026-12-18T00:01:01Z',
        'purpose': purpose,
        'limitedContext': permissions[purpose] != 'granted',
        'permissionStatus': permissions[purpose] ?? 'unset',
      });
    }

    if (method == 'GET' && path == '/api/coach/permissions') {
      return _json([
        for (final entry in permissions.entries)
          {
            'purpose': entry.key,
            'status': entry.value,
            'granted': entry.value == 'granted',
            'updatedAtUtc': entry.value == 'unset'
                ? null
                : '2026-12-18T00:00:00Z',
          },
      ]);
    }

    if (method == 'PUT' && path.startsWith('/api/coach/permissions/')) {
      final purpose = path.split('/').last;
      final granted = (options.data as Map)['granted'] == true;
      permissions[purpose] = granted ? 'granted' : 'declined';
      return _json({
        'purpose': purpose,
        'status': permissions[purpose],
        'granted': granted,
        'updatedAtUtc': '2026-12-18T00:02:00Z',
      });
    }

    if (method == 'DELETE' && path.startsWith('/api/coach/permissions/')) {
      final purpose = path.split('/').last;
      permissions[purpose] = 'revoked';
      return _json({
        'purpose': purpose,
        'status': 'revoked',
        'granted': false,
        'updatedAtUtc': '2026-12-18T00:03:00Z',
      });
    }

    if (method == 'POST' && path == '/api/coach/logging-history-import') {
      historyImportCalls.add((options.data as Map)['text'] as String);
      return _json({
        'workouts': [
          for (final (date, name, region, id, sets) in [
            ('2025-12-20', 'Curl workout', 'Arms', 'dumbbell-curl', 2),
            ('2025-12-21', 'Bench workout', 'Chest', 'barbell-bench-press', 3),
          ])
            {
              'name': name,
              'draft': {
                'originalText': '$date\n$name, $sets sets of 12 at 12 kg',
                'proposedWorkoutDate': date,
                'summary': name,
                'exercises': [
                  {
                    'exerciseId': id,
                    'exerciseName': name,
                    'matched': true,
                    'sets': sets,
                    'repetitions': 12,
                    'loadKg': 12,
                    'primaryTargetLabel': region,
                    'category': 'Resistance',
                  },
                ],
              },
            },
        ],
      });
    }

    if (method == 'POST' && path == '/api/coach/logging-draft') {
      final data = Map<String, dynamic>.from(options.data as Map);
      loggingDraftCalls.add(data);
      await loggingResponseGate?.future;
      if (failLogging) {
        return _json({
          'error': 'Workout logging is temporarily unavailable.',
        }, statusCode: 503);
      }
      final text = data['text'] as String? ?? '';
      final pending = data['pendingWorkoutNote'] as String?;
      final continuesDraft = text == 'kg' && pending != null;
      final date =
          (continuesDraft ? data['pendingWorkoutDate'] : data['workoutDate'])
              as String? ??
          '2026-12-10';
      if (text.startsWith('Is ')) {
        return _json({'status': 'reply', 'summary': loggingReply});
      }
      if (text == 'Bench press 3x8 at 70') {
        return _json({
          'status': 'needs_clarification',
          'originalText': text,
          'proposedWorkoutDate': date,
          'summary': 'Bench session',
          'clarificationQuestion': 'Was that 70 kg or 70 lb?',
          'unresolvedFields': ['units'],
          'exercises': [],
        });
      }
      if (returnUnmatchedKnownRegion) {
        return _json({
          'status': 'needs_clarification',
          'originalText': text,
          'proposedWorkoutDate': date,
          'summary': 'Pendulum squat session',
          'clarificationQuestion': "Confirm adding 'Pendulum Squat' (Leg) or match an existing exercise.",
          'unresolvedFields': ['unmatched_exercise'],
          'requiresUserConfirmation': true,
          'persisted': false,
          'provider': 'Stub',
          'modelId': 'stub',
          'latencyMs': 5,
          'exercises': [
            {
              'exerciseId': null,
              'exerciseName': 'Pendulum Squat',
              'rawExerciseName': 'Pendulum Squat',
              'matched': false,
              'sets': 3,
              'repetitions': 10,
              'loadKg': 45.36,
              'category': 'Resistance',
              'primaryTargetId': 'leg',
              'primaryTargetLabel': 'Leg',
              'regionKnown': true,
              'missingFields': ['unmatched_exercise'],
              'candidateMatches': [
                {
                  'id': 'barbell-back-squat',
                  'name': 'Barbell Back Squat',
                  'category': 'Resistance',
                  'primaryTargetId': 'leg',
                  'primaryTargetLabel': 'Leg',
                  'isCustom': false,
                },
              ],
            },
          ],
        });
      }
      return _json({
        'status': 'ready',
        'originalText': continuesDraft ? '$pending\n$text' : text,
        'continuesDraft': continuesDraft,
        'proposedWorkoutDate': date,
        'summary': 'Bench session',
        'clarificationQuestion': null,
        'unresolvedFields': const <String>[],
        'requiresUserConfirmation': true,
        'persisted': false,
        'provider': 'Stub',
        'modelId': 'stub',
        'latencyMs': 5,
        'exercises': [
          {
            'exerciseId': 'barbell-bench-press',
            'exerciseName': 'Barbell Bench Press',
            'rawExerciseName': 'Bench press',
            'matched': true,
            'sets': 2,
            'repetitions': 8,
            'loadKg': 70.0,
            'category': 'Resistance',
            'primaryTargetId': 'chest',
            'primaryTargetLabel': 'Chest',
            'regionKnown': true,
            'missingFields': const <String>[],
            'candidateMatches': const <Map<String, dynamic>>[],
          },
        ],
      });
    }

    if (method == 'POST' && path == '/api/exercises/custom') {
      final data = Map<String, dynamic>.from(options.data as Map);
      customExercisesCreated.add(data);
      return _json({
        'id': 'custom-12345678-pendulum-squat',
        'name': data['name'],
        'primaryMuscleGroup': 'Leg',
        'category': data['category'],
        'defaultEquipment': 'Custom',
        'description': '',
        'primaryTarget': {'id': data['primaryTargetId'], 'label': 'Leg'},
        'isSelectable': true,
        'isCustom': true,
      }, statusCode: 201);
    }

    if (method == 'POST' && path == '/api/ai/program-proposal') {
      final data = options.data is Map
          ? Map<String, dynamic>.from(options.data as Map)
          : <String, dynamic>{};
      programProposalCalls.add(data);
      return _json({
        'proposal': {
          'name': '3-Day Upper Focus',
          'description': 'Reviewed custom split',
          'exercises': [
            {
              'exerciseId': 'push-up',
              'targetSets': 3,
              'targetReps': 10,
              'targetLoadKg': null,
            },
          ],
        },
        'requiresUserConfirmation': true,
        'persisted': false,
        'provider': 'Stub',
        'modelId': 'stub',
        'latencyMs': 4,
      });
    }

    return _json({'error': 'Unhandled $method $path'}, statusCode: 404);
  }

  @override
  void close({bool force = false}) {}
}

class _RecordingWorkoutRepository extends FakeWorkoutRepository {
  _RecordingWorkoutRepository(
    super.local,
    this.savedWorkouts, {
    this.failNextSave = false,
  });

  final List<Map<String, dynamic>> savedWorkouts;
  bool failNextSave;

  @override
  String get uid => 'user-1';

  @override
  Future<void> finishCoachWorkout({
    required Map<String, Object?> body,
    required Map<String, Object?> receipt,
    String draftId = LocalWorkoutRepository.coachLoggingDraftId,
  }) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('Local save failed');
    }
    await super.finishCoachWorkout(
      body: body,
      receipt: receipt,
      draftId: draftId,
    );
    savedWorkouts.add(Map<String, dynamic>.from(body));
  }
}

CoachRepository _buildRepo(
  _FakeCoachServer server,
  CoachConversationLinkStore store,
) {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
    ..httpClientAdapter = server;
  return CoachRepository(
    client: dio,
    linkStore: store,
    tokenProvider: () async => 'test-token',
    ownerUidProvider: () => 'user-1',
  );
}

class _ReceiptLibrary extends Fake implements WorkoutLibraryRepository {
  List<TrainingProgram> programs = [];
  @override
  Future<WorkoutLibraryData> load() async => WorkoutLibraryData(
    programs: programs,
    catalogue: const [],
    history: const [],
  );
}

class _PriorCoachReceipts extends Fake implements CoachProgramDraftStore {
  @override
  Future<List<CoachProgramReceipt>> readReceipts(String owner) async =>
      owner == 'user-1'
      ? [
          (
            id: 'saved-id',
            name: 'Old name',
            exercises: ['Row'],
            savedAt: DateTime.utc(2026, 12, 11),
          ),
        ]
      : [];
  @override
  Future<List<CoachProgramDraft>> read(String owner) async => [];
  @override
  Future<void> write(
    String owner,
    List<CoachProgramDraft> drafts, {
    CoachProgramReceipt? saved,
  }) async {}
}

void main() {
  testWidgets(
    'saved suggestion starts only the current library version and never a deleted program',
    (tester) async {
      final library = _ReceiptLibrary();
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(_FakeCoachServer(), store);
      TrainingProgram? started;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coachLinkStoreProvider.overrideWithValue(store),
            coachRepositoryProvider.overrideWithValue(repo),
            coachProgramDraftStoreProvider.overrideWithValue(
              _PriorCoachReceipts(),
            ),
            workoutLibraryRepositoryProvider.overrideWithValue(library),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachHubScreen(
              onReviewProgram: (_) {},
              showBackButton: false,
              onStartSuggestedWorkout: (program) => started = program,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('coach-hub-program_creation')),
      );
      await tester.tap(find.byKey(const Key('coach-hub-program_creation')));
      await tester.pumpAndSettle();
      final start = find.byKey(const Key('coach-start-suggested-saved-id'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(
        find.text('This saved workout is no longer available.'),
        findsOneWidget,
      );
      expect(started, isNull);
      library.programs = [
        const TrainingProgram(
          id: 'saved-id',
          name: 'New name',
          category: 'strength',
          description: '',
          moves: ['Squat'],
          exerciseIds: ['squat'],
          targetSets: [3],
          targetReps: [8],
          targetLoads: [20],
          accent: Colors.green,
          versionId: 'current-version',
        ),
      ];
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(started?.versionId, 'current-version');
      expect(find.byType(CoachChatScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'instant prompt opens the correct purpose without sending or changing consent',
    (tester) async {
      final store = CoachConversationLinkStore.inMemory();
      final server = _FakeCoachServer();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachLinkStoreProvider.overrideWithValue(store),
            coachRepositoryProvider.overrideWithValue(
              _buildRepo(server, store),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(
              Brightness.light,
              palette: GymViaPalette.skyCyan,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachHubScreen(
              showBackButton: false,
              onReviewProgram: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('HYPE'), findsOneWidget);
      await tester.tap(find.byKey(const Key('coach-hub-vibe')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('coach-vibe-chill')));
      await tester.tap(find.byKey(const Key('coach-vibe-chill')));
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.byKey(const Key('focus-preferences-editor'))),
      ).pop();
      await tester.pumpAndSettle();
      expect(find.text('CHILL'), findsOneWidget);
      final shortcut = find.byKey(const Key('coach-instant-nutrition'));
      await tester.ensureVisible(shortcut);
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      expect(
        tester.widget<CoachChatScreen>(find.byType(CoachChatScreen)).purpose,
        CoachPurpose.nutrition,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        coachConfigFor(CoachPurpose.nutrition).prompts.first,
      );
      expect(server.messageSendCalls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Reports the same Coach turn before and after reopening', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = _FakeCoachServer();
    final store = CoachConversationLinkStore.inMemory();
    final repository = _buildRepo(server, store);
    final reports = <RequestOptions>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            reports.add(request);
            final status = switch (reports.length) {
              1 => 503,
              2 => 201,
              _ => 200,
            };
            if (status == 503) {
              handler.reject(
                DioException(
                  requestOptions: request,
                  response: Response(
                    requestOptions: request,
                    statusCode: status,
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
              return;
            }
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: status,
                data: {'id': 'r1'},
              ),
            );
          },
        ),
      );
    addTearDown(dio.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coachLinkStoreProvider.overrideWithValue(store),
          coachRepositoryProvider.overrideWithValue(repository),
          moderationRepositoryProvider.overrideWithValue(
            ModerationRepository(
              dio,
              tokenProvider: (uid) async =>
                  uid == 'user-1' ? 'test-token' : null,
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          // The hub's decorative shine repeats unless reduced motion is on.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: CoachHubScreen(onReviewProgram: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final openChat = find.byKey(const Key('coach-hub-nutrition'));
    final report = find.byTooltip('Report Coach response');
    final submit = find.byKey(const Key('submit-moderation-report'));
    Future<void> selectReason() async {
      await tester.ensureVisible(report);
      await tester.tap(report);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.byKey(const Key('moderation-report-reason')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unsafe advice or behavior').last);
      await tester.pumpAndSettle();
    }

    await tester.tap(openChat);
    await tester.pumpAndSettle();
    expect(report, findsNothing);
    await tester.enterText(
      find.byKey(const Key('chat-input')),
      'Pre-workout snack?',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Greek yogurt'), findsOneWidget);
    expect(report, findsOneWidget);
    await selectReason();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Could not send your report. Try again.'), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Report submitted for review.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('chat-back')));
    await tester.pumpAndSettle();
    await tester.tap(openChat);
    await tester.pumpAndSettle();
    expect(report, findsOneWidget);
    await selectReason();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(reports, hasLength(3));
    for (final request in reports) {
      expect(request.path, '/api/moderation/reports');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.data, {
        'targetType': 'coachResponse',
        'targetId': 'a-1',
        'reason': 'unsafe',
      });
    }
  });

  test(
    'Coach uses the current time for completed workouts logged before noon',
    () {
      final now = DateTime(2026, 12, 21, 8, 30);
      expect(coachWorkoutPerformedAt(DateTime(2026, 12, 21, 12), now), now);
      expect(
        coachWorkoutPerformedAt(DateTime(2026, 12, 20), now),
        DateTime(2026, 12, 20, 12),
      );
    },
  );

  testWidgets(
    '2x2 Coach Hub renders all 4 cards in correct positions, adapts to narrow screens, 200% text scale, light/dark themes, and reduced motion',
    (tester) async {
      final server = _FakeCoachServer();
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(server, store);

      for (final brightness in [Brightness.dark, Brightness.light]) {
        for (final size in [const Size(390, 844), const Size(300, 640)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = size.width == 390
              ? 2.0
              : 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                coachLinkStoreProvider.overrideWithValue(store),
                coachRepositoryProvider.overrideWithValue(repo),
              ],
              child: MaterialApp(
                theme: buildGymTheme(brightness),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    disableAnimations: true,
                    textScaler: TextScaler.linear(
                      size.width == 390 ? 2.0 : 1.0,
                    ),
                  ),
                  child: CoachHubScreen(onReviewProgram: (_) {}),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final logPos = tester.getTopLeft(
            find.byKey(const Key('coach-hub-logging')),
          );
          final insightsPos = tester.getTopLeft(
            find.byKey(const Key('coach-hub-insights')),
          );
          final nutritionPos = tester.getTopLeft(
            find.byKey(const Key('coach-hub-nutrition')),
          );
          final programPos = tester.getTopLeft(
            find.byKey(const Key('coach-hub-program_creation')),
          );

          if (size.width >= 390) {
            // 2x2 grid positions:
            expect(logPos.dy, equals(programPos.dy));
            expect(logPos.dx, lessThan(programPos.dx));
            expect(nutritionPos.dy, equals(insightsPos.dy));
            expect(nutritionPos.dx, lessThan(insightsPos.dx));
            expect(nutritionPos.dy, greaterThan(logPos.dy));
          } else {
            // Ultra-narrow screen stacks cleanly in 1 column.
            expect(programPos.dy, greaterThan(logPos.dy));
            expect(insightsPos.dy, greaterThan(nutritionPos.dy));
          }

          expect(find.byKey(const Key('coach-hub-legacy')), findsNothing);
          expect(find.byKey(const Key('coach-hub-permissions')), findsNothing);
          expect(find.byKey(const Key('coach-hub-settings')), findsOneWidget);
          expect(
            tester.getTopLeft(find.byKey(const Key('coach-hub-settings'))).dx,
            greaterThan(tester.getTopLeft(find.text('ONLINE')).dx),
          );
        }
      }
    },
  );

  testWidgets(
    'Coach hub settings opens themed data access controls and keeps chat controls',
    (tester) async {
      final server = _FakeCoachServer();
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(server, store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachLinkStoreProvider.overrideWithValue(store),
            coachRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachHubScreen(onReviewProgram: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('coach-hub-settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach-permissions-sheet')), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byKey(const Key('coach-permission-logging')), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('coach-permission-action-logging')),
      );
      await tester.pumpAndSettle();
      expect(server.permissions['logging'], 'granted');
      expect(find.text('ACCESS ON'), findsWidgets);

      await tester.tap(
        find.byKey(const Key('coach-permission-action-logging')),
      );
      await tester.pumpAndSettle();
      expect(server.permissions['logging'], 'revoked');

      await tester.tap(find.byKey(const Key('coach-permissions-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-hub-logging')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-permissions-menu')), findsOneWidget);
      expect(
        find.byKey(const Key('coach-limited-context-banner')),
        findsOneWidget,
      );
      final menu = find.byKey(const Key('chat-permissions-menu'));
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach-permission-dialog')), findsOneWidget);
      expect(
        find.text(coachConfigFor(CoachPurpose.logging).permissionDescription),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('coach-permission-allow')));
      await tester.pumpAndSettle();
      expect(server.permissions['logging'], 'granted');
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-permission-done')));
      await tester.pumpAndSettle();
      expect(server.permissions['logging'], 'granted');
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-permission-revoke')));
      await tester.pumpAndSettle();
      expect(server.permissions['logging'], 'revoked');
    },
  );

  testWidgets('direct Coach opens one chat with the fully loaded catalogue', (
    tester,
  ) async {
    final pending = Completer<List<Map<String, dynamic>>>();
    final store = CoachConversationLinkStore.inMemory();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inMemoryWorkoutDatabaseOverride(),
          coachLinkStoreProvider.overrideWithValue(store),
          coachRepositoryProvider.overrideWithValue(
            _buildRepo(_FakeCoachServer(), store),
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: CoachHubScreen(
            showBackButton: false,
            readCatalogue: () => pending.future,
            onReviewProgram: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final purpose = find.byKey(const Key('coach-hub-logging'));
    await tester.tap(purpose);
    await tester.tap(purpose);
    await tester.pump();
    expect(find.byType(CoachChatScreen), findsNothing);
    const exercises = [
      {'id': 'bench', 'name': 'Bench Press'},
    ];
    pending.complete(exercises);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<CoachChatScreen>(find.byType(CoachChatScreen)).catalogue,
      exercises,
    );
    await tester.tap(find.byKey(const Key('chat-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(purpose, findsOneWidget);
  });

  testWidgets('WorkoutScreen hub and logger entry points open CoachHubScreen', (
    tester,
  ) async {
    final server = _FakeCoachServer();
    final store = CoachConversationLinkStore.inMemory();
    final repo = _buildRepo(server, store);
    final localDb = inMemoryWorkoutDatabaseOverride();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDb,
          coachLinkStoreProvider.overrideWithValue(store),
          coachRepositoryProvider.overrideWithValue(repo),
          workoutRepositoryProvider.overrideWith(
            (ref) => FakeWorkoutRepository(
              ref.watch(localWorkoutRepositoryProvider),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: WorkoutScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Entry 1: Workout Hub -> AI Coach opens 2x2 Coach Hub.
    await tester.ensureVisible(find.byKey(const Key('workout-hub-coach')));
    await tester.tap(find.byKey(const Key('workout-hub-coach')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-hub-screen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('coach-hub-back')));
    await tester.pumpAndSettle();

    // Entry 2: Logger floating launcher also opens 2x2 Coach Hub.
    await tester.ensureVisible(find.byKey(const Key('workout-hub-log')));
    await tester.tap(find.byKey(const Key('workout-hub-log')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-coach-launcher')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-hub-screen')), findsOneWidget);
  });

  testWidgets(
    'Independent purpose histories, local-link recovery after reinstall, consent decline/allow, and nutrition chat-only notice',
    (tester) async {
      final server = _FakeCoachServer();
      final firstInstallStore = CoachConversationLinkStore.inMemory();
      final firstRepo = _buildRepo(server, firstInstallStore);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coachLinkStoreProvider.overrideWithValue(firstInstallStore),
            coachRepositoryProvider.overrideWithValue(firstRepo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachHubScreen(onReviewProgram: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Nutrition Coach -> verify disclaimer notice, decline permission, chat still works!
      await tester.tap(find.byKey(const Key('coach-hub-nutrition')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('nutrition-disclaimer-banner')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('chat-permissions-menu')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach-permission-dialog')), findsOneWidget);

      await tester.tap(find.byKey(const Key('coach-permission-decline')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('coach-limited-context-banner')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('chat-input')),
        'Pre-workout snack?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Greek yogurt'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat-back')));
      await tester.pumpAndSettle();

      // Open Training Insights -> grant permission, ask question, verify separate history!
      await tester.tap(find.byKey(const Key('coach-hub-insights')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Greek yogurt'), findsNothing);
      await tester.tap(find.byKey(const Key('chat-permissions-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-permission-allow')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('chat-input')),
        'How is my progress?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await tester.pumpAndSettle();
      expect(find.textContaining('too little history'), findsOneWidget);

      // Simulate app reinstall with a brand-new empty local link store!
      final reinstalledStore = CoachConversationLinkStore.inMemory();
      final reinstalledRepo = _buildRepo(server, reinstalledStore);
      final reconciled = (await tester.runAsync(
        () => reinstalledRepo.reconcileLinks(),
      ))!;
      expect(reconciled[CoachPurpose.nutrition], 'conv-nutrition');
      expect(reconciled[CoachPurpose.insights], 'conv-insights');
      expect(
        await tester.runAsync(
          () => reinstalledStore.readLink('user-1', CoachPurpose.nutrition),
        ),
        'conv-nutrition',
      );
    },
  );

  testWidgets(
    'Logging flow confirms custom exercise, opens editable review, Edit returns to review, Approve saves once with operationId, Discard saves nothing',
    (tester) async {
      final server = _FakeCoachServer()..returnUnmatchedKnownRegion = true;
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(server, store);
      final savedWorkouts = <Map<String, dynamic>>[];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachLinkStoreProvider.overrideWithValue(store),
            coachRepositoryProvider.overrideWithValue(repo),
            workoutRepositoryProvider.overrideWith(
              (ref) => _RecordingWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
                savedWorkouts,
                failNextSave: true,
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachChatScreen(
              purpose: CoachPurpose.logging,
              onReviewProgram: (_) {},
              catalogue: const [
                {
                  'id': 'barbell-back-squat',
                  'name': 'Barbell Back Squat',
                  'primaryMuscleGroup': 'Leg',
                  'category': 'Resistance',
                },
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Keyboard open layout check
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('chat-input')),
        'Pendulum Squat 3x10 at 100 lb',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await tester.pumpAndSettle();

      // Confirmation card appears above composer; zero custom exercises created before Yes!
      expect(
        find.byKey(const Key('coach-exercise-confirmation-card')),
        findsOneWidget,
      );
      expect(server.customExercisesCreated, isEmpty);

      // Tap Yes -> creates custom exercise with confirmed: true and opens Review screen!
      final confirmYes = find.byKey(const Key('coach-confirm-exercise-yes'));
      await tester.ensureVisible(confirmYes);
      await tester.pumpAndSettle();
      await tester.tap(confirmYes);
      await tester.pumpAndSettle();
      expect(server.customExercisesCreated.length, 1);
      expect(server.customExercisesCreated.first['confirmed'], isTrue);
      expect(
        find.byKey(const Key('coach-draft-review-screen')),
        findsOneWidget,
      );

      // Tap Approve -> confirmation dialog -> tap Edit returns to review without saving!
      await tester.tap(find.byKey(const Key('coach-draft-approve')));
      await tester.pumpAndSettle();
      expect(find.text('Save this workout?'), findsOneWidget);
      expect(find.text('1 exercise · 3 sets'), findsOneWidget);
      await tester.tap(find.byKey(const Key('coach-draft-edit')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('coach-draft-review-screen')),
        findsOneWidget,
      );
      expect(savedWorkouts, isEmpty);

      // A failed save keeps the review open and avoids showing a success receipt.
      await tester.tap(find.byKey(const Key('coach-draft-approve')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-draft-confirm-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save right now.'), findsOneWidget);
      expect(
        find.byKey(const Key('coach-draft-review-screen')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('coach-workout-receipt')), findsNothing);
      expect(savedWorkouts, isEmpty);

      await tester.tap(find.byKey(const Key('coach-draft-approve')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-draft-confirm-save')));
      await tester.pumpAndSettle();
      final savedBanner = find.byKey(const Key('coach-workout-saved-banner'));
      final successIcon = find.descendant(
        of: savedBanner,
        matching: find.byIcon(Icons.check_circle_outline),
      );
      expect(
        tester.widget<Icon>(successIcon).color,
        tester.element(savedBanner).gym.green,
      );
      expect(savedWorkouts.length, 1);
      final receipt = find.byKey(const Key('coach-workout-receipt'));
      expect(receipt, findsOneWidget);
      for (final label in [
        'Your workout was saved.',
        'Pendulum Squat',
        '1–3',
        '10',
      ]) {
        expect(
          find.descendant(of: receipt, matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: receipt,
          matching: find.textContaining('Sync pending'),
        ),
        findsOneWidget,
      );
      expect(server.loggingDraftCalls, hasLength(1));
      expect(server.messageSendCalls, isEmpty);
      final saved = savedWorkouts.first;
      expect((saved['operationId'] as String).isNotEmpty, isTrue);
      expect((saved['sets'] as List).length, 3);
      expect(
        (saved['sets'] as List).first['exerciseId'],
        'custom-12345678-pendulum-squat',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CoachChatScreen)),
      );
      expect(
        await container.read(coachLoggingDraftStoreProvider).read('user-1'),
        isNull,
      );
      final queued = await container
          .read(localWorkoutRepositoryProvider)
          .pendingWritesFor('user-1');
      expect(queued.single.operationId, saved['operationId']);
      await container
          .read(localWorkoutRepositoryProvider)
          .deleteQueuedWrite(
            ownerUid: 'user-1',
            operationId: queued.single.operationId,
          );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: receipt, matching: find.textContaining('Synced')),
        findsOneWidget,
      );

      // Discard flow saves no workout!
      // Let the save confirmation snackbar leave before opening another review.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      server.returnUnmatchedKnownRegion = false;
      await tester.enterText(
        find.byKey(const Key('chat-input')),
        'Bench press 2x8 at 70 kg',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('coach-draft-review-screen')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('coach-draft-discard')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach-draft-review-screen')), findsNothing);
      expect(receipt, findsOneWidget);
      expect(savedWorkouts.length, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'History import keeps dated drafts and saves one workout at a time',
    (tester) async {
      final server = _FakeCoachServer();
      final links = CoachConversationLinkStore.inMemory();
      final saved = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachRepositoryProvider.overrideWithValue(
              _buildRepo(server, links),
            ),
            workoutRepositoryProvider.overrideWith(
              (ref) => _RecordingWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
                saved,
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.light),
            home: CoachChatScreen(
              purpose: CoachPurpose.logging,
              onReviewProgram: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final import = find.byKey(const Key('coach-history-import'));
      await tester.tap(import);
      await tester.pumpAndSettle();
      const note =
          '20.12.2025\nCurl 2x12 at 12 kg\n21.12.2025\nBench 3x12 at 12 kg';
      await tester.enterText(
        find.byKey(const Key('coach-history-import-note')),
        note,
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('coach-history-import-prepare')));
      await tester.pumpAndSettle();
      expect(server.historyImportCalls, [note]);
      expect(server.loggingDraftCalls, isEmpty);
      expect(saved, isEmpty);
      expect(find.textContaining('3 sets · Chest'), findsOneWidget);
      expect(find.textContaining('2 sets · Arms'), findsOneWidget);

      await tester.tap(find.text('Bench workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SET 1'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '14');
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-draft-back')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(import);
      await tester.pumpAndSettle();
      expect(server.historyImportCalls, [note]);
      await tester.tap(find.text('Bench workout'));
      await tester.pumpAndSettle();
      expect(find.textContaining('14 reps'), findsOneWidget);
      await tester.tap(find.byKey(const Key('coach-draft-approve')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-draft-confirm-save')));
      await tester.pumpAndSettle();
      final workout = saved.single;
      expect(
        DateTime.parse(workout['performedAtUtc'] as String).toLocal().day,
        21,
      );
      expect((workout['sets'] as List), hasLength(3));
      expect((workout['sets'] as List).first['repetitions'], 14);
      expect(find.text('Bench workout'), findsNothing);
      expect(find.text('Curl workout'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coach-workout-receipt')), findsOneWidget);
    },
  );

  testWidgets(
    'Send answers questions and continues an unclear workout in chat',
    (tester) async {
      final server = _FakeCoachServer()
        ..loggingReply = 'Alex, **three sets** can fit your plan.';
      final links = CoachConversationLinkStore.inMemory();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachRepositoryProvider.overrideWithValue(
              _buildRepo(server, links),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.light),
            home: CoachChatScreen(
              purpose: CoachPurpose.logging,
              onReviewProgram: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final review = find.byKey(const Key('coach-draft-review-screen'));

      Future<void> send(String message) async {
        await tester.enterText(find.byKey(const Key('chat-input')), message);
        await tester.pump();
        await tester.tap(find.byKey(const Key('chat-send')));
        await tester.pumpAndSettle();
      }

      expect(find.text('Review as log'), findsNothing);
      await send('Is **3x8** enough for bench press?');
      expect(find.text('Is **3x8** enough for bench press?'), findsOneWidget);
      final reply = find.text('Alex, three sets can fit your plan.');
      expect(reply, findsOneWidget);
      expect(find.textContaining('**three sets**'), findsNothing);
      final spans =
          (tester.widget<Text>(reply).textSpan! as TextSpan).children!;
      final highlighted = spans.whereType<TextSpan>().singleWhere(
        (span) => span.text == 'three sets',
      );
      expect(highlighted.style?.fontWeight, FontWeight.w700);
      expect(server.loggingDraftCalls, hasLength(1));
      expect(server.loggingDraftCalls.single.containsKey('firstName'), isFalse);
      expect(review, findsNothing);
      expect(find.byKey(const Key('coach-logging-draft-card')), findsNothing);

      const note = 'Bench press 3x8 at 70';
      await send(note);
      expect(find.text('Was that 70 kg or 70 lb?'), findsOneWidget);
      expect(review, findsNothing);

      await send('kg');
      expect(review, findsOneWidget);
      expect(server.loggingDraftCalls, hasLength(3));
      expect(server.loggingDraftCalls.last['pendingWorkoutNote'], note);
      expect(server.messageSendCalls, isEmpty);
      await tester.tap(find.text('Original note'));
      await tester.pumpAndSettle();
      expect(find.text('$note\nkg'), findsOneWidget);
    },
  );

  testWidgets(
    'Logging shows progress, preserves a failed note and retries into review',
    (tester) async {
      final gate = Completer<void>();
      final server = _FakeCoachServer()
        ..loggingResponseGate = gate
        ..failLogging = true;
      final links = CoachConversationLinkStore.inMemory();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inMemoryWorkoutDatabaseOverride(),
            coachRepositoryProvider.overrideWithValue(
              _buildRepo(server, links),
            ),
            useImperialUnitsProvider.overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.light),
            home: CoachChatScreen(
              purpose: CoachPurpose.logging,
              onReviewProgram: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const note = 'Bench press 2x8 at 70 kg';
      final input = find.byKey(const Key('chat-input'));
      final send = find.byKey(const Key('chat-send'));
      final review = find.byKey(const Key('coach-draft-review-screen'));
      final receipt = find.byKey(const Key('coach-workout-receipt'));
      await tester.enterText(input, note);
      await tester.pump();
      await tester.tap(send);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('chat-cancel-send')), findsOneWidget);
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();
      expect(server.loggingDraftCalls, hasLength(1));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        find.text('Workout logging is temporarily unavailable.'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(input).controller!.text, note);
      expect(review, findsNothing);
      expect(receipt, findsNothing);

      server.failLogging = false;
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(server.loggingDraftCalls.map((request) => request['text']), [
        note,
        note,
      ]);
      expect(server.messageSendCalls, isEmpty);
      expect(review, findsOneWidget);
      expect(find.textContaining('154.3 lb'), findsNWidgets(2));
      expect(receipt, findsNothing);
    },
  );

  testWidgets(
    'Coach restores an edited draft and its saved receipt from disk while offline',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('coach-review-');
      addTearDown(() => directory.deleteSync(recursive: true));
      final file = File(
        '${directory.path}${Platform.pathSeparator}workouts.db',
      );
      final server = _FakeCoachServer();
      const note = 'Bench press 2x8 at 70 kg';
      final sendButton = find.byKey(const Key('chat-send'));
      final reviewButton = find.byKey(const Key('coach-open-draft-review'));

      Future<void> launch(WorkoutDatabase database) async {
        final links = CoachConversationLinkStore.inMemory();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workoutDatabaseProvider.overrideWithValue(database),
              coachLinkStoreProvider.overrideWithValue(links),
              coachRepositoryProvider.overrideWithValue(
                _buildRepo(server, links),
              ),
              workoutRepositoryProvider.overrideWith(
                (ref) => _RecordingWorkoutRepository(
                  ref.watch(localWorkoutRepositoryProvider),
                  [],
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.light),
              home: CoachChatScreen(
                purpose: CoachPurpose.logging,
                onReviewProgram: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final firstDatabase = WorkoutDatabase(NativeDatabase(file));
      await launch(firstDatabase);
      await tester.enterText(find.byKey(const Key('chat-input')), note);
      await tester.pump();
      await tester.tap(sendButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SET 1'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '12');
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('coach-draft-change-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to input'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '11/24/2025');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('2025-11-24'), findsOneWidget);

      await tester.tap(find.byKey(const Key('coach-draft-back')));
      await tester.pumpAndSettle();
      await tester.tap(reviewButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('12 reps'), findsOneWidget);
      expect(server.loggingDraftCalls, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      // Simulate an existing v2 database with the unsaved draft already on disk.
      await firstDatabase.customStatement('DROP TABLE coach_workout_receipts');
      await firstDatabase.customStatement('PRAGMA user_version = 2');
      await firstDatabase.close();

      server.unavailable = true;
      final restartedDatabase = WorkoutDatabase(NativeDatabase(file));
      await launch(restartedDatabase);
      expect(find.text('Resume review'), findsOneWidget);
      final store = CoachLoggingDraftStore(
        LocalWorkoutRepository(restartedDatabase),
      );
      expect(await store.read('user-2'), isNull);
      final liveSessions = LocalWorkoutSessionRepository(
        WorkoutRepository(
          Dio(),
          LocalWorkoutRepository(restartedDatabase),
          getUid: () => 'user-1',
        ),
      );
      expect(await liveSessions.latestDraft(), isNull);
      await tester.tap(reviewButton);
      await tester.pumpAndSettle();
      expect(find.text('2025-11-24'), findsOneWidget);
      expect(find.textContaining('12 reps'), findsOneWidget);
      expect(server.loggingDraftCalls, hasLength(1));
      await tester.tap(find.text('Original note'));
      await tester.pumpAndSettle();
      expect(find.text(note), findsOneWidget);

      await tester.tap(find.byKey(const Key('coach-draft-approve')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('coach-draft-confirm-save')));
      await tester.pumpAndSettle();
      expect(await store.read('user-1'), isNull);
      expect(await store.readReceipts('user-2'), isEmpty);
      final savedReceipt = (await store.readReceipts('user-1')).single;
      expect(savedReceipt.exercises.first.sets.first.reps, 12);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await restartedDatabase.close();

      final reopenedDatabase = WorkoutDatabase(NativeDatabase(file));
      addTearDown(reopenedDatabase.close);
      await launch(reopenedDatabase);
      final receipt = find.byKey(const Key('coach-workout-receipt'));
      expect(receipt, findsOneWidget);
      for (final label in [
        'Your workout was saved.',
        'Barbell Bench Press',
        '12',
      ]) {
        expect(
          find.descendant(of: receipt, matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(server.loggingDraftCalls, hasLength(1));
      expect(server.messageSendCalls, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      server.unavailable = false;
      server.conversations['conv-logging']!['messages'] = [
        for (var i = 24; i > 0; i--)
          {
            'id': 'previous-reply-$i',
            'role': 'assistant',
            'text': 'Earlier Coach reply $i about the workout.',
            'createdAtUtc': savedReceipt.savedAt
                .subtract(Duration(minutes: i))
                .toIso8601String(),
          },
      ];
      await launch(reopenedDatabase);
      final feed = find.byKey(const Key('chat-feed'));
      expect(receipt, findsOneWidget);
      final gapBelowReceipt =
          tester.getBottomRight(feed).dy - tester.getBottomRight(receipt).dy;
      expect(gapBelowReceipt, inInclusiveRange(0, 40));
      expect(server.loggingDraftCalls, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Legacy chat screen remains intact while its hub entry is hidden',
    (tester) async {
      final server = _FakeCoachServer();
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(server, store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [coachRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: LegacyCoachChatsScreen(onReviewProgram: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('legacy-coach-chats-screen')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('legacy-chat-conv-legacy-1')));
      await tester.pumpAndSettle();
      expect(find.text('Old coach question'), findsOneWidget);
    },
  );

  testWidgets(
    'Program chat drafts custom workouts, restores edits and saves one workout at a time',
    (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FakeCoachServer();
      final store = CoachConversationLinkStore.inMemory();
      final repo = _buildRepo(server, store);
      final database = WorkoutDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final workoutApi = Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
        ..httpClientAdapter = server;

      Future<void> launch() => tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutDatabaseProvider.overrideWithValue(database),
            coachLinkStoreProvider.overrideWithValue(store),
            coachRepositoryProvider.overrideWithValue(repo),
            workoutRepositoryProvider.overrideWithValue(
              WorkoutRepository(
                workoutApi,
                LocalWorkoutRepository(database),
                getAuthToken: ({bool forceRefresh = false}) async =>
                    'test-token',
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CoachChatScreen(
              purpose: CoachPurpose.programCreation,
              onReviewProgram: (_) => fail('Used the legacy review flow'),
              catalogue: const [
                {'id': 'push-up', 'name': 'Push-up'},
              ],
            ),
          ),
        ),
      );
      await launch();
      await tester.pumpAndSettle();

      final input = find.byKey(const Key('chat-input'));
      final send = find.byKey(const Key('chat-send'));
      await tester.tap(find.byKey(const Key('chat-suggestions')));
      await tester.pumpAndSettle();
      final suggestions = find.byKey(const Key('coach-suggestions-dialog'));
      expect(
        find.descendant(of: suggestions, matching: find.byType(OutlinedButton)),
        findsNWidgets(3),
      );
      final starter = find.byKey(const Key('coach-suggested-message-2'));
      final label = find.descendant(of: starter, matching: find.byType(Text));
      expect(tester.widget<Text>(label).overflow, TextOverflow.ellipsis);
      await tester.tap(starter);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input).controller!.text,
        'Build a Push / Pull / Legs split',
      );
      expect(server.coachProgramRequests, isEmpty);

      Future<void> sendMessage(String text) async {
        await tester.enterText(input, text);
        await tester.pump();
        await tester.tap(send);
        await tester.pumpAndSettle();
      }

      await sendMessage('Can you help me plan?');
      expect(find.text('How much time do you have?'), findsOneWidget);
      expect(find.text('Review workout'), findsNothing);
      // The server committed the turn, but the client never cached its response.
      server.loseNextDraftResponse = true;
      await sendMessage('Chest and Back, then Legs and Core');
      expect(find.text('Review workout'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await launch();
      await tester.pumpAndSettle();
      expect(server.coachProgramRequests, hasLength(2));
      expect(find.text('Chest & Back'), findsOneWidget);
      expect(find.text('Legs & Core'), findsOneWidget);
      expect(find.text('Review workout'), findsNWidgets(2));
      expect(server.programProposalCalls, isEmpty);
      expect(server.programSaves, isEmpty);

      Finder reviewAction(String name) {
        final card = find.ancestor(
          of: find.text(name),
          matching: find.byType(Card),
        );
        return find.descendant(of: card, matching: find.text('Review workout'));
      }

      await tester.tap(reviewAction('Chest & Back'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'My Upper Workout');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      server.unavailable = true;
      await launch();
      await tester.pumpAndSettle();
      expect(find.text('My Upper Workout'), findsOneWidget);
      expect(find.text('Legs & Core'), findsOneWidget);
      expect(server.coachProgramRequests, hasLength(2));

      await tester.tap(reviewAction('My Upper Workout'));
      await tester.pumpAndSettle();
      final save = find.text('SAVE PROGRAM');
      server.failNextProgramSave = true;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Program save failed. Try again.'), findsOneWidget);
      final banner = find.byKey(const Key('coach-program-saved-banner'));
      expect(banner, findsNothing);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(server.programSaves, hasLength(2));
      expect(server.programSaves.first['clientProgramId'], isNotEmpty);
      expect(
        server.programSaves.first['clientProgramId'],
        server.programSaves.last['clientProgramId'],
      );
      expect(server.programSaves.last['name'], 'My Upper Workout');
      expect(find.text('Legs & Core'), findsOneWidget);
      final receipt = find.byKey(
        Key(
          'coach-program-receipt-${server.programSaves.last['clientProgramId']}',
        ),
      );
      expect(
        find.descendant(of: receipt, matching: find.text('My Upper Workout')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Push-up')),
        findsOneWidget,
      );
      final success = find.descendant(
        of: banner,
        matching: find.byIcon(Icons.check_circle_outline),
      );
      expect(
        tester.widget<Icon>(success).color,
        tester.element(banner).gym.green,
      );
      expect(server.coachProgramRequests, hasLength(2));

      await tester.tap(reviewAction('Legs & Core'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Legs & Core'), findsNothing);
      expect(server.programSaves, hasLength(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      server.unavailable = false;
      await launch();
      await tester.pumpAndSettle();
      expect(receipt, findsOneWidget);
      expect(find.text('Review workout'), findsNothing);
      expect(find.text('Legs & Core'), findsNothing);
      expect(
        server.programSaves.last['coachConversationId'],
        'conv-program_creation',
      );
      await sendMessage('Make a quick workout');
      await tester.tap(find.byKey(const Key('chat-suggestions')));
      await tester.pumpAndSettle();
      await tester.tap(starter);
      await tester.pumpAndSettle();
      expect(server.coachProgramRequests, hasLength(3));
      await tester.tap(send);
      await tester.pumpAndSettle();
      final drafts = CoachProgramDraftStore(LocalWorkoutRepository(database));
      expect(
        (await drafts.read('user-1')).map((draft) => draft.proposal['name']),
        ['Quick workout', 'Push', 'Pull', 'Legs'],
      );
      expect(await drafts.read('user-2'), isEmpty);
      expect(server.coachProgramRequests, hasLength(4));
    },
  );
}
