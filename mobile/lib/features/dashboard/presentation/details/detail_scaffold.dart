import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

/// Shared scaffold for enlarged Home and body-measurement detail screens.
///
/// Uses the app's default scaffold background (`Theme.of(context).scaffoldBackgroundColor`),
/// a top-left back button (`>= 48x48`), and a vertically & horizontally centered
/// scrollable container so compact screens and large text scales never overflow.
class HomeWidgetDetailScaffold extends StatelessWidget {
  const HomeWidgetDetailScaffold({
    required this.screenKey,
    required this.backKey,
    required this.headerLabel,
    required this.child,
    this.backTooltip = 'Back to home',
    super.key,
  });

  final Key screenKey;
  final Key backKey;
  final String headerLabel;
  final Widget child;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      key: screenKey,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    key: backKey,
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: backTooltip,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.chevron_left),
                    color: colors.text,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      headerLabel.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, constraints.maxHeight - 36),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeWidgetDetailSheetScaffold extends StatelessWidget {
  const HomeWidgetDetailSheetScaffold({
    required this.screenKey,
    required this.backKey,
    required this.scrollKey,
    required this.headerLabel,
    required this.child,
    super.key,
  });

  final Key screenKey;
  final Key backKey;
  final Key scrollKey;
  final String headerLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      key: screenKey,
      color: colors.card.withValues(alpha: .94),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.muted.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      headerLabel.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  IconButton(
                    key: backKey,
                    tooltip: 'Close details',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    color: colors.text,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.hairline),
            Expanded(
              child: SingleChildScrollView(
                key: scrollKey,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DetailStatCell extends StatelessWidget {
  const DetailStatCell({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.display(
            fontSize: 10,
            color: colors.muted,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.display(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
      ],
    );
  }
}
