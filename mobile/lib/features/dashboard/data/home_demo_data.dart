import '../domain/home_models.dart';

const homeWorkouts = [
  WorkoutSummary(
    name: 'Bench Press',
    sets: 4,
    reps: 8,
    weight: '120kg',
    muscles: 'Chest',
  ),
  WorkoutSummary(
    name: 'Deadlift',
    sets: 3,
    reps: 5,
    weight: '160kg',
    muscles: 'Back',
  ),
  WorkoutSummary(
    name: 'Pull-Ups',
    sets: 4,
    reps: 12,
    weight: 'BW',
    muscles: 'Back',
  ),
  WorkoutSummary(
    name: 'OHP',
    sets: 3,
    reps: 10,
    weight: '80kg',
    muscles: 'Shoulders',
  ),
];

const homeMuscleFocus = [
  MuscleFocusValue(label: 'BACK', value: 90, colorRole: MuscleColorRole.accent),
  MuscleFocusValue(label: 'CHEST', value: 65, colorRole: MuscleColorRole.peach),
  MuscleFocusValue(
    label: 'SHOULDERS',
    value: 72,
    colorRole: MuscleColorRole.electric,
  ),
  MuscleFocusValue(label: 'ARMS', value: 58, colorRole: MuscleColorRole.purple),
  MuscleFocusValue(label: 'CORE', value: 78, colorRole: MuscleColorRole.green),
  MuscleFocusValue(label: 'LEGS', value: 60, colorRole: MuscleColorRole.amber),
];

const homeProgressMetrics = [
  ProgressMetric(
    label: 'Workout',
    percent: 78,
    colorRole: MuscleColorRole.accent,
  ),
  ProgressMetric(
    label: 'Nutrition',
    percent: 62,
    colorRole: MuscleColorRole.electric,
  ),
  ProgressMetric(
    label: 'Recovery',
    percent: 90,
    colorRole: MuscleColorRole.purple,
  ),
  ProgressMetric(label: 'Sleep', percent: 55, colorRole: MuscleColorRole.green),
];

const homeWeekActivity = [
  WeekActivity(label: 'M', percent: 85),
  WeekActivity(label: 'T', percent: 70),
  WeekActivity(label: 'W', percent: 0),
  WeekActivity(label: 'T', percent: 92),
  WeekActivity(label: 'F', percent: 65),
  WeekActivity(label: 'S', percent: 0),
  WeekActivity(label: 'S', percent: 40),
];
