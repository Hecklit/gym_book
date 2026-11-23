# Changelog

All notable changes to GymBook will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.21] - 2026-11-23
### Added
- **Working Set Counter & Soft Guardrail (`Sets: N/5`)**:
  - Added a `Sets: N/5` pill in the `Workout Progression` header (excluding warmup sets `W`), turning orange at 5 working sets and red above 5.
  - Updated the `Add Set` button to display a soft guardrail (`Add Extra Set (5+ — diminishing returns)`) once 5 working sets are reached, nudging toward quality sets without blocking extra sets.
- **Reduced Volume Weighting Above 5 Working Sets**:
  - Updated exercise volume calculations (`ExerciseCardWidget`, `ProgressionCalculator`, and `DBHelper` presets) so the first 5 working sets count at **100%**, while any working sets beyond 5 (6th+) count at **50%** toward session volume and Volume PRs (warmup sets remain excluded).

---

## [1.0.20] - 2026-11-23
### Fixed
- **Unified Oldest Unbroken Record Detection**:
  - Updated `ProgressionCalculator.computePRTargets` to evaluate 6-month records chronologically ascending with strict `>` (matching `computeExerciseRecordStatuses`), and unified `ExerciseCardWidget` to use `exerciseRecordStatuses` as the single source of truth so **Next Targets** and active workout cards always highlight the exact same record to break next.

---

## [1.0.19] - 2026-11-23
### Added
- **Record-Targeted Workout Presets (`Last`, `Volume`, `Max Weight`, `Max Vol/Set`)**:
  - Added quick preset chips directly on each active `ExerciseCardWidget` to switch between **Last** session and the exact historical workout that set/broke your **Volume**, **Max Weight**, or **Max Vol/Set** record.
  - Highlights the preset matching your longest-unbroken record (`⏳`) and pre-fills all sets, weights, reps, warmup flags, and notes from that record-breaking session (with a safety confirmation if you have already completed sets).

---

## [1.0.18] - 2026-11-23
### Added
- **Empty Workout "Next Targets to Beat" Quick-Add**:
  - Starting an empty workout now displays your non-paused **Next Targets** (exercises with the longest unbroken records) right on the screen with 1-tap `+` addition.
- **Exercise Picker Next Targets & Multi-Add**:
  - Upgraded `ExercisePickerModal` to display each exercise's longest unbroken record (`⏳ Metric • Age`), sort by **Next Targets** vs **All (A–Z)**, and support **Multi-Add** mode for rapidly building a workout in one session.

---

## [1.0.17] - 2026-11-23
### Added
- **Workout History Personal Best (PB) Breakdown**:
  - Each workout card under the **Workouts** tab now displays a PB count badge (`N PB` / `N PBs`) and lists every Personal Best broken during that session (Exercise name + Max Weight, Volume, and/or Max Vol/Set), strictly exceeding prior sessions.
- **Longest Unbroken Records ("Next Targets") in Exercise Progress**:
  - Added a **Next Targets** view to the **Exercise Progress** tab, sorting exercises by whichever all-time record (Max Weight, Max Vol/Set, or Volume) has remained unbroken the longest.
  - Highlights the oldest unbroken record with its elapsed age and displays all 3 metric records per exercise for quick session planning.
- **Pause & Unpause Exercises**:
  - Added `isPaused` support (SQLite `is_paused` column with safe migration and backwards-compatible `BackupSerializer` normalization).
  - Pause/unpause exercises directly from the **Next Targets** list (with a collapsible **Paused Exercises** section to restore them) or from the **Exercise Library** menu.

---

## [1.0.16] - 2026-10-12
### Added
- **Accidental Deletion Prevention & Deep Swipe Threshold**:
  - Increased `Dismissible` swipe trigger threshold on active workout set rows to **65%** (`dismissThresholds: {DismissDirection.endToStart: 0.65}`), preventing diagonal thumb scrolls from accidentally triggering set deletion.
  - Enhanced delete background reveal with rounded container and clear `DELETE` badge.
- **Floating Undo Banner with Haptic Feedback**:
  - Displays a 4-second floating SnackBar notification (`Set N deleted  [UNDO]`) upon set deletion.
  - Tapping `[UNDO]` completely restores the set with all its weights, reps, checkmark state (`isCompleted`), warmup flags (`isWarmup`), and notes at its exact original position.
  - Triggers a tactile haptic buzz (`HapticFeedback.mediumImpact()`) on swipe deletion.
- **Sequential Set Order Normalization**:
  - `WorkoutProvider.deleteSet` and `WorkoutProvider.restoreSet` automatically normalize 1-based `setOrder` across sets for each exercise, keeping ordering clean and predictable.

---

## [1.0.15] - 2026-10-12
### Added
- **Unified In-Workout Progression & Comparison Table**:
  - Expanded the summary container at the bottom of each exercise card into a clean, 4-column comparison table covering **Volume**, **Max Weight**, and **Max Vol/Set**.
  - Displays **Current**, **Previous** (with delta badge), and **6-Month Max** (with relative age stamps: `Today`, `Yesterday`, `3d ago`, `2w ago`, `3mo ago`).
  - Strict progression coloring: current metrics and delta badges turn green strictly when current performance exceeds previous or 6-month records (no false positives when equal).
  - Stale record indicator (`oldestPRMetric`): highlights which 6-month benchmark has stood the longest without being broken.
- **Live Total Reps Counter**:
  - Compact counter badge (`Total Reps: N`) in the summary container header counting all reps (both planned and completed) for session-level volume management.
- **Mid-Workout Exercise Switch Pre-Population**:
  - Automatically clones all sets, weights, reps, warmup flags, and notes from the exercise's most recent previous session when adding an exercise mid-workout (e.g. swapping for an occupied machine), pre-populated with uncompleted checkmarks (`isCompleted: false`) ready for training.
- **Streamlined Exercise Card Layout**:
  - Removed the redundant `"Last: ..."` text summary banner at the top of exercise cards, recovering vertical screen space since historical sets are cloned directly into the table and compared in the bottom progression table.
- **Domain Progression & Target Calculations**:
  - Added unified 3-metric tracking (`PRRecord`, `ExercisePRTargets`, `ProgressionCalculator.computePRTargets`) including session volume, max weight, and max set volume.
  - Added automated unit and widget tests for relative age formatting, record calculation, and comparison table rendering.

---

## [1.0.14] - 2026-09-03
### Added
- **3-Tab Exercise Progression Statistics**:
  - Upgraded `ExerciseDetailScreen` with a 3-tab segmented graph selector:
    1. **Highest Weight per Workout**: Tracks maximum weight lifted per session regardless of reps.
    2. **Volume per Workout**: Tracks total load $\sum(\text{weight} \times \text{reps})$ per workout session.
    3. **Highest Volume per Set**: Tracks single-set peak work capacity $\max(\text{weight} \times \text{reps})$ per session.
  - Interactive `LineChart` progression graphs with customized tooltips, min/max Y axis bounds, and matching gradient fills.
  - Tab-specific PR cards with delta comparisons and all-time records.
  - Pure domain aggregator `ProgressionCalculator.computeExerciseWorkoutStats`.
- **Post-Workout Backup Reminders & Data Loss Prevention**:
  - Automatically flags when unbacked-up workouts are present (`hasWorkoutsAfterBackup`).
  - Added post-workout notification SnackBar upon finishing a workout with direct 1-tap `Backup Now` button.
  - Home screen banner and Cloud & Sync status badge indicate when new workouts have been recorded since the last backup.
### Removed
- **Integration Test Overhead**: Removed `integration_test` dependency and runner to streamline build times and development iteration.

---

## [1.0.13] - 2026-09-03
### Added
- **Toggleable Read-Only Mode for Exercises**: Added lock/unlock toggle to exercise cards during active workouts to prevent accidental modification of completed sets, weights, reps, notes, checkmarks, drag handles, or set deletion.
- **On-Device Integration Test**: Reinstated full `integration_test` suite (`integration_test/app_test.dart`) covering main navigation tabs, launch health, and UI assertions on physical devices.
### Fixed
- **Layout Overflow**: Resolved RenderFlex text overflow in `_StatCard` on the Home screen dashboard.

---

## [1.0.12] - 2026-09-03
### Fixed
- **Rest Timer Live Countdown**: Fixed timer synchronization between `RestTimerService` and `WorkoutProvider` so countdown ticks seamlessly update `RestTimerBanner` every second on screen.
### Added
- **Timer Countdown Tests**: Added unit and widget tests verifying timer decrementing, text formatting (`00:30` -> `00:29` -> `00:27`), quick additions (+15s), and auto-completion.

---

## [1.0.11] - 2026-09-03
### Changed
- **Architectural Cleanup & Modularization**:
  - Extracted pure domain math & 1RM calculator into `ProgressionCalculator` (`lib/domain/progression_calculator.dart`).
  - Extracted backup validation, normalization, and JSON conversion into `BackupSerializer` (`lib/services/backup_serializer.dart`).
  - Decoupled countdown timer state and tick isolation into `RestTimerService` (`lib/services/rest_timer_service.dart`).
  - Modularized `WorkoutHistoryScreen` with `WorkoutHistoryCard` and `ExerciseProgressTab`.
  - Modularized `WorkoutEditScreen` with `WorkoutSetEditor` and `WorkoutDurationDialog`.
  - Added centralized `AppTheme.accentPurple` for `WorkoutFocus.skill`.

---

## [1.0.10] - 2026-09-03
### Added
- **Rest Timer Beep Tone**: Implemented synthesized 3-pulse audio alert tone (1000Hz, 1000Hz, 1400Hz in 44.1kHz 16-bit PCM WAV) via `SoundService` whenever the rest timer finishes.
- **Timer Sound Setting**: Added toggle in Google Drive & Settings tab ("Play beep sound when rest timer finishes") with SharedPreferences persistence.

---

## [1.0.9] - 2026-09-03
### Added
- **Exercise Volume Comparison Footer**: Displays real-time total expected volume (`sum(weight * reps)`) for each exercise card during active workout sessions.
- **Previous Volume & Progression**: Compares planned/performed volume against the previous session with a colored progression delta badge (`+X (+Y%)`).
### Changed
- **Fixed 2-Line Layout**: Locked volume summary footer to a structured 2-line layout to prevent height jumps regardless of digit counts.

---

## [1.0.8] - 2026-09-03
### Added
- **Workout Focus Classification**: Added focus categorization with 4 distinct options:
  - **Full Body** (Default, Emerald Green)
  - **Upper Body** (Cyan)
  - **Leg day** (Orange)
  - **Skill** (Purple)
- **Workout Focus Selector**: Integrated chip selector in active workout top bar, finish workout dialog, past workout editor, and history cards.
- **Database Schema Migration**: Added `focus TEXT DEFAULT 'full_body'` to SQLite `workouts` table with auto-migration on launch.
### Fixed
- **Calendar Grid Alignment**: Fixed vertical alignment and square spacing in the 4-month minimal calendar grid so all 18 columns align seamlessly at the top and squares are color-coded by workout focus.

---

## [1.0.7] - 2026-08-28
### Added
- **Minimalist 4-Month Calendar Grid**: Added a GitHub-style activity contribution calendar in the Workout History tab showing the last 4 months of workouts (1 square per day, 18 weekly columns).
### Removed
- Removed "Repeat Last Workout" button from the main home screen for a cleaner layout.

---

## [1.0.5] - 2026-08-28
### Added
- **Auto Select-All on Number Field Focus**: Clicking into weight or reps input fields now highlights the entire number for instant keyboard replacement.
### Changed
- **Numeric Stepper Field Redesign**: Separated decrement `[-]` and increment `[+]` buttons to opposite sides of the number input.
- **Expanded Input Field Widths**: Reduced padding and margins to maximize visibility of large numbers on mobile displays.

---

## [1.0.1] - 2026-08-28
### Documentation
- Updated README and developer guides with complete architecture documentation and feature overview.

---

## [1.0.0] - 2026-08-28
### Added
- **Backup Reminder**: Added a 5-day overdue backup banner alert on the home screen with a 24-hour dismiss action.
- **App Version Display**: Displayed active Semantic Versioning badge (`v1.0.0`) in the Cloud & Sync tab header and footer.
- **E2E Test Suite**: Comprehensive integration test suite covering 6 end-to-end user workflows (workout lifecycle, progression, machine settings, backup & restore).
- **Core Architecture**:
  - Offline-first SQLite database with auto-migration.
  - Active workout logging with rest timer and vibration feedback.
  - Exercise management with custom seat/pin/machine settings and exercise notes.
  - Exercise progression tracking with 1RM estimation (Epley formula) and volume charts.
  - Google Drive JSON export and restore with chronological file naming.
