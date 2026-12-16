# Workout hub navigation

## Goal & WBS

Make the Workout tab's logger, program editor, template library, and AI Coach discoverable through a four-card landing screen, aligned with T-03, T-05, and T-08.

## Scope & non-goals

Mobile UI and navigation only. Existing logging, program, library, and Coach flows remain in place. No backend or API contract changes and no separate AI workout logging flow.

## Architecture & decisions

`WorkoutHubScreen` is a new themed, responsive two-column surface. A 12-second animation sweeps across the four cards in sequence and stops for reduced motion or when the Workout tab is hidden. `WorkoutScreen` owns hub/logger/library view state. Draft restoration and external program starts open the logger; tab reselection opens the logger only while a draft is active. After completion, the next tab visit opens the hub.

## Discoveries & blockers

The existing `IndexedStack` preserves Workout state across tabs. The AI Coach chat exists, but the mobile app has no separate AI logging screen. No implementation blockers.

## Validation & outcome

`flutter analyze --no-pub` reported no issues. Focused widget, workout logging, and accessibility tests passed (26 tests), including 200% text sizing. The full mobile test suite reached 157 passes and three failures in existing goals/preferences and friend-sharing integration scenarios; isolated failures occur outside the changed Workout files. Existing files and workout persistence behavior were retained.

## Remaining work

None for this UI change.
