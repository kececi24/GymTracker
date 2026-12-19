import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

final preferencesOptionFill = GymColors.light.heroEnd;
final preferencesOptionText = GymColors.light.text;
final preferencesOptionBorder = BorderSide(color: GymColors.light.hairline);

InputDecoration goalsFieldDecoration(
  BuildContext context, {
  required String label,
  required IconData icon,
  String? hint,
}) {
  final colors = context.gym;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GymTypography.body(fontSize: 12, color: colors.muted),
    floatingLabelStyle: GymTypography.body(fontSize: 12, color: colors.accent),
    hintStyle: GymTypography.body(fontSize: 13, color: colors.muted),
    prefixIcon: Icon(icon, size: 19, color: colors.muted),
    filled: true,
    fillColor: colors.fill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: colors.hairline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: colors.accent, width: 1.5),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
  );
}

class PreferencesStatusBanner extends StatelessWidget {
  const PreferencesStatusBanner({
    required this.message,
    required this.isError,
    super.key,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final tint = isError ? colors.accent : colors.green;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tint.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: tint,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GymTypography.body(
                  color: isError ? colors.accent : colors.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PreferencesSectionCard extends StatelessWidget {
  const PreferencesSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: colors.muted,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
