import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../application/coach_models.dart';
import '../../application/coach_purpose.dart';

/// Points to data access settings when chat is using limited context.
class CoachPermissionBanner extends StatelessWidget {
  const CoachPermissionBanner({
    required this.config,
    required this.permission,
    required this.busy,
    required this.onManage,
    super.key,
  });

  final CoachPurposeConfig config;
  final CoachPermissionState permission;
  final bool busy;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    if (permission.granted) return const SizedBox.shrink();

    final colors = context.gym;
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
              '${config.title} is using limited context.',
              style: GymTypography.body(
                fontSize: 11,
                color: colors.muted,
                height: 1.35,
              ),
            ),
          ),
          TextButton(
            key: const Key('coach-permission-manage'),
            onPressed: busy ? null : onManage,
            child: const Text('Review access'),
          ),
        ],
      ),
    );
  }
}
