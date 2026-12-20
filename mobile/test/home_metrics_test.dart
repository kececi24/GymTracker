import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/home/domain/home_metrics.dart';
import 'package:gymtracker/features/progress/domain/home_summary_models.dart';

import 'support/home_fixtures.dart';

void main() {
  test('muscleFocusNudge reports untouched groups and balanced training', () {
    expect(
      muscleFocusNudge(sampleStartingMap),
      'Log your first workout to light up your weekly muscle map.',
    );
    expect(
      muscleFocusNudge(sampleActiveMap),
      'Back and Core are still at 0 sets this week.',
    );
  });

  test(
    'resolveConsistencyWindow handles Day 1, Day 5, Day 30+, and fallback',
    () {
      final full30 = List<bool>.generate(30, (i) => i == 25 || i == 29);

      final day1 = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 1,
          sessionsThisWeek: 1,
          sessionsLastWeek: 0,
          last30Days: full30,
          daysSinceStart: 1,
        ),
      );
      expect(day1.isColdStart, isTrue);
      expect(day1.headerLabel, 'DAY 1 OF 30');
      expect(day1.days, [true]);
      expect(day1.todayIndex, 0);

      final day5 = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 2,
          sessionsThisWeek: 2,
          sessionsLastWeek: 0,
          last30Days: full30,
          daysSinceStart: 5,
        ),
      );
      expect(day5.isColdStart, isTrue);
      expect(day5.headerLabel, 'DAY 5 OF 30');
      expect(day5.days, [true, false, false, false, true]);
      expect(day5.todayIndex, 4);

      final mature = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 4,
          sessionsLast30Days: 2,
          sessionsThisWeek: 1,
          sessionsLastWeek: 1,
          last30Days: full30,
          daysSinceStart: 35,
        ),
      );
      expect(mature.isColdStart, isFalse);
      expect(mature.headerLabel, 'LAST 30 DAYS');
      expect(mature.days.length, 30);
      expect(mature.todayIndex, 29);

      // Fallback to accountCreatedAtUtc when backend omits daysSinceStart.
      final fallback = resolveConsistencyWindow(
        HomeConsistency(
          currentStreakDays: 1,
          bestStreakDays: 1,
          sessionsLast30Days: 1,
          sessionsThisWeek: 1,
          sessionsLastWeek: 0,
          last30Days: List<bool>.generate(30, (i) => i == 29),
        ),
        accountCreatedAtUtc: DateTime.utc(2026, 12, 4, 10, 0),
        now: DateTime.utc(2026, 12, 6, 12, 0),
      );
      expect(fallback.isColdStart, isTrue);
      expect(fallback.daysSinceStart, 3);
      expect(fallback.headerLabel, 'DAY 3 OF 30');
      expect(fallback.days, [false, false, true]);
      expect(fallback.todayIndex, 2);
    },
  );

  test(
    'formatWeekRange formats same-month and cross-month Monday-Sunday ranges',
    () {
      expect(formatWeekRange(DateTime(2026, 11, 16)), 'Nov 16–22');
      expect(formatWeekRange(DateTime(2026, 11, 30)), 'Nov 30–Dec 6');
    },
  );
}
