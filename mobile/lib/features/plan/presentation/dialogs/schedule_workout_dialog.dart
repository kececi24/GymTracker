import 'package:flutter/material.dart';

import '../../domain/plan_models.dart';

class ScheduleWorkoutDialog extends StatefulWidget {
  const ScheduleWorkoutDialog({
    required this.programs,
    required this.initial,
    required this.moving,
    required this.localNow,
    required this.onSave,
    super.key,
  });

  final List<PlanProgramChoice> programs;
  final ScheduleInput initial;
  final bool moving;
  final DateTime Function() localNow;
  final Future<void> Function(ScheduleInput) onSave;

  @override
  State<ScheduleWorkoutDialog> createState() => _ScheduleWorkoutDialogState();
}

class _ScheduleWorkoutDialogState extends State<ScheduleWorkoutDialog> {
  late DateTime _date = widget.initial.localStart;
  late TimeOfDay _time = TimeOfDay.fromDateTime(widget.initial.localStart);
  late String _versionId = widget.initial.versionId;
  late int _reminder = widget.initial.reminderMinutes;
  bool _saving = false;
  String? _error;

  Future<void> _pickDate() async {
    final now = DateUtils.dateOnly(widget.localNow());
    final selected = DateUtils.dateOnly(_date);
    final date = await showDatePicker(
      context: context,
      initialDate: selected.isBefore(now) ? now : selected,
      firstDate: now,
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) {
      setState(() {
        _date = date;
        _error = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) {
      setState(() {
        _time = time;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    final input = ScheduleInput(
      localStart: DateTime.utc(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      ),
      versionId: _versionId,
      reminderMinutes: _reminder,
    );
    if (!input.localStart.isAfter(widget.localNow())) {
      setState(() => _error = 'Choose a start time in the future.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(input);
      if (mounted) Navigator.of(context).pop(input);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is ScheduleRejected
            ? error.message
            : 'Could not save session. Check its time and program.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminderOptions = {
      ...planReminderOptions,
      widget.initial.reminderMinutes,
    };
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.moving ? 'Move workout' : 'Schedule workout'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _versionId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Program'),
              items: [
                for (final program in widget.programs)
                  DropdownMenuItem(
                    value: program.versionId,
                    child: Text(program.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _versionId = value);
                    },
            ),
            ListTile(
              title: Text('${_date.day}/${_date.month}/${_date.year}'),
              subtitle: const Text('Date'),
              onTap: _saving ? null : _pickDate,
            ),
            ListTile(
              title: Text(_time.format(context)),
              subtitle: const Text('Time'),
              onTap: _saving ? null : _pickTime,
            ),
            DropdownButtonFormField<int>(
              initialValue: _reminder,
              decoration: const InputDecoration(labelText: 'Remind me before'),
              items: [
                for (final minutes in reminderOptions)
                  DropdownMenuItem(
                    value: minutes,
                    child: Text(
                      minutes == 0 ? 'No reminder' : '$minutes minutes',
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _reminder = value);
                    },
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
