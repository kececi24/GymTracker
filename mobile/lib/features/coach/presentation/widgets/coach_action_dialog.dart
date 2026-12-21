import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';

class CoachActionDialog extends StatelessWidget {
  const CoachActionDialog({
    required this.icon,
    required this.title,
    required this.content,
    required this.actions,
    super.key,
  });

  final IconData icon;
  final String title;
  final Widget content;
  final List<Widget> actions;

  static ButtonStyle primaryButtonStyle(BuildContext context) =>
      FilledButton.styleFrom(
        backgroundColor: GymModeSwitch.selectedFill(context),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return AlertDialog(
      scrollable: true,
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.hairline),
      ),
      icon: Icon(icon, color: colors.accent),
      title: Text(
        title,
        style: GymTypography.display(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      content: content,
      actions: actions,
    );
  }
}
