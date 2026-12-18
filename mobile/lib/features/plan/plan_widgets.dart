import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

TextStyle planDisplay(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w600,
  double? spacing,
}) => GymTypography.display(
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.gym.text,
  letterSpacing: spacing,
);

TextStyle planBody(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w400,
}) => GymTypography.body(
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.gym.muted,
);

BoxDecoration planCard(
  BuildContext context, {
  double radius = 17,
  Color? color,
  Color? border,
}) => BoxDecoration(
  color: color ?? context.gym.card,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border ?? context.gym.hairline),
);

Widget planIconButton(
  BuildContext context,
  IconData icon,
  VoidCallback onTap, {
  Key? key,
  String? tooltip,
  bool accent = false,
  double size = 48,
}) => Tooltip(
  message: tooltip ?? '',
  child: Semantics(
    button: true,
    label: tooltip,
    excludeSemantics: tooltip != null && tooltip.isNotEmpty,
    child: InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        decoration: planCard(
          context,
          radius: 14,
          color: accent
              ? context.gym.accent.withValues(alpha: .10)
              : context.gym.card,
          border: accent
              ? context.gym.accent.withValues(alpha: .28)
              : context.gym.hairline,
        ),
        child: Icon(
          icon,
          size: 21,
          color: accent ? context.gym.accent : context.gym.text,
        ),
      ),
    ),
  ),
);

Future<bool?> showCreateProgramPrompt(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (_) => const CreateProgramPromptDialog(),
  );
}

class CreateProgramPromptDialog extends StatelessWidget {
  const CreateProgramPromptDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final cancelButton = OutlinedButton(
      key: const ValueKey('plan-create-program-cancel'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.text,
        side: BorderSide(color: colors.hairline),
        shape: const StadiumBorder(),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(false),
      child: Text(
        'Cancel',
        textAlign: TextAlign.center,
        style: GymTypography.display(
          fontSize: 13,
          color: colors.text,
          letterSpacing: .6,
        ),
      ),
    );
    final confirmButton = FilledButton(
      key: const ValueKey('plan-create-program-confirm'),
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        elevation: 0,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(true),
      child: Text(
        'Create program',
        textAlign: TextAlign.center,
        style: GymTypography.display(
          fontSize: 13,
          color: Colors.white,
          letterSpacing: .6,
        ),
      ),
    );

    return Dialog(
      key: const ValueKey('plan-create-program-dialog'),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.hairline),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stackedActions =
                  MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
                  constraints.maxWidth < 290;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colors.accent.withValues(alpha: .24),
                            ),
                          ),
                          child: Icon(
                            Icons.edit_note_rounded,
                            size: 19,
                            color: colors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          'Create a program?',
                          key: const ValueKey('plan-create-program-title'),
                          style: GymTypography.display(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: planCard(context),
                    child: Text(
                      'You need a saved program before you can schedule a workout on your Plan. Create one now to schedule it for your selected date.',
                      style: GymTypography.body(
                        fontSize: 13,
                        color: colors.text,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (stackedActions)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cancelButton,
                        const SizedBox(height: 10),
                        confirmButton,
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(child: cancelButton),
                        const SizedBox(width: 10),
                        Expanded(child: confirmButton),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
