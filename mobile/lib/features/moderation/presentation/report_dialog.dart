import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/moderation_repository.dart';

Future<void> showModerationReportDialog(
  BuildContext context, {
  required String reporterUid,
  required ReportTarget target,
}) async {
  final sent = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReportDialog(reporterUid: reporterUid, target: target),
  );
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report submitted for review.')),
    );
  }
}

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({required this.reporterUid, required this.target});

  final String reporterUid;
  final ReportTarget target;

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  ReportReason? _reason;
  String? _error;
  bool _sending = false;

  Future<void> _submit() async {
    final reason = _reason;
    if (_sending || reason == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(moderationRepositoryProvider)
          .submit(
            reporterUid: widget.reporterUid,
            target: widget.target,
            reason: reason,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error is ModerationReportException
            ? error.message
            : 'Could not send your report. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.target.type) {
      ReportTargetType.groupMessage => 'Report message',
      ReportTargetType.user => 'Report user',
      ReportTargetType.coachResponse => 'Report Coach response',
    };
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Choose a reason for the moderation team.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<ReportReason>(
              key: const Key('moderation-report-reason'),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Reason'),
              items: [
                for (final reason in ReportReason.values)
                  DropdownMenuItem(value: reason, child: Text(reason.label)),
              ],
              onChanged: _sending
                  ? null
                  : (value) => setState(() {
                      _reason = value;
                      _error = null;
                    }),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('submit-moderation-report'),
            onPressed: _sending || _reason == null ? null : _submit,
            child: Text(_sending ? 'Sending…' : 'Submit report'),
          ),
        ],
      ),
    );
  }
}
