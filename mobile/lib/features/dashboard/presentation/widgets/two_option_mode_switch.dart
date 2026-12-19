import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class TwoOptionModeSwitch extends StatelessWidget {
  const TwoOptionModeSwitch({
    required this.secondSelected,
    required this.firstLabel,
    required this.secondLabel,
    required this.firstSemanticLabel,
    required this.secondSemanticLabel,
    required this.firstKey,
    required this.secondKey,
    this.firstWidth = 81,
    this.secondWidth = 81,
    required this.onChanged,
    super.key,
  });

  final bool secondSelected;
  final String firstLabel;
  final String secondLabel;
  final String firstSemanticLabel;
  final String secondSemanticLabel;
  final Key firstKey;
  final Key secondKey;
  final double firstWidth;
  final double secondWidth;
  final ValueChanged<bool> onChanged;

  Widget _chip(BuildContext context, {required bool value}) {
    final colors = context.gym;
    final selected = secondSelected == value;
    final activeFill = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFC93000)
        : colors.accent;
    final width = value ? secondWidth : firstWidth;
    final label = value ? secondLabel : firstLabel;
    return Semantics(
      selected: selected,
      button: true,
      label: value ? secondSemanticLabel : firstSemanticLabel,
      child: SizedBox(
        width: width,
        height: 48,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: value ? secondKey : firstKey,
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
    return SizedBox(
      width: firstWidth + secondWidth + 8,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: double.infinity,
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
              _chip(context, value: false),
              const SizedBox(width: 4),
              _chip(context, value: true),
            ],
          ),
        ],
      ),
    );
  }
}
