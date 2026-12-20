import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../profile/domain/weight_formatters.dart';
import '../../progress/domain/progress_models.dart';
import '../../progress/domain/home_summary_models.dart';
import 'home_models.dart';

enum VolumeMetricMode { resistance, bodyweight }

/// A single Monday-to-Sunday week point for the 8-week Volume trend chart.
@immutable
class ResolvedVolumeWeek {
  const ResolvedVolumeWeek({
    required this.startDate,
    required this.volumeKg,
    required this.bodyweightReps,
    this.sessions,
    this.sets,
  });

  final DateTime startDate;
  final double volumeKg;
  final int bodyweightReps;
  final int? sessions;
  final int? sets;

  double valueFor(VolumeMetricMode mode, {required bool imperial}) =>
      mode == VolumeMetricMode.bodyweight
      ? bodyweightReps.toDouble()
      : weightForDisplay(volumeKg, imperial: imperial);
}

const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Formats a Monday–Sunday week range such as `Nov 16–22` or `Nov 30–Dec 6`.
String formatWeekRange(DateTime monday) {
  final start = DateTime(monday.year, monday.month, monday.day);
  final end = DateTime(start.year, start.month, start.day + 6);
  final startMonth = _shortMonths[start.month - 1];
  final endMonth = _shortMonths[end.month - 1];
  if (start.month == end.month) {
    return '$startMonth ${start.day}–${end.day}';
  }
  return '$startMonth ${start.day}–$endMonth ${end.day}';
}

/// Formats a compact week start date for the X-axis such as `Nov 16`.
String formatShortWeekDate(DateTime monday) =>
    '${_shortMonths[monday.month - 1]} ${monday.day}';

/// Formats a local date-time such as `Nov 16 · 18:30`.
String formatShortDateTime(DateTime local) {
  final h = local.hour.toString().padLeft(2, '0');
  final m = local.minute.toString().padLeft(2, '0');
  return '${_shortMonths[local.month - 1]} ${local.day} · $h:$m';
}

/// Resolves the 8 Monday-based weekly points using backend `weeklyTrend` when
/// available, or computes exact Monday–Sunday ranges from [now] as a fallback.
List<ResolvedVolumeWeek> resolveWeeklyTrendPoints(
  HomeWeeklySummary? summary, {
  DateTime? now,
}) {
  if (summary == null) return const [];
  if (summary.weeklyTrend.isNotEmpty) {
    return [
      for (final point in summary.weeklyTrend)
        ResolvedVolumeWeek(
          startDate: DateTime(
            point.startDate.year,
            point.startDate.month,
            point.startDate.day,
          ),
          volumeKg: point.volumeKg,
          bodyweightReps: point.bodyweightReps,
          sessions: point.sessions,
          sets: point.sets,
        ),
    ];
  }
  final count = math.max(
    summary.weeklyVolumeTrend.length,
    summary.weeklyBodyweightTrend.length,
  );
  if (count == 0) return const [];
  final localNow = (now ?? DateTime.now()).toLocal();
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  final thisMonday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - 1),
  );
  final firstMonday = DateTime(
    thisMonday.year,
    thisMonday.month,
    thisMonday.day - 7 * (count - 1),
  );
  return List<ResolvedVolumeWeek>.generate(count, (i) {
    final start = DateTime(
      firstMonday.year,
      firstMonday.month,
      firstMonday.day + i * 7,
    );
    final vol = i < summary.weeklyVolumeTrend.length
        ? summary.weeklyVolumeTrend[i]
        : 0.0;
    final bw = i < summary.weeklyBodyweightTrend.length
        ? summary.weeklyBodyweightTrend[i]
        : 0;
    final isCurrent = i == count - 1;
    final isPrevious = i == count - 2;
    return ResolvedVolumeWeek(
      startDate: start,
      volumeKg: vol,
      bodyweightReps: bw,
      sessions: isCurrent
          ? summary.sessions
          : isPrevious
          ? summary.previousSessions
          : null,
      sets: isCurrent
          ? summary.totalSets
          : isPrevious
          ? summary.previousTotalSets
          : null,
    );
  });
}

/// Resolved Training Volume / Bodyweight presentation metrics shared between
/// the Home bento card and the enlarged Volume detail screen.
@immutable
class VolumeTrendMetrics {
  const VolumeTrendMetrics({
    required this.mode,
    required this.title,
    required this.valueText,
    required this.unit,
    required this.delta,
    required this.trendValues,
    required this.currentRaw,
    required this.previousRaw,
    required this.hasOnlyBodyweightActivity,
    required this.bodyweightRepsThisWeek,
  });

  final VolumeMetricMode mode;
  final String title;
  final String valueText;
  final String unit;
  final HomeMetricDelta? delta;
  final List<double> trendValues;
  final double currentRaw;
  final double previousRaw;
  final bool hasOnlyBodyweightActivity;
  final int bodyweightRepsThisWeek;

  bool get useBodyweight => mode == VolumeMetricMode.bodyweight;

  static VolumeTrendMetrics fromSummary(
    HomeWeeklySummary? data, {
    VolumeMetricMode mode = VolumeMetricMode.resistance,
    bool imperial = false,
  }) {
    final hasOnlyBodyweight =
        data != null &&
        data.volumeKg <= 0 &&
        data.weeklyVolumeTrend.every((v) => v <= 0) &&
        (data.bodyweightReps > 0 ||
            data.previousBodyweightReps > 0 ||
            data.weeklyBodyweightTrend.any((v) => v > 0));
    final useBodyweight = mode == VolumeMetricMode.bodyweight;
    final trendValues = data == null
        ? const <double>[]
        : useBodyweight
        ? data.weeklyBodyweightTrend.map((v) => v.toDouble()).toList()
        : [
            for (final volume in data.weeklyVolumeTrend)
              weightForDisplay(volume, imperial: imperial),
          ];
    final currentVolume = weightForDisplay(
      data?.volumeKg ?? 0,
      imperial: imperial,
    );
    final valueText = data == null
        ? '—'
        : useBodyweight
        ? '${data.bodyweightReps}'
        : formatCompactVolume(currentVolume);
    final unit = data == null
        ? ''
        : useBodyweight
        ? 'bw reps'
        : volumeUnit(imperial: imperial);
    final delta = data == null
        ? null
        : useBodyweight
        ? computePercentDelta(
            data.bodyweightReps.toDouble(),
            data.previousBodyweightReps.toDouble(),
          )
        : computePercentDelta(data.volumeKg, data.previousVolumeKg);
    return VolumeTrendMetrics(
      mode: mode,
      title: useBodyweight ? 'Bodyweight reps' : 'Training volume',
      valueText: valueText,
      unit: unit,
      delta: delta,
      trendValues: trendValues,
      currentRaw: data == null
          ? 0
          : (useBodyweight ? data.bodyweightReps.toDouble() : currentVolume),
      previousRaw: data == null
          ? 0
          : (useBodyweight
                ? data.previousBodyweightReps.toDouble()
                : weightForDisplay(data.previousVolumeKg, imperial: imperial)),
      hasOnlyBodyweightActivity: hasOnlyBodyweight,
      bodyweightRepsThisWeek: data?.bodyweightReps ?? 0,
    );
  }
}

/// Builds normalized Mon-Sun bar items from [HomeWeeklySummary.dailyActivity].
List<WeekActivity> buildWeekActivityBars(HomeWeeklySummary? summary) {
  const fallbackLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  final daily = summary?.dailyActivity;
  if (daily == null || daily.length != 7) {
    return [
      for (final label in fallbackLabels)
        WeekActivity(label: label, percent: 0),
    ];
  }
  final maxSets = daily.fold<int>(0, (best, d) => math.max(best, d.sets));
  return [
    for (final day in daily)
      WeekActivity(
        label: day.label,
        percent: maxSets == 0 || day.sets <= 0
            ? 0
            : (day.sets / maxSets * 100).clamp(12.0, 100.0),
      ),
  ];
}

/// Resolves the 0-based weekday index (`0 = Mon .. 6 = Sun`) for Today.
int resolveWeekHighlightIndex(HomeWeeklySummary? summary, DateTime now) {
  final daily = summary?.dailyActivity;
  if (daily != null && daily.length == 7) {
    final index = daily.indexWhere((d) => d.isToday);
    if (index >= 0) return index;
  }
  return now.toLocal().weekday - 1;
}

/// Resolved day window for the consistency card and its zoomed detail screen.
///
/// During cold start (first 29 days since account creation / first workout),
/// Day 1 starts at index `0` and only elapsed days up to Today are included.
/// From Day 30 onward, switches to the rolling 30-day window.
@immutable
class ConsistencyWindow {
  const ConsistencyWindow({
    required this.days,
    required this.todayIndex,
    required this.daysSinceStart,
    required this.isColdStart,
  });

  final List<bool> days;
  final int todayIndex;
  final int daysSinceStart;
  final bool isColdStart;

  String get headerLabel =>
      isColdStart ? 'DAY $daysSinceStart OF 30' : 'LAST 30 DAYS';

  int get activeDays => days.where((d) => d).length;
}

ConsistencyWindow resolveConsistencyWindow(
  HomeConsistency? data, {
  DateTime? accountCreatedAtUtc,
  DateTime? now,
}) {
  final rawDays = data != null && data.last30Days.length == 30
      ? data.last30Days
      : List<bool>.filled(30, false);

  int effectiveDaysSinceStart;
  final backendDays = data?.daysSinceStart;
  if (backendDays != null && backendDays >= 1) {
    effectiveDaysSinceStart = backendDays;
  } else if (accountCreatedAtUtc != null) {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayDay = DateTime(localNow.year, localNow.month, localNow.day);
    final createdLocal = accountCreatedAtUtc.toLocal();
    final createdDay = DateTime(
      createdLocal.year,
      createdLocal.month,
      createdLocal.day,
    );
    var computed = math.max(1, todayDay.difference(createdDay).inDays + 1);
    final firstActiveIndex = rawDays.indexOf(true);
    if (firstActiveIndex >= 0) {
      computed = math.max(computed, 30 - firstActiveIndex);
    }
    effectiveDaysSinceStart = computed;
  } else {
    effectiveDaysSinceStart = 30;
  }

  final isColdStart = effectiveDaysSinceStart < 30;
  final visibleCount = isColdStart ? effectiveDaysSinceStart : 30;
  final visibleDays = rawDays.sublist(30 - visibleCount);

  return ConsistencyWindow(
    days: visibleDays,
    todayIndex: visibleCount - 1,
    daysSinceStart: effectiveDaysSinceStart,
    isColdStart: isColdStart,
  );
}

/// Builds a concise 1-line training nudge from weekly muscle-group set counts.
String muscleFocusNudge(BodyMapData data) {
  if (!data.hasWorkoutHistory) {
    return 'Log your first workout to light up your weekly muscle map.';
  }
  final untouched = data.groups
      .where((g) => g.sets == 0)
      .map((g) => g.label)
      .toList();
  if (untouched.isEmpty) {
    return 'Every exercise target has logged sets this week.';
  }
  if (untouched.length == data.groups.length) {
    return 'No sets logged yet this week — pick a session to get started.';
  }
  if (untouched.length == 1) {
    return '${untouched.first} is still at 0 sets this week.';
  }
  if (untouched.length == 2) {
    return '${untouched[0]} and ${untouched[1]} are still at 0 sets this week.';
  }
  return '${untouched[0]}, ${untouched[1]}, and ${untouched.length - 2} more are at 0 sets this week.';
}

@immutable
class HomeMetricDelta {
  const HomeMetricDelta(this.text, {required this.positive});
  final String text;
  final bool positive;
}

HomeMetricDelta? computePercentDelta(double current, double previous) {
  if (previous <= 0) {
    if (current <= 0) return null;
    return const HomeMetricDelta('New', positive: true);
  }
  final pct = ((current - previous) / previous * 100).round();
  if (pct == 0) return const HomeMetricDelta('0%', positive: true);
  return HomeMetricDelta('${pct > 0 ? '+' : ''}$pct%', positive: pct > 0);
}

HomeMetricDelta? computeSignedIntDelta(int diff) {
  if (diff == 0) return null;
  return HomeMetricDelta('${diff > 0 ? '+' : ''}$diff', positive: diff > 0);
}

String formatCompactVolume(double value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}
