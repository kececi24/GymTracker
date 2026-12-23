import 'package:flutter/material.dart';

import '../theme/gym_theme.dart';
import '../theme/gym_typography.dart';

typedef GymModeOption = ({
  String label,
  String semanticLabel,
  Key key,
  int width,
});

class GymModeSwitch extends StatelessWidget {
  const GymModeSwitch({
    super.key,
    required this.first,
    required this.second,
    required this.secondSelected,
    required this.onChanged,
  });

  final GymModeOption first;
  final GymModeOption second;
  final bool secondSelected;
  final ValueChanged<bool> onChanged;

  static const optionRadius = 9.0;

  static Color selectedFill(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFC93000)
      : context.gym.accent;

  Widget _option(BuildContext context, GymModeOption option, bool value) {
    final colors = context.gym;
    final selected = secondSelected == value;
    final activeFill = selectedFill(context);
    return Expanded(
      flex: option.width,
      child: Semantics(
        selected: selected,
        button: true,
        label: option.semanticLabel,
        child: SizedBox(
          height: 48,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: option.key,
              onTap: () => onChanged(value),
              borderRadius: BorderRadius.circular(10),
              child: Center(
                child: Container(
                  width: double.infinity,
                  height: 28,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? activeFill : Colors.transparent,
                    borderRadius: BorderRadius.circular(optionRadius),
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
                    option.label,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Align(
      alignment: Alignment.center,
      child: SizedBox(
        width: first.width + second.width + 8.0,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                children: [
                  _option(context, first, false),
                  const SizedBox(width: 4),
                  _option(context, second, true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
