import 'package:flutter/material.dart';

/// Asks the user to confirm cancelling a scheduled session.
///
/// Resolves to `true` only when the user confirms; keeping the session or
/// dismissing the dialog resolves to `false` or `null`.
Future<bool?> showCancelSessionConfirmation(
  BuildContext context, {
  required DateTime localStart,
  String? programName,
  List<String> sharedWith = const [],
  bool mayBeShared = false,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => CancelSessionDialog(
      localStart,
      programName,
      sharedWith: sharedWith,
      mayBeShared: mayBeShared,
    ),
  );
}

class CancelSessionDialog extends StatelessWidget {
  const CancelSessionDialog(
    this.localStart,
    this.programName, {
    this.sharedWith = const [],
    this.mayBeShared = false,
    super.key,
  });

  /// The session's wall-clock start in the plan timezone.
  final DateTime localStart;
  final String? programName;

  /// Other participants, when cancelling affects them too.
  final List<String> sharedWith;

  /// Whether other participants could not be ruled out.
  final bool mayBeShared;

  String get _sharedWithText => sharedWith.length < 2
      ? sharedWith.join()
      : '${sharedWith.take(sharedWith.length - 1).join(', ')} and '
            '${sharedWith.last}';

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(localStart).format(context);
    final date = '${localStart.day}/${localStart.month}/${localStart.year}';
    final name = programName?.trim();
    final subject = name == null || name.isEmpty ? 'This workout' : name;
    return AlertDialog(
      key: const ValueKey('plan-cancel-session-dialog'),
      title: Text(
        sharedWith.isEmpty ? 'Cancel workout?' : 'Cancel for everyone?',
      ),
      content: Text(
        sharedWith.isEmpty
            ? '$subject on $date at $time will be removed from your plan.'
                  '${mayBeShared ? ' We could not check whether you invited '
                            'anyone. If you did, it will be cancelled for '
                            'them too.' : ''}'
            : '$subject on $date at $time will also be cancelled for '
                  '$_sharedWithText. Reminders will stop for everyone.',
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
