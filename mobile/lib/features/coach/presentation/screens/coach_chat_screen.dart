import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/storage/local_workout_repository.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../../moderation/data/moderation_repository.dart';
import '../../../moderation/presentation/report_dialog.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../../profile/presentation/widgets/goals_preferences_fields.dart';
import '../../../workouts/domain/workout_library_repository.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../../workouts/presentation/controllers/workout_providers.dart';
import '../../../workouts/presentation/screens/program_editor_screen.dart';
import '../../application/coach_models.dart';
import '../../application/coach_purpose.dart';
import '../../data/coach_logging_draft_store.dart';
import '../../data/coach_program_draft_store.dart';
import '../../data/coach_repository.dart';
import '../widgets/coach_action_dialog.dart';
import '../widgets/coach_avatar.dart';
import '../widgets/coach_composer.dart';
import '../widgets/coach_exercise_confirmation_card.dart';
import '../widgets/coach_message_bubble.dart';
import '../widgets/coach_permission_banner.dart';
import '../widgets/coach_workout_receipt_card.dart';
import 'coach_draft_review_screen.dart';
import 'coach_history_import_screen.dart';

/// Shared conversational AI Coach screen tailored to a server-owned [purpose]
/// (`logging`, `insights`, `nutrition`, `program_creation`) or an existing
/// [legacyConversationId].
class CoachChatScreen extends ConsumerStatefulWidget {
  const CoachChatScreen({
    required this.onReviewProgram,
    this.purpose,
    this.initialPrompt,
    this.canStartSuggestedWorkout = false,
    this.legacyConversationId,
    this.catalogue = const [],
    this.onWorkoutSaved,
    this.onProgramSaved,
    this.onCustomExerciseCreated,
    super.key,
  });

  final ValueChanged<Map<String, dynamic>> onReviewProgram;
  final CoachPurpose? purpose;

  /// An explicitly picked suggestion pre-fills the composer; it never transmits a message.
  final String? initialPrompt;
  final bool canStartSuggestedWorkout;
  final String? legacyConversationId;
  final List<Map<String, dynamic>> catalogue;
  final VoidCallback? onWorkoutSaved;
  final VoidCallback? onProgramSaved;
  final ValueChanged<Map<String, dynamic>>? onCustomExerciseCreated;

  @override
  ConsumerState<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends ConsumerState<CoachChatScreen> {
  static const _legacyPrompts = [
    'Help me choose my next workout',
    'How should I warm up?',
    'How has my training been lately?',
  ];

  final _draft = TextEditingController();
  final _scroll = ScrollController();

  List<CoachMessageItem> _messages = [];
  late List<Map<String, dynamic>> _catalogue;
  String? _conversationId;
  String? _error;
  bool _loading = true;
  bool _available = false;
  bool _sending = false;
  bool _permissionBusy = false;
  bool _exerciseConfirmBusy = false;
  CancelToken? _sendCancel;
  Uint8List? _imageBytes;

  CoachPermissionState? _permission;
  DateTime _selectedWorkoutDate = DateTime.now();
  late final String? _conversationOwner;
  String? get _loggingOwner =>
      widget.purpose == CoachPurpose.logging ? _conversationOwner : null;
  String? get _programOwner => widget.purpose == CoachPurpose.programCreation
      ? _conversationOwner
      : null;
  List<CoachProgramDraft> _programDrafts = [];
  CoachLoggingSession? _loggingSession;
  bool _showExerciseConfirmation = true;
  bool _reviewOpen = false;
  String? _startingProgram;

  CoachRepository get _repo => ref.read(coachRepositoryProvider);
  CoachPurposeConfig? get _config =>
      widget.purpose == null ? null : coachConfigFor(widget.purpose!);
  bool get _isLegacy => widget.purpose == null;

  List<String> _suggestedMessages(bool imperial) =>
      _config?.promptsFor(imperial: imperial) ?? _legacyPrompts;

  @override
  void initState() {
    super.initState();
    _catalogue = List<Map<String, dynamic>>.from(widget.catalogue);
    _conversationOwner = _repo.currentOwnerUid;
    _draft.text = widget.initialPrompt ?? '';
    _open(restoreDraft: true);
  }

  @override
  void dispose() {
    _sendCancel?.cancel();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _open({bool restoreDraft = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    if (restoreDraft) {
      await Future.wait([
        _restoreLoggingDraft(),
        _restoreWorkoutReceipts(),
        _restoreProgramDrafts(),
      ]);
    }
    if (!mounted) return;
    try {
      final status = await _repo.getStatus();
      CoachConversationDetail detail;
      CoachPermissionState? permission;

      if (widget.purpose != null) {
        detail = await _repo.openPurposeConversation(widget.purpose!);
        try {
          final permissions = await _repo.listPermissions();
          for (final item in permissions) {
            if (item.purpose == widget.purpose) {
              permission = item;
              break;
            }
          }
        } catch (_) {
          permission = CoachPermissionState(
            purpose: widget.purpose!,
            status: 'unset',
            granted: false,
          );
        }
      } else if (widget.legacyConversationId != null) {
        detail = await _repo.getConversation(widget.legacyConversationId!);
      } else {
        final list = await _repo.listConversations();
        if (list.isEmpty) {
          final created = await _repo.ensurePurposeConversation(
            CoachPurpose.insights,
          );
          detail = await _repo.getConversation(created.id);
        } else {
          detail = await _repo.getConversation(list.first.id);
        }
      }

      if (!mounted || _conversationOwner != _repo.currentOwnerUid) return;
      final pending = detail.pendingProgramDrafts;
      if (widget.purpose == CoachPurpose.programCreation && pending != null) {
        // The server owns membership; the local copy owns unsaved editor changes.
        // Retain pre-upgrade, local-only drafts, but never resurrect resolved ones.
        final edits = {
          for (final d in _programDrafts)
            if (d.conversationId == detail.id) d.id: d,
        };
        await _keepProgramDrafts([
          for (final d in _programDrafts)
            if (d.conversationId == null) d,
          for (final proposal in pending)
            edits[proposal['draftId']] ?? _newProgramDraft(proposal, detail.id),
        ]);
      }
      if (!mounted || _conversationOwner != _repo.currentOwnerUid) return;
      setState(() {
        _conversationId = detail.id;
        _available = status.available;
        final receipts = _messages.where(
          (message) =>
              message.workoutReceipt != null || message.programReceipt != null,
        );
        _messages = [...detail.messages, ...receipts]
          ..sort((a, b) => a.createdAtUtc.compareTo(b.createdAtUtc));
        _permission = permission;
        _loading = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CoachApiException ? error.message : 'Could not load your conversation. Check your connection and retry.';
      });
    }
  }

  Future<void> _restoreLoggingDraft() async {
    final owner = _loggingOwner;
    if (owner == null) return;
    try {
      final cached = await ref.read(coachLoggingDraftStoreProvider).read(owner);
      if (cached == null || !mounted || owner != _repo.currentOwnerUid) return;
      setState(() {
        _loggingSession = cached;
        _selectedWorkoutDate =
            DateTime.tryParse(cached.requestedDate) ?? _selectedWorkoutDate;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not restore your workout draft.');
      }
    }
  }

  Future<void> _restoreWorkoutReceipts() async {
    final owner = _loggingOwner;
    if (owner == null) return;
    try {
      final receipts = await ref
          .read(coachLoggingDraftStoreProvider)
          .readReceipts(owner);
      if (receipts.isEmpty || !mounted || owner != _repo.currentOwnerUid) {
        return;
      }
      setState(
        () =>
            _messages.addAll(receipts.map(CoachMessageItem.fromWorkoutReceipt)),
      );
      _scrollToBottom();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not restore saved workout receipts.');
      }
    }
  }

  Future<void> _keepLoggingDraft(CoachLoggingSession session) async {
    setState(() => _loggingSession = session);
    final owner = _loggingOwner;
    if (owner == null || owner != _repo.currentOwnerUid) return;
    try {
      await ref.read(coachLoggingDraftStoreProvider).write(owner, session);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not keep your workout draft on this device.',
        );
      }
    }
  }

  Future<void> _restoreProgramDrafts() async {
    final owner = _programOwner;
    if (owner == null) return;
    try {
      final store = ref.read(coachProgramDraftStoreProvider);
      final drafts = await store.read(owner);
      final receipts = await store.readReceipts(owner);
      if (!mounted || owner != _repo.currentOwnerUid) return;
      setState(() {
        _programDrafts = drafts;
        _messages.addAll(receipts.map(CoachMessageItem.fromProgramReceipt));
      });
      if (receipts.isNotEmpty) _scrollToBottom();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not restore your program drafts.');
      }
    }
  }

  Future<void> _keepProgramDrafts(
    List<CoachProgramDraft> drafts, {
    CoachProgramReceipt? saved,
  }) async {
    final owner = _programOwner;
    if (!mounted || owner != _repo.currentOwnerUid) return;
    setState(() {
      _programDrafts = drafts;
      if (saved != null) {
        _messages.add(CoachMessageItem.fromProgramReceipt(saved));
      }
    });
    if (owner == null) return;
    try {
      await ref
          .read(coachProgramDraftStoreProvider)
          .write(owner, drafts, saved: saved);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not keep your program drafts on this device.',
        );
      }
    }
  }

  Future<void> _reviewProgramDraft(CoachProgramDraft draft) async {
    if (_reviewOpen || _sending) return;
    final library = ref.read(workoutLibraryRepositoryProvider);
    CoachProgramReceipt? receipt;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() => _reviewOpen = true);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProgramEditorScreen(
          existing: library.programFromProposal(draft.proposal, _catalogue),
          asNew: true,
          catalogue: _catalogue,
          imperial: ref.read(useImperialUnitsProvider),
          onDraftChanged: (request) => unawaited(
            _keepProgramDrafts([
              for (final existing in _programDrafts)
                if (existing.id == draft.id)
                  (
                    id: draft.id,
                    conversationId: draft.conversationId,
                    proposal: {
                      'name': request.name,
                      'description': request.description,
                      'exercises': request.exercises,
                    },
                  )
                else
                  existing,
            ]),
          ),
          onDiscard: draft.conversationId == null
              ? null
              : () async {
                  if (_programOwner != _repo.currentOwnerUid) {
                    throw StateError('Account changed.');
                  }
                  await _repo.discardProgramDraft(
                    draft.conversationId!,
                    draft.id,
                  );
                },
          onSave: (request) async {
            if (_programOwner != _repo.currentOwnerUid) {
              throw const ProgramSaveFailure(
                'Account changed. Reopen the conversation.',
              );
            }
            final program = await library.saveProgram(
              ProgramSaveRequest(
                name: request.name,
                description: request.description,
                exercises: request.exercises,
                clientProgramId: draft.id,
                coachConversationId: draft.conversationId,
              ),
            );
            final names = {
              for (final exercise in _catalogue)
                exercise['id']: exercise['name'],
            };
            receipt = (
              id: draft.id,
              name: program?.name ?? request.name,
              exercises:
                  program?.moves ??
                  [
                    for (final exercise in request.exercises)
                      (exercise['exerciseName'] ??
                              names[exercise['exerciseId']] ??
                              exercise['exerciseId'])
                          .toString(),
                  ],
              savedAt: DateTime.now().toUtc(),
            );
          },
        ),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      await _keepProgramDrafts(
        _programDrafts.where((item) => item.id != draft.id).toList(),
        saved: receipt,
      );
      if (!mounted) return;
    }
    setState(() => _reviewOpen = false);
    if (saved == true) {
      widget.onProgramSaved?.call();
      _scrollToBottom();
      _showSavedBanner(
        'Workout saved to My Programs.',
        const Key('coach-program-saved-banner'),
      );
    }
  }

  void _showSavedBanner(String message, Key key) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: context.gym.card,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: PreferencesStatusBanner(
          key: key,
          message: message,
          isError: false,
        ),
      ),
    );
  }

  CoachProgramDraft _newProgramDraft(
    Map<String, dynamic> proposal,
    String conversationId,
  ) {
    final names = {for (final item in _catalogue) item['id']: item['name']};
    return (
      id:
          proposal['draftId'] as String? ??
          LocalWorkoutRepository.newOperationId(),
      conversationId: proposal['draftId'] == null ? null : conversationId,
      proposal: {
        ...proposal,
        'exercises': [
          for (final exercise
              in (proposal['exercises'] as List).cast<Map<String, dynamic>>())
            {
              ...exercise,
              'exerciseName':
                  names[exercise['exerciseId']] ?? exercise['exerciseName'],
            },
        ],
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.minScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _setPermission({required bool granted}) async {
    final purpose = widget.purpose;
    if (purpose == null || _permissionBusy) return;
    setState(() {
      _permissionBusy = true;
      _error = null;
    });
    try {
      final updated = granted
          ? await _repo.updatePermission(purpose, granted: true)
          : (_permission?.granted == true
                ? await _repo.revokePermission(purpose)
                : await _repo.updatePermission(purpose, granted: false));
      if (!mounted) return;
      setState(() {
        _permission = updated;
        _permissionBusy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _permissionBusy = false;
        _error = error is CoachApiException
            ? error.message
            : 'Could not update permission.';
      });
    }
  }

  Future<void> _showPermissionDialog() async {
    final config = _config;
    final permission = _permission;
    if (config == null || permission == null || _permissionBusy) return;
    final colors = context.gym;
    final granted = permission.granted;
    final choice = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CoachActionDialog(
        key: const Key('coach-permission-dialog'),
        icon: Icons.shield_outlined,
        title: 'Data access',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(config.permissionDescription),
            const SizedBox(height: 12),
            Text(
              granted
                  ? 'Access is on for ${config.title}. You can revoke it here at any time.'
                  : 'Chat remains available with limited context when access is off. You can change access here at any time.',
              style: GymTypography.body(color: colors.muted, height: 1.4),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            key: Key(
              granted ? 'coach-permission-revoke' : 'coach-permission-decline',
            ),
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(granted || permission.isUnset ? false : null),
            child: Text(granted ? 'Revoke access' : 'Not now'),
          ),
          FilledButton(
            key: Key(
              granted ? 'coach-permission-done' : 'coach-permission-allow',
            ),
            style: CoachActionDialog.primaryButtonStyle(dialogContext),
            onPressed: () =>
                Navigator.of(dialogContext).pop(granted ? null : true),
            child: Text(granted ? 'Done' : 'Allow access'),
          ),
        ],
      ),
    );
    if (mounted && choice != null) await _setPermission(granted: choice);
  }

  Future<void> _pickWorkoutDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedWorkoutDate.isAfter(now)
          ? now
          : _selectedWorkoutDate,
      firstDate: DateTime(2015),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _selectedWorkoutDate = picked);
    }
  }

  void _fillComposer(String message) {
    setState(() {
      _draft.value = TextEditingValue(
        text: message,
        selection: TextSelection.collapsed(offset: message.length),
      );
    });
  }

  Future<void> _showSuggestedMessages() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final suggestions = _suggestedMessages(ref.read(useImperialUnitsProvider));
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.gym;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            CoachActionDialog(
              key: const Key('coach-suggestions-dialog'),
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Suggested messages',
              content: SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (index, prompt) in suggestions.take(3).indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          key: Key('coach-suggested-message-$index'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.text,
                            backgroundColor: colors.fill,
                            side: BorderSide(color: colors.hairline),
                            alignment: AlignmentDirectional.centerStart,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(prompt),
                          child: Text(
                            prompt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (mounted && selected != null) _fillComposer(selected);
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 1_000_000) {
        setState(
          () =>
              _error = 'Image must be 1 MB or smaller. Choose a smaller photo.',
        );
        return;
      }
      if (!_supportedImage(bytes)) {
        setState(() => _error = 'Only JPEG and PNG images are supported.');
        return;
      }
      setState(() {
        _imageBytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not add this photo.');
    }
  }

  bool _supportedImage(Uint8List bytes) =>
      bytes.length >= 3 &&
          bytes[0] == 0xff &&
          bytes[1] == 0xd8 &&
          bytes[2] == 0xff ||
      bytes.length >= 4 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47;

  Future<void> _send() async {
    final originalText = _draft.text;
    final isLogging = widget.purpose == CoachPurpose.logging;
    final value = isLogging ? originalText : originalText.trim();
    final image = _imageBytes;
    final conversationId = _conversationId;
    if ((value.trim().isEmpty && image == null) ||
        conversationId == null ||
        !_available ||
        _sending ||
        _reviewOpen ||
        _exerciseConfirmBusy) {
      return;
    }
    final cached = _loggingSession;
    final requestedDate = _formatDate(_selectedWorkoutDate);
    if (isLogging &&
        image == null &&
        cached != null &&
        cached.draft.isReady &&
        cached.note == value &&
        cached.requestedDate == requestedDate) {
      _draft.clear();
      await _openDraftReview(cached);
      return;
    }

    final pendingMessage = CoachMessageItem(
      role: 'user',
      text: value,
      imageData: image == null ? null : base64Encode(image),
      createdAtUtc: DateTime.now().toUtc(),
    );
    _draft.clear();
    setState(() {
      _sending = true;
      _error = null;
      _imageBytes = null;
      _messages.add(pendingMessage);
    });
    _scrollToBottom();

    final cancel = CancelToken();
    _sendCancel = cancel;
    CoachLoggingSession? sessionToReview;
    try {
      final CoachMessageItem reply;
      if (isLogging) {
        final pending =
            cached != null &&
                !cached.draft.isReady &&
                cached.reviewEdits == null
            ? cached
            : null;
        final result = await _repo.sendLoggingMessage(
          conversationId: conversationId,
          text: value,
          workoutDate: requestedDate,
          pendingWorkoutNote: pending?.note,
          pendingWorkoutDate: pending?.requestedDate,
          imageBytes: image,
          cancelToken: cancel,
        );
        if (!mounted) return;
        if (!result.isReply) {
          final continued = result.continuesDraft ? pending : null;
          final session = CoachLoggingSession(
            note: result.originalText,
            requestedDate: continued?.requestedDate ?? requestedDate,
            operationId:
                continued?.operationId ??
                LocalWorkoutRepository.newOperationId(),
            draft: result,
          );
          setState(() => _showExerciseConfirmation = true);
          await _keepLoggingDraft(session);
          if (result.isReady) sessionToReview = session;
        }
        reply = CoachMessageItem(
          id: result.assistantMessageId,
          role: 'assistant',
          text: result.isReady
              ? 'Your workout draft is ready to review.'
              : result.clarificationQuestion ?? result.summary,
          createdAtUtc: result.createdAtUtc ?? DateTime.now().toUtc(),
        );
      } else {
        final result = await _repo.sendMessage(
          conversationId: conversationId,
          purpose: widget.purpose?.apiValue ?? 'legacy',
          text: value,
          imageBytes: image,
          cancelToken: cancel,
        );
        if (!mounted) return;
        if (result.programs.isNotEmpty) {
          await _keepProgramDrafts([
            ..._programDrafts,
            for (final proposal in result.programs)
              _newProgramDraft(proposal, conversationId),
          ]);
        }
        reply = CoachMessageItem(
          id: result.assistantMessageId,
          role: 'assistant',
          text: result.text,
          program: result.program,
          createdAtUtc: result.createdAtUtc,
        );
      }
      if (!mounted) return;
      setState(() => _messages.add(reply));
      _scrollToBottom();
    } on CoachApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.remove(pendingMessage);
        _imageBytes = image;
        _draft.text = value;
        if (error.isNotConfigured) _available = false;
        _error = error.isCancelled
            ? 'Request cancelled. Your message was not sent.'
            : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.remove(pendingMessage);
        _imageBytes = image;
        _draft.text = value;
        _error = 'Coach is unavailable. Your message was not saved.';
      });
    } finally {
      if (identical(_sendCancel, cancel)) _sendCancel = null;
      if (mounted) setState(() => _sending = false);
    }
    if (mounted &&
        sessionToReview != null &&
        ModalRoute.of(context)?.isCurrent == true) {
      await _openDraftReview(sessionToReview);
    }
  }

  Future<void> _confirmCreateCustomExercise(
    CoachLoggingDraftExercise entry,
  ) async {
    if (_exerciseConfirmBusy || entry.primaryTargetId == null) return;
    setState(() {
      _exerciseConfirmBusy = true;
      _error = null;
    });
    try {
      final created = await _repo.createCustomExercise(
        name: entry.exerciseName,
        category: entry.category,
        primaryTargetId: entry.primaryTargetId!,
        confirmed: true,
      );
      if (!mounted) return;
      _catalogue = [..._catalogue, created];
      widget.onCustomExerciseCreated?.call(created);
      await _applyExerciseResolution(
        entry,
        resolvedId: created['id'] as String,
        resolvedName: created['name'] as String,
        resolvedTargetId:
            (created['primaryTarget'] as Map?)?['id'] as String? ??
            entry.primaryTargetId,
        resolvedTargetLabel:
            (created['primaryTarget'] as Map?)?['label'] as String? ??
            entry.primaryTargetLabel,
      );
    } on CoachApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not create custom exercise.');
    } finally {
      if (mounted) setState(() => _exerciseConfirmBusy = false);
    }
  }

  Future<void> _applyExerciseResolution(
    CoachLoggingDraftExercise targetEntry, {
    required String resolvedId,
    required String resolvedName,
    String? resolvedTargetId,
    String? resolvedTargetLabel,
  }) async {
    final session = _loggingSession;
    if (session == null || _reviewOpen || _sending) return;
    final draft = session.draft;
    final updatedExercises = draft.exercises.map((item) {
      if (identical(item, targetEntry)) {
        return item.copyWith(
          exerciseId: resolvedId,
          exerciseName: resolvedName,
          matched: true,
          primaryTargetId: resolvedTargetId ?? item.primaryTargetId,
          primaryTargetLabel: resolvedTargetLabel ?? item.primaryTargetLabel,
          regionKnown: true,
          missingFields: item.missingFields
              .where((f) => f != 'unmatched_exercise' && f != 'muscle_region')
              .toList(),
        );
      }
      return item;
    }).toList();

    final hasRemainingUnmatched = updatedExercises.any((e) => !e.matched);
    final remainingUnresolved = draft.unresolvedFields
        .where((f) => hasRemainingUnmatched || f != 'unmatched_exercise')
        .toList();
    final nowReady =
        remainingUnresolved.isEmpty &&
        updatedExercises.isNotEmpty &&
        updatedExercises.every(
          (e) => e.matched && e.sets != null && e.repetitions != null,
        );

    final updatedDraft = draft.copyWith(
      status: nowReady ? 'ready' : 'needs_clarification',
      exercises: updatedExercises,
      unresolvedFields: remainingUnresolved,
    );
    final updatedSession = session.copyWith(draft: updatedDraft);
    await _keepLoggingDraft(updatedSession);
    if (mounted && nowReady && ModalRoute.of(context)?.isCurrent == true) {
      await _openDraftReview(updatedSession);
    }
  }

  Future<void> _openHistoryImport() async {
    final owner = _loggingOwner;
    if (owner == null || owner != _repo.currentOwnerUid) return;
    var saved = false;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CoachHistoryImportScreen(
          owner: owner,
          catalogue: _catalogue,
          onWorkoutSaved: widget.onWorkoutSaved,
          onReceipt: (receipt) {
            if (!mounted || owner != _repo.currentOwnerUid) return;
            saved = true;
            setState(
              () => _messages.add(CoachMessageItem.fromWorkoutReceipt(receipt)),
            );
          },
        ),
      ),
    );
    if (mounted && saved) _scrollToBottom();
  }

  Future<void> _openDraftReview(CoachLoggingSession session) async {
    if (_reviewOpen || _sending) return;
    setState(() => _reviewOpen = true);
    final result = await Navigator.of(context).push<CoachDraftReviewResult>(
      MaterialPageRoute<CoachDraftReviewResult>(
        builder: (_) => CoachDraftReviewScreen(
          draft: session.draft.copyWith(
            proposedWorkoutDate:
                session.draft.proposedWorkoutDate ?? session.requestedDate,
          ),
          catalogue: _catalogue,
          operationId: session.operationId,
          reportOwnerUid: _conversationOwner,
          reviewEdits: session.reviewEdits,
          onDraftEdited: (edits) =>
              _keepLoggingDraft(session.copyWith(reviewEdits: edits)),
          onWorkoutSaved: widget.onWorkoutSaved,
        ),
      ),
    );
    if (!mounted) return;
    final receipt = result?.receipt;
    if (result != null && receipt == null) {
      final owner = _loggingOwner;
      try {
        if (owner != null && owner == _repo.currentOwnerUid) {
          await ref.read(coachLoggingDraftStoreProvider).remove(owner);
        }
        if (!mounted) return;
        setState(() => _loggingSession = null);
      } catch (_) {
        if (mounted) {
          setState(() => _error = 'Could not discard your workout draft.');
        }
      }
    }
    if (!mounted) return;
    setState(() => _reviewOpen = false);
    if (receipt != null) {
      setState(() {
        _loggingSession = null;
        if (_draft.text.trim() == session.note) _draft.clear();
        _messages.add(CoachMessageItem.fromWorkoutReceipt(receipt));
      });
      _scrollToBottom();
      _showSavedBanner(
        'Your workout changed.',
        const Key('coach-workout-saved-banner'),
      );
    }
  }

  Future<void> _proposeProgram() async {
    if (_sending || !_available) return;
    final instructionText = _draft.text.trim();
    setState(() {
      _sending = true;
      _error = null;
    });
    final cancel = CancelToken();
    _sendCancel = cancel;
    try {
      final proposal = await _repo.proposeProgram(
        instructions: instructionText.isEmpty ? null : instructionText,
        conversationId: widget.purpose == CoachPurpose.programCreation
            ? _conversationId
            : null,
        cancelToken: cancel,
      );
      if (!mounted) return;
      if (!cancel.isCancelled) widget.onReviewProgram(proposal);
    } on CoachApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.isNotConfigured) _available = false;
        _error = error.isCancelled ? 'Request cancelled.' : error.message;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = cancel.isCancelled ? 'Request cancelled.' : 'Could not generate a program. Check your goal and equipment in Profile.',
        );
      }
    } finally {
      if (identical(_sendCancel, cancel)) _sendCancel = null;
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isLogging = widget.purpose == CoachPurpose.logging;
    final accent = isLogging
        ? GymModeSwitch.selectedFill(context)
        : _config?.accentColor(colors) ?? colors.accent;
    final onAccent = isLogging
        ? Colors.white
        : _config?.onAccentColor(colors) ?? Colors.white;
    final progressTrack = isLogging ? accent.withValues(alpha: .16) : null;
    final confirmableUnmatched =
        _showExerciseConfirmation && _loggingSession?.reviewEdits == null
        ? _loggingSession?.draft.firstConfirmableUnmatched
        : null;

    return Scaffold(
      key: Key(
        widget.purpose == null
            ? 'coach-chat-legacy'
            : 'coach-chat-${widget.purpose!.apiValue}',
      ),
      backgroundColor: colors.background,
      body: Stack(
        children: [
          if (dark) ...[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(.8, -1.06),
                    radius: .78,
                    colors: [accent.withValues(alpha: .28), Colors.transparent],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-.9, -.84),
                    radius: .5,
                    colors: [accent.withValues(alpha: .10), Colors.transparent],
                  ),
                ),
              ),
            ),
          ],
          SafeArea(
            child: Column(
              children: [
                _header(context, accent),
                if (_loading)
                  LinearProgressIndicator(
                    color: accent,
                    backgroundColor: progressTrack,
                  ),
                if (_error != null) _errorBanner(context, accent),
                Expanded(
                  child: _messages.isEmpty && _programDrafts.isEmpty
                      ? _welcome(context, accent, onAccent)
                      : _feed(context, accent, onAccent),
                ),
                // Inline clarification / draft / exercise confirmation cards above composer
                if (isLogging && confirmableUnmatched != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.44,
                    ),
                    child: SingleChildScrollView(
                      child: CoachExerciseConfirmationCard(
                        imperial: ref.watch(useImperialUnitsProvider),
                        entry: confirmableUnmatched,
                        accent: accent,
                        onAccent: onAccent,
                        busy: _exerciseConfirmBusy || _sending || _reviewOpen,
                        onConfirmYes: () =>
                            _confirmCreateCustomExercise(confirmableUnmatched),
                        onChooseCandidate: (candidate) =>
                            _applyExerciseResolution(
                              confirmableUnmatched,
                              resolvedId: candidate.id,
                              resolvedName: candidate.name,
                              resolvedTargetId: candidate.primaryTargetId,
                              resolvedTargetLabel: candidate.primaryTargetLabel,
                            ),
                        onEditDraft: () => _openDraftReview(_loggingSession!),
                        onDismiss: () =>
                            setState(() => _showExerciseConfirmation = false),
                      ),
                    ),
                  )
                else if (isLogging && _loggingSession != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.32,
                    ),
                    child: SingleChildScrollView(
                      child: _loggingDraftStatusCard(context, accent, onAccent),
                    ),
                  ),
                if (_sending)
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          color: accent,
                          backgroundColor: progressTrack,
                        ),
                      ),
                      TextButton(
                        key: const Key('chat-cancel-send'),
                        onPressed: () => _sendCancel?.cancel(),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                CoachComposer(
                  controller: _draft,
                  accent: accent,
                  onAccent: onAccent,
                  hintText: _config?.composerHint ?? 'Ask your coach...',
                  enabled: _available && !_loading && !_exerciseConfirmBusy,
                  sending: _sending,
                  maxLength: isLogging ? 2000 : 1000,
                  imageBytes: _imageBytes,
                  onPickImage: _pickImage,
                  onRemoveImage: () => setState(() => _imageBytes = null),
                  onChanged: () => setState(() {}),
                  onSend: () => _send(),
                  topBar: isLogging ? _loggingDateChip(context, accent) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, Color accent) {
    final colors = context.gym;
    final title = _config?.title ?? 'Previous Coach Chat';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Row(
        children: [
          Semantics(
            button: true,
            container: true,
            excludeSemantics: true,
            label: 'Back',
            child: InkWell(
              key: const Key('chat-back'),
              onTap: () => Navigator.of(context).pop(),
              customBorder: const CircleBorder(),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.card,
                  border: Border.all(color: colors.text.withValues(alpha: .12)),
                ),
                child: Icon(Icons.chevron_left, size: 23, color: colors.text),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CoachAvatar(
            accent: accent,
            size: 36,
            badgeIcon: _config?.icon,
            avatarAsset: _config?.avatarAsset,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.display(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                Text(
                  _available ? 'Online · Server gateway' : 'Unavailable',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.body(fontSize: 11, color: colors.muted),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('chat-suggestions'),
            tooltip: 'Suggested messages',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            color: colors.text,
            onPressed: _sending ? null : _showSuggestedMessages,
          ),
          if (widget.purpose == CoachPurpose.logging)
            IconButton(
              key: const Key('coach-history-import'),
              tooltip: 'Import workout history',
              icon: const Icon(Icons.history_rounded),
              color: colors.text,
              onPressed: _sending || _loggingOwner == null
                  ? null
                  : _openHistoryImport,
            ),
          if (widget.purpose != null)
            IconButton(
              key: const Key('chat-permissions-menu'),
              tooltip: 'Data access settings',
              icon: const Icon(Icons.more_horiz_rounded),
              color: colors.text,
              onPressed: _permission != null && !_permissionBusy
                  ? _showPermissionDialog
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _nutritionDisclaimer(BuildContext context, Color accent) {
    final colors = context.gym;
    return Container(
      key: const Key('nutrition-disclaimer-banner'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_outlined, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _config!.disclaimerNotice!,
              style: GymTypography.body(
                fontSize: 11,
                color: colors.muted,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(BuildContext context, Color accent) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _error!,
              key: const Key('chat-error-text'),
              style: GymTypography.body(fontSize: 12, color: accent),
            ),
          ),
          TextButton(onPressed: _open, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _loggingDateChip(BuildContext context, Color accent) {
    final colors = context.gym;
    final busy = _sending || _reviewOpen || _exerciseConfirmBusy;
    return Align(
      alignment: Alignment.centerLeft,
      child: ActionChip(
        key: const Key('logging-date-picker'),
        avatar: const Icon(Icons.calendar_today_rounded, size: 15),
        iconTheme: IconThemeData(color: busy ? colors.muted : Colors.white),
        label: Text('Date: ${_formatDate(_selectedWorkoutDate)}'),
        labelStyle: GymTypography.body(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: busy ? colors.muted : Colors.white,
        ),
        backgroundColor: accent,
        disabledColor: accent.withValues(alpha: .14),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GymModeSwitch.optionRadius),
        ),
        onPressed: busy ? null : _pickWorkoutDate,
      ),
    );
  }

  Widget _loggingDraftStatusCard(
    BuildContext context,
    Color accent,
    Color onAccent,
  ) {
    final colors = context.gym;
    final session = _loggingSession!;
    final draft = session.draft;
    final edits = (session.reviewEdits?['exercises'] as List?)?.cast<Map>();
    final exerciseCount = edits?.length ?? draft.exercises.length;
    final setCount =
        edits?.fold<int>(
          0,
          (count, exercise) => count + (exercise['sets'] as List).length,
        ) ??
        draft.exercises.fold<int>(
          0,
          (count, exercise) => count + (exercise.sets ?? 0),
        );
    final canReview = draft.isReady || edits != null;
    final exerciseLabel = exerciseCount == 1 ? 'exercise' : 'exercises';
    final setLabel = setCount == 1 ? 'set' : 'sets';
    final details = canReview
        ? '$exerciseCount $exerciseLabel · $setCount $setLabel'
        : draft.unresolvedFields.contains('units')
        ? 'Which units did you use, kg or lb?'
        : 'Reply in chat with the missing details or edit the draft.';
    return Container(
      key: const Key('coach-logging-draft-card'),
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                canReview
                    ? Icons.check_circle_outline_rounded
                    : Icons.help_outline_rounded,
                color: accent,
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  canReview ? 'WORKOUT DRAFT READY' : 'CLARIFICATION NEEDED',
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .7,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            details,
            style: GymTypography.body(
              fontSize: 12,
              color: colors.text,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                key: const Key('coach-open-draft-review'),
                onPressed: _sending || _reviewOpen
                    ? null
                    : () => _openDraftReview(session),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                ),
                child: Text(canReview ? 'Resume review' : 'Edit draft'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _topContextBanners(BuildContext context, Color accent) => [
    if (_config?.disclaimerNotice != null)
      _nutritionDisclaimer(context, accent),
    if (_config != null && _permission != null)
      CoachPermissionBanner(
        config: _config!,
        permission: _permission!,
        busy: _permissionBusy,
        onManage: _showPermissionDialog,
      ),
  ];

  Widget _welcome(BuildContext context, Color accent, Color onAccent) {
    final colors = context.gym;
    final prompts = _suggestedMessages(ref.watch(useImperialUnitsProvider));
    return ListView(
      key: const Key('chat-welcome'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        ..._topContextBanners(context, accent),
        const SizedBox(height: 16),
        Center(
          child: CoachAvatar(
            accent: accent,
            size: 64,
            badgeIcon: _config?.icon,
            avatarAsset: _config?.avatarAsset,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'GYMVIA COACH',
          textAlign: TextAlign.center,
          style: GymTypography.display(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: accent,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _config?.welcomeHeadline ??
              'How can I help with\nyour training today?',
          textAlign: TextAlign.center,
          style: GymTypography.body(
            fontSize: 24,
            color: colors.text,
            height: 1.24,
            letterSpacing: -.6,
          ),
        ),
        if (_config?.welcomeDescription != null) ...[
          const SizedBox(height: 8),
          Text(
            _config!.welcomeDescription,
            textAlign: TextAlign.center,
            style: GymTypography.body(
              fontSize: 13,
              color: colors.muted,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 28),
        if (!_loading && !_available && _error == null) ...[
          Text(
            'AI coach is not available yet.',
            textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _open,
              child: const Text('Check again'),
            ),
          ),
        ],
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final prompt in prompts)
                  _promptChip(context, prompt, accent),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_available && _isLegacy)
          Center(
            child: FilledButton.icon(
              key: const Key('coach-generate-program'),
              onPressed: _sending ? null : _proposeProgram,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
              ),
              icon: const Icon(Icons.auto_awesome, size: 17),
              label: const Text('Generate an editable program'),
            ),
          ),
      ],
    );
  }

  Widget _promptChip(BuildContext context, String prompt, Color accent) {
    final colors = context.gym;
    return InkWell(
      key: Key('chat-prompt-$prompt'),
      onTap: _sending ? null : () => _fillComposer(prompt),
      borderRadius: BorderRadius.circular(99),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: colors.card,
          border: Border.all(color: accent.withValues(alpha: .32)),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            prompt,
            textAlign: TextAlign.center,
            style: GymTypography.body(
              fontSize: 12,
              color: _available ? colors.text : colors.muted,
            ),
          ),
        ),
      ),
    );
  }

  VoidCallback? _reportAction(CoachMessageItem message) {
    final owner = _conversationOwner;
    final id = message.id;
    if (message.role != 'assistant' ||
        owner == null ||
        id == null ||
        id.isEmpty) {
      return null;
    }
    return () => showModerationReportDialog(
      context,
      reporterUid: owner,
      target: ReportTarget.coachResponse(id: id),
    );
  }

  Widget _feed(BuildContext context, Color accent, Color onAccent) {
    final newestIsProgramReceipt = _messages.lastOrNull?.programReceipt != null;
    final draftCards = _programDrafts.map(
      (draft) => _programDraftCard(context, draft),
    );
    final children = <Widget>[
      ..._topContextBanners(context, accent),
      const SizedBox(height: 6),
      for (var index = 0; index < _messages.length; index++) ...[
        if (newestIsProgramReceipt && index == _messages.length - 1)
          ...draftCards,
        if (index == 0 ||
            !CoachDateDivider.sameDay(
              _messages[index].createdAtUtc.toLocal(),
              _messages[index - 1].createdAtUtc.toLocal(),
            ))
          CoachDateDivider(date: _messages[index].createdAtUtc.toLocal()),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: switch ((
            _messages[index].workoutReceipt,
            _messages[index].programReceipt,
          )) {
            (final receipt?, _) => CoachWorkoutReceiptCard(
              receipt: receipt,
              ownerUid: _loggingOwner,
            ),
            (_, final receipt?) => _savedProgramCard(context, receipt),
            _ => CoachMessageBubble(
              message: _messages[index],
              accent: accent,
              onAccent: onAccent,
              avatarAsset: _config?.avatarAsset,
              onReport: _reportAction(_messages[index]),
            ),
          },
        ),
        if (!_messages[index].isUser && _messages[index].program != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _sending
                  ? null
                  : () => widget.onReviewProgram(_messages[index].program!),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Review program'),
            ),
          ),
      ],
      if (!newestIsProgramReceipt) ...draftCards,
      if (_available && _isLegacy)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(
            child: FilledButton.icon(
              key: const Key('coach-generate-program'),
              onPressed: _sending ? null : _proposeProgram,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
              ),
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: const Text('Generate an editable program'),
            ),
          ),
        ),
    ];
    return ListView(
      controller: _scroll,
      key: const Key('chat-feed'),
      // Keep the newest message anchored while older history loads above it.
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: children.reversed.toList(),
    );
  }

  Future<void> _startSuggested(CoachProgramReceipt receipt) async {
    if (_startingProgram != null ||
        _programOwner == null ||
        _repo.currentOwnerUid != _programOwner) {
      return;
    }
    setState(() => _startingProgram = receipt.id);
    try {
      // Receipts retain display text, not the executable workout. Re-read the
      // signed-in owner's latest saved version; never reconstruct a deleted one.
      final library = await ref.read(workoutLibraryRepositoryProvider).load();
      if (!mounted ||
          _repo.currentOwnerUid != _programOwner ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final program = library.programs
          .where((p) => p.id == receipt.id)
          .firstOrNull;
      if (program == null || program.moves.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This saved workout is no longer available.'),
          ),
        );
      } else {
        Navigator.of(context).pop<TrainingProgram>(program);
      }
    } catch (_) {
      if (mounted && _repo.currentOwnerUid == _programOwner) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load this workout. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _startingProgram = null);
    }
  }

  Widget _savedProgramCard(BuildContext context, CoachProgramReceipt receipt) {
    final colors = context.gym;
    final count = receipt.exercises.length;
    return Card(
      key: Key('coach-program-receipt-${receipt.id}'),
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.red.withValues(alpha: .42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.red.withValues(alpha: .10),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, color: colors.green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Workout saved to My Programs.',
                    style: GymTypography.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  receipt.name,
                  style: GymTypography.display(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$count ${count == 1 ? 'exercise' : 'exercises'}',
                  style: GymTypography.body(color: colors.muted, fontSize: 12),
                ),
                Text(
                  receipt.exercises.join(' · '),
                  style: GymTypography.body(fontSize: 13),
                ),
                if (widget.canStartSuggestedWorkout && _programOwner != null)
                  FilledButton.icon(
                    key: ValueKey('coach-start-suggested-${receipt.id}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _startingProgram != null
                        ? null
                        : () => _startSuggested(receipt),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start suggested workout'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _programDraftCard(BuildContext context, CoachProgramDraft draft) {
    final colors = context.gym;
    final program = ref
        .read(workoutLibraryRepositoryProvider)
        .programFromProposal(draft.proposal, _catalogue);
    final count = program.moves.length;
    return Card(
      key: Key('coach-program-draft-${draft.id}'),
      color: colors.card,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              program.name.isEmpty ? 'Untitled workout' : program.name,
              style: GymTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (program.description.isNotEmpty)
              Text(
                program.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 6),
            Text(
              '$count ${count == 1 ? 'exercise' : 'exercises'}',
              style: GymTypography.body(color: colors.muted),
            ),
            Text(
              program.moves.join(' · '),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _sending || _reviewOpen
                  ? null
                  : () => _reviewProgramDraft(draft),
              style: CoachActionDialog.primaryButtonStyle(context),
              child: const Text('Review workout'),
            ),
          ],
        ),
      ),
    );
  }
}
