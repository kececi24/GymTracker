# Exercise target contract and catalogue review

The stable IDs below are stored on each exercise and returned by the catalogue and progress APIs. The progress endpoints include every target, including zero-count targets. Only the primary target contributes to completed-set totals.

| ID | Display label | Existing silhouette paths |
| --- | --- | --- |
| `neck` | Neck | `neck` |
| `trapezius` | Trapezius | `trapezius` |
| `shoulder` | Shoulder | `deltoids` |
| `chest` | Chest | `chest` |
| `back-wing` | Back / Wing | `upper-back` |
| `erector-spinae` | Erector Spinae | `lower-back` |
| `biceps` | Biceps | `biceps` |
| `triceps` | Triceps | `triceps` |
| `forearm` | Forearm | `forearm` |
| `abs-core` | Abs / Core | `abs`, `obliques` |
| `leg` | Leg | `quadriceps`, `hamstring`, `adductors`, `tibialis` |
| `calf` | Calf | `calves` |
| `hips` | Hips | `gluteal` |
| `cardio` | Cardio | Labeled control |
| `full-body` | Full Body | Labeled control |

Back / Wing uses the existing upper-back shape for both the lats and middle back. The existing front and back artwork is reused for both body variants. Tapping a path or target row opens its current-week status and primary matches. The user can return to the same map side after viewing equipment and instructions.

## Catalogue decisions

The [review record](../../backend/GymTracker.Api/Data/Migrations/Catalogue/ExerciseTargetReview.json) records the 80 entries selected for the repetitions/load picker, including exercise IDs, source IDs, target assignments, equipment, category, ordered instructions, and reviewer. The selection was reviewed by Codex. Human exercise-content sign-off is pending.

The import uses [Free Exercise DB v1.1.0](https://github.com/yuhonas/free-exercise-db/releases/tag/v1.1.0) JSON. All 888 stored exercises and their original IDs remain available for historical references. The 80-entry selection includes all 20 original exercises and covers all 15 targets. Entries outside the selection remain addressable by ID for existing workouts and saved programs.

- Glutes and abductors map to Hips, calves map to Calf, and traps, forearms, and lower back map to their own targets. A calf raise does not add sets to Leg.
- Jumping jacks and rope jumps can be counted as repetitions and are included under Cardio. Treadmill walking, swimming, and cycling remain historical entries because distance or duration is the usual unit.
- Burpees, clean and press, kettlebell thrusters, and the lunge-style Turkish get-up are assigned Full Body after individual review. Other compound movements keep their anatomical primary target.
- Historical totals are recalculated from existing exercise IDs. A saved biceps curl previously counted as Arms now counts as Biceps. The migration preserves workout sets, template links, and program versions.

| Example excluded source ID | Decision |
| --- | --- |
| `Walking_Treadmill` | Historical only. A treadmill session needs time or distance. |
| `Swimming_Freestyle` | Historical only. Swimming needs lap, distance, or duration data. |
| `Bicycling_Stationary` | Historical only. Cycling cadence is distinct from a completed set. |

All source entries outside the recorded selection default to historical-only until reviewed for this logging model.
