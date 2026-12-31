import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanLoadError extends StatelessWidget {
  const PlanLoadError({super.key});

  @override
  Widget build(BuildContext context) => Text(
    'Could not load your plan.',
    style: TextStyle(color: context.gym.muted),
  );
}

class PlanScreenLayout extends StatelessWidget {
  const PlanScreenLayout({
    required this.monthly,
    required this.timezone,
    required this.onToggleCalendar,
    required this.onRefresh,
    required this.children,
    super.key,
  });

  final bool monthly;
  final String timezone;
  final VoidCallback onToggleCalendar;
  final RefreshCallback onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  if (monthly) ...[
                    planIconButton(
                      context,
                      Icons.chevron_left,
                      onToggleCalendar,
                      key: const Key('schedule-back'),
                      tooltip: 'Back to workout plan',
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          monthly ? 'MONTHLY PLAN' : 'WORKOUT PLAN',
                          style: planDisplay(
                            context,
                            monthly ? 23 : 24,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          monthly
                              ? 'Make time. Build consistency.'
                              : 'Track, train, and improve.',
                          style: planBody(context, 11),
                        ),
                        Text('Times in $timezone', style: planBody(context, 9)),
                      ],
                    ),
                  ),
                  if (monthly)
                    Container(
                      width: 43,
                      height: 43,
                      decoration: planCard(
                        context,
                        radius: 13,
                        color: colors.accent.withValues(alpha: .1),
                        border: colors.accent.withValues(alpha: .24),
                      ),
                      child: Icon(
                        Icons.calendar_month_outlined,
                        size: 21,
                        color: colors.accent,
                      ),
                    )
                  else
                    planIconButton(
                      context,
                      Icons.calendar_month_outlined,
                      onToggleCalendar,
                      key: const Key('plan-open-calendar'),
                      tooltip: 'Open monthly calendar',
                      accent: true,
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                key: const PageStorageKey<String>('plan-scroll-position'),
                onRefresh: onRefresh,
                child: ListView(
                  key: const Key('plan-overview-screen'),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
