import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../../plan_providers.dart';
import '../controllers/plan_controller.dart';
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

  @override
  void initState() {
    super.initState();
    _controller = PlanController(
      ref.read(planRepositoryProvider),
      ref.read(planPreferencesLoaderProvider),
      DateTime.now(),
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
        date: DateTime(selected.year, selected.month + offset),
      ),
    );
  }

  void _selectToday() => unawaited(_controller.refresh(date: DateTime.now()));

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

    final selectedDate = _controller.selectedDate;
    final initial = ScheduleInput(
      localStart:
          existing?.localStart ??
          DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 18),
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
      final input = await showDialog<ScheduleInput>(
        context: context,
        builder: (_) => ScheduleWorkoutDialog(
          programs: choices,
          initial: initial,
          moving: existing != null,
        ),
      );
      if (!mounted || input == null) return;
      final result = await _controller.save(input, sessionId: existing?.id);
      if (!mounted) return;

      final message = switch (result) {
        PlanSaveResult.reminderRegistered =>
          'Workout scheduled · Reminder set for ${input.reminderMinutes} min before.',
        PlanSaveResult.reminderUnavailable =>
          'Workout reminders are unavailable.',
        PlanSaveResult.reminderRegistrationFailed =>
          'Reminder registration is unavailable on this device.',
        PlanSaveResult.saveFailed =>
          'Could not save session. Check its time and program.',
        PlanSaveResult.saved || null => null,
      };
      if (message != null) _showMessage(message);
    } finally {
      _editing = false;
    }
  }

  Future<void> _cancel(ScheduledSession session) async {
    final cancelled = await _controller.cancel(session);
    if (mounted && cancelled == false) {
      _showMessage('Could not cancel session.');
    }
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
      final timezone = _controller.preferences.timezone;
      if (_showCalendar) {
        return PlanCalendarScreen(
          selectedDate: selectedDate,
          timezone: timezone,
          sessions: sessions,
          loading: _controller.loading,
          loadFailed: _controller.loadFailed,
          plannedCountOn: _controller.plannedCountOn,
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
        timezone: timezone,
        sessions: sessions,
        loading: _controller.loading,
        loadFailed: _controller.loadFailed,
        plannedCountOn: _controller.plannedCountOn,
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
