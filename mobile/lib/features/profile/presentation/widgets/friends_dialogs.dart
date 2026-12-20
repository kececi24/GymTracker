import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/goals_preferences_models.dart';
import 'friends_sections.dart';

class FriendsSheet extends StatelessWidget {
  const FriendsSheet({
    super.key,
    required this.title,
    required this.icon,
    required this.content,
    required this.cancelLabel,
    required this.onCancel,
    required this.actionLabel,
    required this.onAction,
    this.actionKey,
  });

  final String title;
  final IconData icon;
  final Widget content;
  final String cancelLabel;
  final VoidCallback onCancel;
  final String actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackedActions =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final cancel = OutlinedButton(
      style: secondaryButtonStyle(colors),
      onPressed: onCancel,
      child: Text(cancelLabel),
    );
    final action = FilledButton(
      key: actionKey,
      style: primaryButtonStyle(colors),
      onPressed: onAction,
      child: Text(actionLabel),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: colors.accent, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      title,
                      style: GymTypography.display(
                        fontSize: 18,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DefaultTextStyle(
                style: GymTypography.body(
                  fontSize: 13,
                  color: colors.muted,
                  height: 1.45,
                ),
                child: content,
              ),
              const SizedBox(height: 20),
              if (stackedActions)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [cancel, const SizedBox(height: 10), action],
                )
              else
                Row(
                  children: [
                    Expanded(child: cancel),
                    const SizedBox(width: 10),
                    Expanded(child: action),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class FriendRequestsPromptDialog extends ConsumerStatefulWidget {
  const FriendRequestsPromptDialog({
    super.key,
    required this.expectedUid,
    required this.onChoose,
  });

  final String expectedUid;
  final Future<UserPreferences> Function(bool enable) onChoose;

  @override
  ConsumerState<FriendRequestsPromptDialog> createState() =>
      _FriendRequestsPromptDialogState();
}

class _FriendRequestsPromptDialogState
    extends ConsumerState<FriendRequestsPromptDialog> {
  bool _saving = false;
  String? _error;

  Future<void> _submit(bool enable) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.onChoose(enable);
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your choice. Incoming requests remain off. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authControllerProvider.select((state) => state.uid));
    if (uid != widget.expectedUid) {
      return AlertDialog(
        backgroundColor: context.gym.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        scrollable: true,
        content: const Text('This session has ended.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }

    return AlertDialog(
      backgroundColor: context.gym.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      scrollable: true,
      title: const Text('Allow incoming friend requests?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enabling friend requests lets people who have your friend code send you requests. Becoming friends never grants access to your workouts automatically.',
          ),
          const SizedBox(height: 10),
          const Text(
            'You can turn incoming requests on or off anytime on this screen.',
          ),
          if (_saving) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            Text(error),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('friend-prompt-not-now'),
          onPressed: _saving ? null : () => _submit(false),
          child: const Text('Not now'),
        ),
        FilledButton(
          key: const Key('friend-prompt-enable'),
          onPressed: _saving ? null : () => _submit(true),
          child: const Text('Enable requests'),
        ),
      ],
    );
  }
}
