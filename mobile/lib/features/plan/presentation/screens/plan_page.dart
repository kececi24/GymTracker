import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../../plan_providers.dart';
import '../controllers/plan_controller.dart';
import '../dialogs/cancel_session_dialog.dart';
import '../dialogs/create_program_prompt_dialog.dart';
import '../dialogs/schedule_workout_dialog.dart';
import 'plan_calendar_screen.dart';
import 'plan_overview_screen.dart';

class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({required this.onStart, this.onCreateProgram, super.key});

  final void Function(TrainingProgram, String) onStart;
  final Future<void> Function(DateTime selectedDate)? onCreateProgram;

  @override
  ConsumerState<PlanPage> createState() => PlanPageState();
}

class PlanPageState extends ConsumerState<PlanPage> {
  late final PlanController _controller;
  bool _showCalendar = false;
  bool _promptingProgramCreation = false;
  bool _editing = false;
  bool _confirmingCancel = false;

  @override
  void initState() {
    super.initState();
    _controller = PlanController(
      ref.read(planRepositoryProvider),
      ref.read(planPreferencesLoaderProvider),
      DateTime.now(),
      localNow: ref.read(planLocalNowProvider),
    );
    refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void refresh() => unawaited(_refresh());

  Future<void> _refresh() async {
    await _controller.refresh();
  }

  Future<void> openScheduleAfterProgramCreated(DateTime selectedDate) async {
    if (!mounted) return;
    final loaded = await _controller.refresh(date: selectedDate);
    if (!mounted || !loaded || _controller.programs.isEmpty) return;
    await _edit();
  }

  void _changeMonth(int offset) {
    final selected = _controller.selectedDate;
    unawaited(
      _controller.refresh(
        date: DateTime.utc(selected.year, selected.month + offset),
      ),
    );
  }

  void _selectToday() => unawaited(_controller.refresh(goToToday: true));

  String? _currentProgramNameFor(ScheduledSession session) => _controller
      .programs
      .where((program) => program.versionId == session.programVersionId)
      .firstOrNull
      ?.name;

  Future<void> _promptToCreateProgram() async {
    if (_controller.loading || _promptingProgramCreation) return;
    _promptingProgramCreation = true;
    final selectedDate = _controller.selectedDate;
    try {
      final shouldCreate = await showCreateProgramPrompt(context);
      if (shouldCreate == true && mounted) {
        await widget.onCreateProgram?.call(selectedDate);
      }
    } finally {
      _promptingProgramCreation = false;
    }
  }

  Future<void> _edit([ScheduledSession? existing]) async {
    if (_editing) return;
    final programs = _controller.programs;
    final versionId =
        existing?.programVersionId ?? programs.firstOrNull?.versionId;
    if (versionId == null) {
      await _promptToCreateProgram();
      return;
    }

    final now = _controller.localNow;
    final selectedDate = _controller.selectedDate;
    final day = selectedDate.isBefore(_controller.today)
        ? _controller.today
        : selectedDate;
    final evening = DateTime.utc(day.year, day.month, day.day, 18);
    final earliest = DateTime.utc(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));
    final previousStart = existing?.localStart;
    final initial = ScheduleInput(
      localStart: previousStart != null && previousStart.isAfter(now)
          ? previousStart
          : evening.isAfter(now)
          ? evening
          : earliest,
      versionId: versionId,
      reminderMinutes:
          existing?.reminderLeadMinutes ??
          _controller.preferences.defaultReminderLeadMinutes,
    );
    final choices = [
      if (existing != null &&
          !programs.any((program) => program.versionId == versionId))
        PlanProgramChoice(
          versionId: versionId,
          name: _controller.previewFor(existing)?.name ?? 'Saved workout',
        ),
      ...programs,
    ];

    _editing = true;
    try {
      PlanSaveOutcome? saved;
      final input = await showDialog<ScheduleInput>(
        context: context,
        builder: (_) => ScheduleWorkoutDialog(
          programs: choices,
          initial: initial,
          moving: existing != null,
          localNow: () => _controller.localNow,
          onSave: (input) async {
            saved = await _controller.save(input, sessionId: existing?.id);
            if (saved == null) {
              throw const ScheduleRejected(
                'Could not save the session. Try again.',
              );
            }
          },
        ),
      );
      if (!mounted || input == null) return;
      final outcome = saved;
      if (outcome == null) return;

      final reminderMessage = switch (outcome.result) {
        PlanSaveResult.reminderRegistered =>
          'Workout scheduled · Reminder set for ${input.reminderMinutes} min before.',
        PlanSaveResult.reminderUnavailable =>
          'Workout reminders are unavailable.',
        PlanSaveResult.reminderRegistrationFailed =>
          'Reminder registration is unavailable on this device.',
        PlanSaveResult.saved => null,
      };
      final local = outcome.localStart;
      final time = TimeOfDay.fromDateTime(local).format(context);
      final adjusted = local != input.localStart
          ? 'Start adjusted to ${local.day}/${local.month}/${local.year} at $time for the clock change.'
          : null;
      final messages = [?adjusted, ?reminderMessage];
      if (messages.isNotEmpty) _showMessage(messages.join(' '));
    } finally {
      _editing = false;
    }
  }

  Future<void> _cancel(ScheduledSession session) async {
    if (_confirmingCancel) return;
    _confirmingCancel = true;
    try {
      final confirmed = await showCancelSessionConfirmation(
        context,
        localStart: session.localStart,
        programName:
            _controller.previewFor(session)?.name ??
            _currentProgramNameFor(session),
      );
      if (confirmed != true || !mounted) return;
    } finally {
      _confirmingCancel = false;
    }
    await _performCancel(session);
  }

  Future<void> _performCancel(ScheduledSession session) async {
    final cancelled = await _controller.cancel(session);
    if (!mounted || cancelled != false) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Could not cancel session.'),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => unawaited(_performCancel(session)),
        ),
      ),
    );
  }

  Future<void> _start(ScheduledSession session) async {
    try {
      final program = await _controller.start(session);
      if (mounted && program != null) widget.onStart(program, session.id);
    } catch (_) {
      if (mounted) _showMessage('Could not open program.');
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final selectedDate = _controller.selectedDate;
      final sessions = _controller.sessionsOn(selectedDate);
      final workouts = _controller.workoutsOn(selectedDate);
      final timezone = _controller.timezone;
      if (_showCalendar) {
        return PlanCalendarScreen(
          selectedDate: selectedDate,
          today: _controller.today,
          timezone: timezone,
          sessions: sessions,
          workouts: workouts,
          workoutName: _controller.workoutName,
          loading: _controller.loading,
          loadFailed: _controller.loadFailed,
          plannedCountOn: _controller.trainingCountOn,
          previewFor: _controller.previewFor,
          currentProgramNameFor: _currentProgramNameFor,
          onSelectDay: _controller.selectDate,
          onMonthChanged: _changeMonth,
          onToday: _selectToday,
          onCloseCalendar: () => setState(() => _showCalendar = false),
          onRefresh: _refresh,
          onSchedule: _edit,
          onStart: _start,
          onMove: _edit,
          onCancel: _cancel,
        );
      }
      return PlanOverviewScreen(
        selectedDate: selectedDate,
        today: _controller.today,
        timezone: timezone,
        sessions: sessions,
        workouts: workouts,
        workoutName: _controller.workoutName,
        loading: _controller.loading,
        loadFailed: _controller.loadFailed,
        plannedCountOn: _controller.trainingCountOn,
        previewFor: _controller.previewFor,
        currentProgramNameFor: _currentProgramNameFor,
        onSelectDay: _controller.selectDate,
        onOpenCalendar: () => setState(() => _showCalendar = true),
        onRefresh: _refresh,
        onSchedule: _edit,
        onStart: _start,
        onMove: _edit,
        onCancel: _cancel,
      );
    },
  );
}
