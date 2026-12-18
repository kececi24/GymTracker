import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../workouts/training_programs.dart';
import '../workouts/workout_repository.dart';
import '../profile/profile_repository.dart';
import 'plan_repository.dart';
import 'plan_widgets.dart';

class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({required this.onStart, this.onCreateProgram, super.key});
  final void Function(TrainingProgram, String) onStart;
  final Future<void> Function(DateTime selectedDate)? onCreateProgram;

  @override
  ConsumerState<PlanPage> createState() => PlanPageState();
}

class PlanPageState extends ConsumerState<PlanPage> {
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _programs = [];
  Map<String, Map<String, dynamic>> _versions = {};
  bool _loading = true;
  bool _calendar = false;
  bool _promptingProgramCreation = false;
  String? _error;
  String _timezone = 'UTC';
  int _defaultReminderLeadMinutes = 30;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(planRepositoryProvider);
      final month = DateTime(_selected.year, _selected.month);
      final results = await Future.wait([
        repo.sessions(
          month.subtract(const Duration(days: 7)),
          DateTime(_selected.year, _selected.month + 2),
        ),
        repo.programs(),
      ]);
      final profile = await ref.read(profileRepositoryProvider).load();
      final versionIds = results[0]
          .map((session) => session['programVersionId'] as String?)
          .whereType<String>()
          .toSet();
      final versions = <String, Map<String, dynamic>>{};
      for (final id in versionIds) {
        try {
          versions[id] = await repo.version(id);
        } catch (_) {
          /* Keep the session visible. */
        }
      }
      if (!mounted) return;
      setState(() {
        _sessions = results[0];
        _programs = results[1];
        _versions = versions;
        _timezone = profile['displayTimezone'] as String? ?? 'UTC';
        final remindersOn = profile['workoutRemindersEnabled'] as bool? ?? true;
        final lead = (profile['defaultReminderLeadMinutes'] as num?)?.round();
        _defaultReminderLeadMinutes = !remindersOn
            ? 0
            : (const [0, 15, 30, 60].contains(lead) ? lead! : 30);
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not load your plan.';
          _loading = false;
        });
      }
    }
  }

  void refresh() => _reload();

  Future<void> openScheduleAfterProgramCreated(DateTime selectedDate) async {
    final targetDate = DateUtils.dateOnly(selectedDate);
    if (mounted) {
      setState(() => _selected = targetDate);
    }
    await _reload();
    if (!mounted || _programs.isEmpty) return;
    await _edit();
  }

  DateTime _start(Map<String, dynamic> session) =>
      DateTime.parse(session['localStart'] as String);

  List<Map<String, dynamic>> _on(DateTime date) => _sessions.where((s) {
    final start = _start(s);
    return start.year == date.year &&
        start.month == date.month &&
        start.day == date.day;
  }).toList();

  Future<void> _edit([Map<String, dynamic>? existing]) async {
    if (_programs.isEmpty) {
      if (_loading || _promptingProgramCreation) return;
      _promptingProgramCreation = true;
      final targetDate = _selected;
      try {
        final shouldCreate = await showCreateProgramPrompt(context);
        if (shouldCreate == true && mounted) {
          await widget.onCreateProgram?.call(targetDate);
        }
      } finally {
        _promptingProgramCreation = false;
      }
      return;
    }
    var date = existing == null ? _selected : _start(existing);
    var time = TimeOfDay.fromDateTime(
      existing == null ? DateTime(date.year, date.month, date.day, 18) : date,
    );
    var versionId =
        existing?['programVersionId'] as String? ??
        _programs.first['currentVersionId'] as String;
    var reminder =
        existing?['reminderLeadMinutes'] as int? ?? _defaultReminderLeadMinutes;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) => AlertDialog(
          scrollable: true,
          title: Text(existing == null ? 'Schedule workout' : 'Move workout'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: versionId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Program'),
                items: _programs
                    .map(
                      (p) => DropdownMenuItem(
                        value: p['currentVersionId'] as String,
                        child: Text(
                          p['name'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) update(() => versionId = v);
                },
              ),
              ListTile(
                title: Text('${date.day}/${date.month}/${date.year}'),
                subtitle: const Text('Date'),
                onTap: () async {
                  final next = await showDatePicker(
                    context: dialogContext,
                    initialDate: date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (next != null) update(() => date = next);
                },
              ),
              ListTile(
                title: Text(time.format(dialogContext)),
                subtitle: const Text('Time'),
                onTap: () async {
                  final next = await showTimePicker(
                    context: dialogContext,
                    initialTime: time,
                  );
                  if (next != null) update(() => time = next);
                },
              ),
              DropdownButtonFormField<int>(
                initialValue: reminder,
                decoration: const InputDecoration(
                  labelText: 'Remind me before',
                ),
                items: const [0, 15, 30, 60]
                    .map(
                      (m) => DropdownMenuItem(
                        value: m,
                        child: Text(m == 0 ? 'No reminder' : '$m minutes'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) update(() => reminder = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (save != true) return;
    final local = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    try {
      final repo = ref.read(planRepositoryProvider);
      if (existing == null) {
        await repo.create(local, versionId, reminder);
      } else {
        await repo.move(existing['id'] as String, local, versionId, reminder);
      }
      if (reminder > 0) {
        try {
          final enabled = await repo.registerReminders();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  enabled
                      ? 'Workout scheduled · Reminder set for $reminder min before.'
                      : 'Workout reminders are unavailable.',
                ),
              ),
            );
          }
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Reminder registration is unavailable on this device.',
                ),
              ),
            );
          }
        }
      }
      _selected = DateUtils.dateOnly(local);
      await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save session. Check its time and program.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _startWorkout(Map<String, dynamic> session) async {
    try {
      final version = session['programVersionId'] as String?;
      if (version == null) return;
      final response = await ref
          .read(workoutRepositoryProvider)
          .client
          .get<Map<String, dynamic>>(
            '/api/program-versions/$version',
            options: await ref.read(workoutRepositoryProvider).authOptions(),
          );
      if (!mounted) return;
      widget.onStart(
        TrainingProgram.fromApi(response.data!, versionId: version),
        session['id'] as String,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open program.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final visible = _on(_selected);
    final focus = visible.where((s) => s['cancelledAtUtc'] == null).firstOrNull;
    final exercises =
        (_versions[focus?['programVersionId']]?['exercises'] as List?) ?? [];
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            key: const Key('plan-overview-screen'),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
            children: [
              Row(
                children: [
                  if (_calendar) ...[
                    planIconButton(
                      context,
                      Icons.chevron_left,
                      () => setState(() => _calendar = false),
                      key: const Key('schedule-back'),
                      tooltip: 'Back to workout plan',
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _calendar ? 'MONTHLY PLAN' : 'WORKOUT PLAN',
                          style: planDisplay(
                            context,
                            _calendar ? 23 : 24,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _calendar
                              ? 'Make time. Build consistency.'
                              : 'Track, train, and improve.',
                          style: planBody(context, 11),
                        ),
                        Text(
                          'Times in $_timezone',
                          style: planBody(context, 9),
                        ),
                      ],
                    ),
                  ),
                  if (_calendar)
                    Container(
                      width: 43,
                      height: 43,
                      decoration: planCard(
                        context,
                        radius: 13,
                        color: colors.accent.withValues(alpha: .1),
                        border: colors.accent.withValues(alpha: .24),
                      ),
                      child: Icon(
                        Icons.calendar_month_outlined,
                        size: 21,
                        color: colors.accent,
                      ),
                    )
                  else
                    planIconButton(
                      context,
                      Icons.calendar_month_outlined,
                      () => setState(() => _calendar = true),
                      key: const Key('plan-open-calendar'),
                      tooltip: 'Open monthly calendar',
                      accent: true,
                    ),
                ],
              ),
              SizedBox(height: _calendar ? 17 : 21),
              if (_calendar) ...[
                _calendarCard(),
              ] else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _day(
                          _selected
                              .subtract(Duration(days: _selected.weekday - 1))
                              .add(Duration(days: i)),
                        ),
                      ],
                    ],
                  ),
                ),
              if (!_calendar) ...[
                const SizedBox(height: 18),
                if (_loading)
                  const SizedBox(
                    height: 221,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error == null)
                  _focusCard(visible),
                const SizedBox(height: 25),
              ] else
                const SizedBox(height: 19),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _calendar
                          ? (DateUtils.isSameDay(_selected, DateTime.now())
                                ? "TODAY'S SESSIONS"
                                : '${['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][_selected.weekday - 1]} ${['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'][_selected.month - 1]} ${_selected.day}')
                          : (DateUtils.isSameDay(_selected, DateTime.now())
                                ? "TODAY'S PLAN"
                                : "${['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'][_selected.weekday - 1]}'S PLAN"),
                      style: planDisplay(
                        context,
                        _calendar ? 10 : 18,
                        color: _calendar ? colors.muted : colors.text,
                        spacing: _calendar ? 1.1 : null,
                      ),
                    ),
                  ),
                  if (_calendar)
                    Text(
                      '${visible.where((s) => s['cancelledAtUtc'] == null).length} planned',
                      style: planBody(
                        context,
                        9,
                        color: colors.accent,
                        weight: FontWeight.w500,
                      ),
                    )
                  else
                    InkWell(
                      onTap: () => setState(() => _calendar = true),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'See All',
                                style: planBody(
                                  context,
                                  9,
                                  color: colors.accent,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.arrow_forward,
                                size: 13,
                                color: colors.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                Text(_error!, style: TextStyle(color: colors.muted))
              else if (visible.isEmpty)
                _calendar ? _monthlyRecoveryCard() : _recoveryRow()
              else ...[
                if (!_calendar)
                  for (final (index, raw) in exercises.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _moveRow(
                        index,
                        Map<String, dynamic>.from(raw as Map),
                        complete: focus?['completedWorkoutId'] != null,
                      ),
                    ),
                if (_calendar)
                  for (final session in visible) _monthlySessionCard(session)
                else
                  for (final session in visible.where(
                    (session) => session != focus,
                  ))
                    _sessionCard(session),
              ],
              if (_calendar && !_loading && _error == null) ...[
                const SizedBox(height: 6),
                _weeklyActivityCard(),
                const SizedBox(height: 9),
                Center(
                  child: Text(
                    'Scheduled sessions are saved to your account.',
                    style: planBody(context, 9),
                  ),
                ),
              ] else if (focus != null && !_loading && _error == null) ...[
                const SizedBox(height: 4),
                _quoteCard(),
              ],
              const SizedBox(height: 14),
              _scheduleButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(DateTime date, {bool compact = false}) {
    final colors = context.gym;
    final selected = DateUtils.isSameDay(date, _selected);
    final count = _on(date).where((s) => s['cancelledAtUtc'] == null).length;
    return InkWell(
      key: Key('plan-day-${date.year}-${date.month}-${date.day}'),
      onTap: () => setState(() => _selected = date),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: compact
            ? null
            : const BoxConstraints(minWidth: 52, minHeight: 87),
        padding: compact
            ? null
            : const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        margin: EdgeInsets.only(
          top: selected ? 0 : 2,
          bottom: selected ? 4 : 2,
        ),
        decoration: planCard(
          context,
          radius: 14,
          color: selected ? colors.accent : colors.card,
          border: selected
              ? colors.accent
              : count > 0
              ? colors.accent.withValues(alpha: .18)
              : colors.hairline,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!compact)
              Text(
                ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][date.weekday -
                    1],
                style: planBody(
                  context,
                  9,
                  color: selected ? Colors.white : colors.muted,
                  weight: FontWeight.w500,
                ),
              ),
            if (!compact) const SizedBox(height: 6),
            Text(
              '${date.day}',
              style: planDisplay(
                context,
                compact ? 15 : 18,
                color: selected ? Colors.white : colors.text,
              ),
            ),
            if (!compact) const SizedBox(height: 6),
            if (!compact)
              Text(
                [
                  'JAN',
                  'FEB',
                  'MAR',
                  'APR',
                  'MAY',
                  'JUN',
                  'JUL',
                  'AUG',
                  'SEP',
                  'OCT',
                  'NOV',
                  'DEC',
                ][date.month - 1],
                style: planBody(
                  context,
                  9,
                  color: selected ? Colors.white : colors.muted,
                  weight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _calendarCard() {
    final colors = context.gym;
    final days = DateUtils.getDaysInMonth(_selected.year, _selected.month);
    final offset = DateTime(_selected.year, _selected.month).weekday - 1;
    const months = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: planCard(context, radius: 19),
      child: Column(
        children: [
          Row(
            children: [
              planIconButton(
                context,
                Icons.chevron_left,
                () {
                  _selected = DateTime(_selected.year, _selected.month - 1);
                  _reload();
                },
                key: const Key('calendar-previous-month'),
                tooltip: 'Previous month',
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${months[_selected.month - 1]} ${_selected.year}',
                    style: planDisplay(context, 16),
                  ),
                ),
              ),
              planIconButton(
                context,
                Icons.chevron_right,
                () {
                  _selected = DateTime(_selected.year, _selected.month + 1);
                  _reload();
                },
                key: const Key('calendar-next-month'),
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 7 + offset + days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              mainAxisExtent: 48,
            ),
            itemBuilder: (context, index) {
              if (index < 7) {
                return Center(
                  child: Text(
                    'MTWTFSS'[index],
                    style: planDisplay(context, 9, color: colors.muted),
                  ),
                );
              }
              final number = index - 7 - offset + 1;
              if (number < 1 || number > days) {
                return const SizedBox.shrink();
              }
              final date = DateTime(_selected.year, _selected.month, number);
              final planned = _on(date).any((s) => s['cancelledAtUtc'] == null);
              final active = DateUtils.isSameDay(date, _selected);
              final today = DateUtils.isSameDay(date, DateTime.now());
              final foreground = planned ? colors.accent : colors.muted;
              return InkWell(
                key: Key('calendar-day-$number'),
                onTap: () => setState(() => _selected = date),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  decoration: BoxDecoration(
                    color: planned
                        ? colors.accent.withValues(alpha: .13)
                        : colors.fill,
                    borderRadius: BorderRadius.circular(9),
                    border: active
                        ? Border.all(color: colors.accent, width: 2)
                        : null,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        '$number',
                        style: planDisplay(context, 11, color: foreground),
                      ),
                      if (today)
                        Positioned(
                          bottom: 4,
                          child: Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(
                              color: foreground,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _calendarLegend(colors.accent, 'Training day'),
                    _calendarLegend(colors.fill, 'Rest day'),
                  ],
                ),
                InkWell(
                  key: const Key('calendar-today'),
                  onTap: () {
                    _selected = DateUtils.dateOnly(DateTime.now());
                    _reload();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        'Today',
                        style: planBody(
                          context,
                          9,
                          color: colors.accent,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarLegend(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: planBody(context, 8)),
    ],
  );

  Widget _focusCard(List<Map<String, dynamic>> sessions) {
    final colors = context.gym;
    final focus = sessions
        .where((s) => s['cancelledAtUtc'] == null)
        .firstOrNull;
    final recovery = focus == null;
    final complete = focus?['completedWorkoutId'] != null;
    final version = focus == null ? null : _versions[focus['programVersionId']];
    final name = version?['name'] as String? ?? 'Saved workout';
    final moveCount = (version?['exercises'] as List?)?.length ?? 0;
    return Container(
      constraints: const BoxConstraints(minHeight: 221),
      clipBehavior: Clip.antiAlias,
      decoration: planCard(
        context,
        radius: 23,
        border: recovery
            ? colors.accent.withValues(alpha: .22)
            : colors.hairline,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    colors.card,
                    colors.card,
                    colors.accent.withValues(alpha: .12),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: -8,
            top: 30,
            child: Container(
              width: 155,
              height: 155,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .17),
                    blurRadius: 42,
                    spreadRadius: 15,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 24,
            top: 67,
            child: Transform.rotate(
              angle: recovery ? 0 : -.24,
              child: Icon(
                recovery ? Icons.monitor_heart_outlined : Icons.fitness_center,
                size: 88,
                color: colors.accent.withValues(alpha: .68),
              ),
            ),
          ),
          if (focus != null && !complete)
            Positioned(
              right: 8,
              top: 8,
              child: PopupMenuButton<String>(
                tooltip: 'Manage session',
                icon: Icon(Icons.more_horiz, color: colors.muted),
                onSelected: (action) async {
                  if (action == 'move') {
                    await _edit(focus);
                  }
                  if (action == 'cancel') {
                    await ref
                        .read(planRepositoryProvider)
                        .cancel(focus['id'] as String);
                    await _reload();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'move', child: Text('Move')),
                  PopupMenuItem(value: 'cancel', child: Text('Cancel session')),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, recovery ? 24 : 20, 0, 18),
            child: SizedBox(
              width: recovery ? 230 : 205,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: planCard(
                      context,
                      radius: 20,
                      color: colors.accent.withValues(alpha: .09),
                      border: colors.accent.withValues(alpha: .18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          recovery ? 'RECOVERY DAY' : "TODAY'S FOCUS",
                          style: planDisplay(
                            context,
                            8,
                            color: colors.accent,
                            spacing: .6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: recovery ? 18 : 14),
                  Text(
                    recovery ? 'Rest today.\nReturn stronger.' : name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: planDisplay(context, recovery ? 30 : 27),
                  ),
                  const SizedBox(height: 11),
                  if (recovery)
                    SizedBox(
                      width: 205,
                      child: Text(
                        'Your muscles grow when training and recovery work together.',
                        style: planBody(context, 10).copyWith(height: 1.45),
                      ),
                    )
                  else ...[
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.local_fire_department_outlined,
                              size: 15,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                moveCount == 0 ? 'Workout' : '$moveCount moves',
                                style: planBody(
                                  context,
                                  9,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.access_time,
                              size: 15,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                TimeOfDay.fromDateTime(_start(focus))
                                    .format(context),
                                style: planBody(
                                  context,
                                  9,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!complete)
                      InkWell(
                        onTap: () => _startWorkout(focus),
                        borderRadius: BorderRadius.circular(30),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'START WORKOUT',
                                  style: planDisplay(
                                    context,
                                    10,
                                    color: Colors.white,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              const Icon(
                                Icons.arrow_forward,
                                size: 16,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _moveRow(
    int index,
    Map<String, dynamic> exercise, {
    required bool complete,
  }) {
    final colors = context.gym;
    return Container(
      constraints: const BoxConstraints(minHeight: 71),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: planCard(context),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: planCard(
              context,
              radius: 12,
              color: colors.accent.withValues(alpha: .1),
              border: colors.accent.withValues(alpha: .24),
            ),
            child: Text(
              '${index + 1}',
              style: planDisplay(
                context,
                13,
                color: colors.accent,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise['exerciseName'] as String? ??
                      exercise['exerciseId'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: planDisplay(context, 13),
                ),
                const SizedBox(height: 5),
                Text(
                  '${exercise['targetSets']} sets · ${exercise['targetReps']} reps',
                  style: planBody(context, 9),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: complete
                  ? colors.accent.withValues(alpha: .1)
                  : colors.fill,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (complete) ...[
                  Icon(Icons.check, size: 12, color: colors.accent),
                  const SizedBox(width: 3),
                ],
                Text(
                  complete ? 'Completed' : 'Planned',
                  style: planBody(
                    context,
                    8,
                    color: complete ? colors.accent : colors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_forward, size: 15, color: colors.accent),
        ],
      ),
    );
  }

  Widget _recoveryRow() {
    final colors = context.gym;
    return Container(
      constraints: const BoxConstraints(minHeight: 71),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: planCard(context),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: planCard(
              context,
              radius: 12,
              color: colors.accent.withValues(alpha: .1),
              border: colors.accent.withValues(alpha: .24),
            ),
            child: Icon(Icons.fitness_center, size: 19, color: colors.accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recovery Day', style: planDisplay(context, 13)),
                const SizedBox(height: 5),
                Text('Mobility · Walking · Rest', style: planBody(context, 9)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthlyRecoveryCard() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: planCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('RECOVER & RECHARGE', style: planDisplay(context, 13)),
          const SizedBox(height: 4),
          Text(
            'No sessions planned. Take a walk, stretch, and come back stronger.',
            style: planBody(context, 9).copyWith(height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _quoteCard() {
    final colors = context.gym;
    return Container(
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.all(14),
      decoration: planCard(
        context,
        radius: 16,
        color: Color.alphaBlend(
          colors.accent.withValues(alpha: .07),
          colors.card,
        ),
        border: colors.accent.withValues(alpha: .2),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.format_quote,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DAILY MOTIVATION',
                  style: planDisplay(
                    context,
                    8,
                    color: colors.accent,
                    weight: FontWeight.w600,
                    spacing: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Small progress, repeated daily, becomes extraordinary strength.',
                  style: planBody(
                    context,
                    11,
                    color: colors.text,
                    weight: FontWeight.w500,
                  ).copyWith(fontStyle: FontStyle.italic, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weeklyActivityCard() {
    final colors = context.gym;
    final monday = _selected.subtract(Duration(days: _selected.weekday - 1));
    final week = [
      for (var day = 0; day < 7; day++) monday.add(Duration(days: day)),
    ];
    final counts = [
      for (final date in week)
        _on(date).where((session) => session['cancelledAtUtc'] == null).length,
    ];
    final total = counts.fold<int>(0, (sum, count) => sum + count);
    final scale = counts.fold<int>(
      1,
      (max, count) => count > max ? count : max,
    );
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: planCard(context, radius: 19),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'THIS WEEK',
                  style: planDisplay(
                    context,
                    10,
                    color: colors.muted,
                    spacing: 1.1,
                  ),
                ),
              ),
              Text(
                '$total sessions planned',
                style: planBody(
                  context,
                  9,
                  color: colors.accent,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          SizedBox(
            height: 95,
            child: Row(
              children: [
                for (final (index, date) in week.indexed)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _selected = date),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          children: [
                            Text(
                              '${counts[index]}',
                              style: planBody(
                                context,
                                8,
                                weight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) => Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: colors.fill,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    width: double.infinity,
                                    height: counts[index] == 0
                                        ? 2
                                        : constraints.maxHeight *
                                              counts[index] /
                                              scale,
                                    decoration: BoxDecoration(
                                      color: colors.accent,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'MTWTFSS'[index],
                              style: planBody(
                                context,
                                8,
                                color: DateUtils.isSameDay(date, _selected)
                                    ? colors.accent
                                    : colors.muted,
                                weight: DateUtils.isSameDay(date, _selected)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _scheduleButton() {
    final colors = context.gym;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: () => _edit(),
        borderRadius: BorderRadius.circular(30),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'SCHEDULE WORKOUT',
                  style: planDisplay(
                    context,
                    10,
                    color: Colors.white,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _monthlySessionCard(Map<String, dynamic> session) {
    final colors = context.gym;
    final cancelled = session['cancelledAtUtc'] != null;
    final completed = session['completedWorkoutId'] != null;
    final name =
        _versions[session['programVersionId']]?['name'] as String? ??
        _programs
            .where(
              (program) =>
                  program['currentVersionId'] == session['programVersionId'],
            )
            .map((program) => program['name'] as String)
            .firstOrNull ??
        'Saved workout';
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: planCard(
          context,
          color: completed
              ? Color.alphaBlend(
                  colors.accent.withValues(alpha: .08),
                  colors.card,
                )
              : colors.card,
          border: completed
              ? colors.accent.withValues(alpha: .28)
              : colors.hairline,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.fitness_center,
                    size: 19,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: planDisplay(context, 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cancelled
                            ? 'Cancelled'
                            : completed
                            ? 'Completed'
                            : 'Planned workout',
                        style: planBody(context, 9),
                      ),
                    ],
                  ),
                ),
                Text(
                  TimeOfDay.fromDateTime(_start(session)).format(context),
                  style: planDisplay(context, 13, color: colors.accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(height: 1, color: colors.track),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    completed
                        ? '✓ Completed'
                        : cancelled
                        ? 'Cancelled'
                        : 'Scheduled',
                    style: planBody(context, 9, weight: FontWeight.w500),
                  ),
                ),
                if (!cancelled && !completed) ...[
                  PopupMenuButton<String>(
                    tooltip: 'Manage session',
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.more_horiz, color: colors.muted),
                    onSelected: (action) async {
                      if (action == 'move') {
                        await _edit(session);
                      }
                      if (action == 'cancel') {
                        await ref
                            .read(planRepositoryProvider)
                            .cancel(session['id'] as String);
                        await _reload();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'move', child: Text('Move')),
                      PopupMenuItem(
                        value: 'cancel',
                        child: Text('Cancel session'),
                      ),
                    ],
                  ),
                  const SizedBox(width: 7),
                  InkWell(
                    onTap: () => _startWorkout(session),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Open workout',
                        style: planBody(
                          context,
                          9,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sessionCard(Map<String, dynamic> session) {
    final colors = context.gym;
    final cancelled = session['cancelledAtUtc'] != null;
    final complete = session['completedWorkoutId'] != null;
    final program = _programs
        .where((p) => p['currentVersionId'] == session['programVersionId'])
        .firstOrNull;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: planCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            program?['name'] as String? ??
                _versions[session['programVersionId']]?['name'] as String? ??
                'Saved program',
            style: planDisplay(context, 13),
          ),
          const SizedBox(height: 5),
          Text(
            '${TimeOfDay.fromDateTime(_start(session)).format(context)} · ${complete
                ? 'Completed'
                : cancelled
                ? 'Cancelled'
                : 'Scheduled'}',
            style: planBody(context, 9),
          ),
          if (!cancelled && !complete)
            Row(
              children: [
                TextButton(
                  onPressed: () => _startWorkout(session),
                  child: Text(
                    'START',
                    style: planDisplay(context, 10, color: colors.accent),
                  ),
                ),
                TextButton(
                  onPressed: () => _edit(session),
                  child: const Text('MOVE'),
                ),
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(planRepositoryProvider)
                        .cancel(session['id'] as String);
                    await _reload();
                  },
                  child: const Text('CANCEL'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
