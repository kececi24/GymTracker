import 'package:flutter/material.dart';

import '../theme/gym_theme.dart';
import '../theme/gym_typography.dart';

/// Tappable action using the same card and icon treatment as Plan's recovery row.
class GymActionCard extends StatelessWidget {
  const GymActionCard({
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.actionKey,
    this.destructive = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Key? actionKey;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final enabled = onTap != null;
    final highlightColor = destructive
        ? Theme.of(context).colorScheme.error
        : colors.accent;
    final titleColor = !enabled
        ? colors.muted
        : destructive
        ? highlightColor
        : colors.text;
    return Semantics(
      button: true,
      enabled: enabled,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: destructive
                  ? highlightColor.withValues(alpha: .32)
                  : colors.hairline,
            ),
          ),
          child: InkWell(
            key: actionKey,
            onTap: onTap,
            borderRadius: BorderRadius.circular(17),
            child: SizedBox(
              height: 71,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: highlightColor.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: highlightColor.withValues(alpha: .24),
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 19,
                        color: enabled ? highlightColor : colors.muted,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              fontSize: 13,
                              color: titleColor,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 5),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.body(
                                fontSize: 9,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: enabled ? highlightColor : colors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
