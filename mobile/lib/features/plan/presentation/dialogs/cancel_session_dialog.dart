import 'package:flutter/material.dart';

/// Asks the user to confirm cancelling a scheduled session.
///
/// Resolves to `true` only when the user confirms; keeping the session or
/// dismissing the dialog resolves to `false` or `null`.
Future<bool?> showCancelSessionConfirmation(
  BuildContext context, {
  required DateTime localStart,
  String? programName,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => CancelSessionDialog(localStart, programName),
  );
}

class CancelSessionDialog extends StatelessWidget {
  const CancelSessionDialog(this.localStart, this.programName, {super.key});

  /// The session's wall-clock start in the plan timezone.
  final DateTime localStart;
  final String? programName;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(localStart).format(context);
    final date = '${localStart.day}/${localStart.month}/${localStart.year}';
    final name = programName?.trim();
    final subject = name == null || name.isEmpty ? 'This workout' : name;
    return AlertDialog(
      key: const ValueKey('plan-cancel-session-dialog'),
      title: const Text('Cancel workout?'),
      content: Text(
        '$subject on $date at $time will be removed from your plan.',
      ),
      actions: [
        TextButton(
          key: const ValueKey('plan-cancel-session-keep'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep'),
        ),
        FilledButton(
          key: const ValueKey('plan-cancel-session-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Cancel workout'),
        ),
      ],
    );
  }
}
