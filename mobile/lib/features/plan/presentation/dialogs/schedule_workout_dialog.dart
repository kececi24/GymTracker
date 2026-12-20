import 'package:flutter/material.dart';

import '../../domain/plan_models.dart';

class ScheduleWorkoutDialog extends StatefulWidget {
  const ScheduleWorkoutDialog({
    required this.programs,
    required this.initial,
    required this.moving,
    super.key,
  });

  final List<PlanProgramChoice> programs;
  final ScheduleInput initial;
  final bool moving;

  @override
  State<ScheduleWorkoutDialog> createState() => _ScheduleWorkoutDialogState();
}

class _ScheduleWorkoutDialogState extends State<ScheduleWorkoutDialog> {
  late DateTime _date = widget.initial.localStart;
  late TimeOfDay _time = TimeOfDay.fromDateTime(widget.initial.localStart);
  late String _versionId = widget.initial.versionId;
  late int _reminder = widget.initial.reminderMinutes;

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  void _save() => Navigator.of(context).pop(
    ScheduleInput(
      localStart: DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      ),
      versionId: _versionId,
      reminderMinutes: _reminder,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reminderOptions = {
      ...planReminderOptions,
      widget.initial.reminderMinutes,
    };
    return AlertDialog(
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
            onChanged: (value) {
              if (value != null) setState(() => _versionId = value);
            },
          ),
          ListTile(
            title: Text('${_date.day}/${_date.month}/${_date.year}'),
            subtitle: const Text('Date'),
            onTap: _pickDate,
          ),
          ListTile(
            title: Text(_time.format(context)),
            subtitle: const Text('Time'),
            onTap: _pickTime,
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
            onChanged: (value) {
              if (value != null) setState(() => _reminder = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
