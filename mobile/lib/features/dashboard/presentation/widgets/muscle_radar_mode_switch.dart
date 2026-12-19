import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class MuscleRadarModeSwitch extends StatelessWidget {
  const MuscleRadarModeSwitch({
    required this.detailed,
    required this.onChanged,
    super.key,
  });

  final bool detailed;
  final ValueChanged<bool> onChanged;

  Widget _chip(BuildContext context, String label, bool value, double width) {
    final colors = context.gym;
    final selected = detailed == value;
    final activeFill = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFC93000)
        : colors.accent;
    return Semantics(
      selected: selected,
      button: true,
      label: '$label radar view',
      child: SizedBox(
        width: width,
        height: 48,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('muscle-radar-mode-${value ? 'detailed' : 'simple'}'),
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(10),
            child: Center(
              child: Container(
                width: width - 4,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? activeFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: activeFill.withValues(alpha: .24),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: GymTypography.display(
                    fontSize: 9,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: .5,
                    color: selected ? Colors.white : colors.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Align(
      alignment: Alignment.center,
      child: SizedBox(
        width: 166,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 166,
              height: 32,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.hairline),
                boxShadow: Theme.of(context).brightness == Brightness.light
                    ? const [
                        BoxShadow(
                          color: Color(0x0A101020),
                          blurRadius: 16,
                          offset: Offset(0, 5),
                        ),
                      ]
                    : null,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _chip(context, 'Simple', false, 72),
                const SizedBox(width: 4),
                _chip(context, 'Detailed', true, 86),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
