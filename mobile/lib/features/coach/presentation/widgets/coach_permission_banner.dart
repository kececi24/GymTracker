import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../application/coach_models.dart';
import '../../application/coach_purpose.dart';

/// Displays either the first-use data-access consent prompt (when permission is
/// unset) or a concise limited-context explanation banner (when declined/revoked).
class CoachPermissionBanner extends StatelessWidget {
  const CoachPermissionBanner({
    required this.config,
    required this.permission,
    required this.busy,
    required this.onGrant,
    required this.onDecline,
    super.key,
  });

  final CoachPurposeConfig config;
  final CoachPermissionState permission;
  final bool busy;
  final VoidCallback onGrant;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    if (permission.granted) return const SizedBox.shrink();

    final colors = context.gym;
    final accent = config.accentColor(colors);
    final onAccent = config.onAccentColor(colors);

    if (permission.isUnset) {
      return Container(
        key: const Key('coach-permission-prompt'),
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: .42)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shield_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'WORKOUT HISTORY & GOALS ACCESS',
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
            const SizedBox(height: 6),
            Text(
              '${config.permissionDescription} You can revoke this anytime from the top menu.',
              style: GymTypography.body(
                fontSize: 12,
                color: colors.text,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('coach-permission-allow'),
                  onPressed: busy ? null : onGrant,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                  ),
                  child: const Text('Allow access'),
                ),
                OutlinedButton(
                  key: const Key('coach-permission-decline'),
                  onPressed: busy ? null : onDecline,
                  child: const Text('Not now'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      key: const Key('coach-limited-context-banner'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: colors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Limited context: workout history and goals access is off for ${config.title}. Chat still works with general advice.',
              style: GymTypography.body(
                fontSize: 11,
                color: colors.muted,
                height: 1.35,
              ),
            ),
          ),
          TextButton(
            key: const Key('coach-permission-enable'),
            onPressed: busy ? null : onGrant,
            child: const Text('Allow'),
          ),
        ],
      ),
    );
  }
}
