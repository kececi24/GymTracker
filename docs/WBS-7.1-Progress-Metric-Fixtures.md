# WBS-7.1 / WBS-7.2 Progress metric fixtures

This fixture records the calculation rules and expected values used by `ProgressMetricFixturesTests`. The calculations below are hand-computed from the workout sets. The test compares the API response with them without calling production metric code.

## Rules

- The default period is eight consecutive Monday-to-Monday weeks in the user's `displayTimezone`. Requests can select 4, 8, or 12 weeks. The start is included and the next Monday is excluded.
- `sessions` counts workout records, including a workout with an empty set list.
- Resistance `volumeKg` is the sum of `repetitions × explicit loadKg` for resistance sets. A zero load is explicit and contributes zero. A missing load contributes no volume.
- `bodyweightRepetitions` sums repetitions only for exercises categorized as `Bodyweight`.
- Each exercise's `bestLoadKg` is its maximum explicit resistance load in the selected period. A null load does not compete. An explicit zero remains a valid best when no higher load exists. Bodyweight exercises have no load record.
- Each exercise's `bestRepetitions` is calculated independently as its maximum repetitions, regardless of load.
- Weekly exercise arrays contain each week's maximum load and repetitions. A week without a matching set is `null`.
- Editing replaces a workout's set collection. Deleting a workout removes all its sets from subsequent results. All values are private to the authenticated owner.
- Workout records after the fixed current instant are excluded from period calculations, even if their local dates fall inside a displayed week. They remain in workout history.

The integration test fixes the clock at `2026-12-09T12:00:00Z` and uses UTC for its main fixture. The eight week starts are `2026-10-19`, `2026-10-26`, `2026-11-02`, `2026-11-09`, `2026-11-16`, `2026-11-23`, `2026-11-30`, and `2026-12-07`.

## Initial workout fixture

| Date | Sets | Resistance volume | Bodyweight repetitions |
| --- | --- | ---: | ---: |
| 2026-10-20 | Bench 5×80 kg, bench 12×null, squat 4×100 kg, deadlift 2×0 kg, push-up 12 | 5×80 + 4×100 + 2×0 = **800 kg-reps** | **12** |
| 2026-10-23 | Bench 3×100 kg, deadlift 5×110 kg, push-up 7 | 3×100 + 5×110 = **850 kg-reps** | **7** |
| 2026-10-28 | Bench 8×60 kg, push-up 10 | 8×60 = **480 kg-reps** | **10** |
| 2026-11-17 | Bench 2×75 kg, push-up 5 | 2×75 = **150 kg-reps** | **5** |

The first week contains two sessions, **1,650 kg-reps**, and **19 bodyweight repetitions**. The second and fifth weeks contain respectively `(1, 480, 10)` and `(1, 150, 5)` for `(sessions, volumeKg, bodyweightRepetitions)`; other weeks are `(0, 0, 0)`.

Initial exercise records within the eight weeks:

| Exercise | Best load | Best repetitions | Weekly load points | Weekly repetition points |
| --- | ---: | ---: | --- | --- |
| Bench press | 100 kg | 12 | `[100, 60, null, null, 75, null, null, null]` | `[12, 8, null, null, 2, null, null, null]` |
| Back squat | 100 kg | 4 | `[100, null, null, null, null, null, null, null]` | `[4, null, null, null, null, null, null, null]` |
| Deadlift | 110 kg | 5 | `[110, null, null, null, null, null, null, null]` | `[5, null, null, null, null, null, null, null]` |
| Push-up | null | 12 | `[null, null, null, null, null, null, null, null]` | `[12, 10, null, null, 5, null, null, null]` |

The bench's 100 kg load record comes from its 3-rep set, while the 12-rep record comes from a separate set with missing load. This makes the two record calculations independently observable. The deadlift fixture distinguishes a valid zero load from a missing load.

## Edit and delete expectations

Edit the 2026-10-20 workout to bench `6×90 kg`, squat `2×100 kg`, deadlift `4×0 kg`, and push-up `10`:

- The first week's result becomes `(2 sessions, 1,590 kg-reps, 17 bodyweight repetitions)`.
- Bench records remain `(100 kg, 8 reps)` because the 2026-10-23 bench still supplies the load record and the later 2026-10-28 workout supplies the reps record.
- Squat becomes `(100 kg, 2 reps)`; deadlift remains `(110 kg, 5 reps)`.

Then delete the 2026-10-23 workout:

- The first week's result becomes `(1 session, 740 kg-reps, 10 bodyweight repetitions)`.
- Bench records become `(90 kg, 8 reps)`, from different weeks.
- Deadlift records become `(0 kg, 4 reps)`, proving both zero-load validity and recalculation after removal of the 110 kg / 5-rep set.
- History has three workouts. The other user's 50×500 kg bench set is absent from this history and does not affect its metrics.
- A workout dated `2026-12-10T18:00Z` is in the eight-week display window but later than the frozen current instant. Its 500×1,000 kg set is excluded from the current-week totals and exercise records while the workout remains visible in history.

For `?weeks=4`, the starts are `2026-11-16`, `2026-11-23`, `2026-11-30`, and `2026-12-07`. Only the November 17 workout is in that range, so the bench record is `(75 kg, 2 reps)` and its points are `[75, null, null, null]` and `[2, null, null, null]`. A period value outside `4`, `8`, or `12` is rejected with `400`.

## Profile-timezone boundary fixture

With the profile set to `Europe/Istanbul` (UTC+3), a workout at `2026-12-06T20:59Z` belongs to the week starting November 30, while one at `2026-12-06T21:00Z` is exactly Monday 00:00 local and belongs to the week starting December 7. At 50 kg×3 and 60 kg×4 respectively, those weeks report `(1, 150, 0)` and `(1, 240, 0)`; the eight-week bench points end in `(50, 3)` and `(60, 4)`.
