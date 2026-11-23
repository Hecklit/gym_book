# GymBook 🏋️‍♂️

A fast, privacy-focused, offline-first gym workout logger built with Flutter. Designed with a clean AMOLED true-black interface for seamless tracking at the gym, progressive overload progression, rich analytics, and automated Google Drive backup without third-party subscriptions or cloud lock-in.

---

## ✨ Features

### ⏱️ Live Workout Tracking & Floating Dock
- **Minimalist & Fast**: Minimal taps required during training with clear visual hierarchy, plus 1-tap **Next Targets** quick-add on empty workouts and **Multi-Add** in the exercise picker.
- **Persistent Floating Dock**: Freely browse exercises, analytics, and workout history while a session is active; tap the floating dock at any time to return to the active workout without losing progress.
- **🔒 Read-Only / Lock Mode**: Lock individual exercise cards with a single tap during active workouts to prevent accidental edits to weights, reps, checkmarks, notes, sets, or reordering.
- **Micro-Steppers**: Instant increment/decrement stepper buttons (`+2.5` / `-2.5` kg, `+1` / `-1` rep) with integrated manual typing.
- **Warmup & Rich Notes**: Toggle warmup sets (`W`) and tag sets with quick notes via the note dialog (`"Drop set"`, `"To failure"`, `"PR!"`, `"Warmup"`, `"Slow tempo"`, `"Assisted"`, or custom text).
- **Auto Rest Timer & Beep Alert**: Configurable countdown timer with synthesized 3-pulse audio alert tone (1000Hz / 1400Hz PCM WAV), vibration toggle, quick add buttons (`+15s`, `+30s`), and presets (15s, 30s, 45s, 60s, 90s, 2m, 3m, 5m).
- **Drag-and-Drop Set Reordering**: Reorder sets within an exercise on the fly using intuitive drag handles (`⠿`).
- **🛡️ Accidental Deletion Protection & Instant Undo**: Deep 65% swipe resistance prevents accidental set deletion while scrolling vertically, paired with tactile haptic feedback and a 4-second floating SnackBar with instant 1-tap **UNDO** restoration.
- **📊 Unified Workout Progression & Comparison**: Structured 4-column summary table on each exercise card comparing **Volume**, **Max Weight**, and **Max Vol/Set** against **Previous** (with delta badge) and **6-Month Max** (with relative age stamps like `Today`, `Yesterday`, `3d ago`, `2w ago`, `3mo ago`), turning green strictly when previous or 6-month benchmarks are exceeded.
- **🔢 Live Total Reps Counter**: Real-time counter badge (`Total Reps: N`) in the summary container header counting all planned and completed reps to gauge training volume across strength and hypertrophy regimes.

### 🔁 Progressive Overload (Repeat Past Workouts)
- **1-Tap Repeat**: Start new workout sessions directly from past workouts on the Home feed, History screen, or Workout Detail readout.
- **Smart Carryover**: Automatically pre-fills previous exercises, target weights, reps, and machine seat/pin settings with uncompleted checkmarks for progressive overload benchmarking.
- **Mid-Workout Exercise Swap Carryover & Record Presets**: Adding or swapping an exercise during an active workout automatically pulls in all historical sets, weights, reps, warmup flags, and notes from the last time that exercise was performed, and lets you switch in 1 tap between **Last**, **Volume**, **Max Weight**, and **Max Vol/Set** record-breaking presets.
- **Safe Navigation**: Guarded navigation helper alerts the user before overwriting an active workout session.

### 📊 Interactive Progression & Analytics
- **3-Tab Exercise Inspection Graphs**: Dedicated tabs when inspecting any exercise in the library or history:
  1. **Highest Weight**: Tracks maximum weight lifted per workout session regardless of reps.
  2. **Workout Volume**: Tracks total session load `sum(weight * reps)` over time.
  3. **Highest Volume per Set**: Tracks single-set work capacity `max(weight * reps)` per workout.
- **Visual Progression Charts**: Interactive graphs powered by `fl_chart` with customized tooltips, min/max Y axis bounds, and matching gradient fills.
- **Progressive Overload Comparison**: Detailed session log cards comparing each performance against the previous session with color-coded deltas (e.g., `+2.5 kg (+3.2%)`, `+2 reps`, 1RM delta).
- **Workout Focus Classification**: Categorize sessions by **Full Body**, **Upper Body**, **Leg day**, or **Skill** with color-coded badges and GitHub-style calendar heatmaps.
- **Workout History PB Breakdown**: See how many and which Personal Bests (Max Weight, Volume, Max Vol/Set) were broken in each historical workout.
- **Next Targets (Longest Unbroken Records) & Exercise Pausing**: View exercises sorted by which record has remained unbroken the longest, and pause/unpause exercises you aren't currently progressing on.

### ✏️ Past Workout Editing & Duration Adjustment
- **Comprehensive Editor**: Edit past workout sessions at any time with modular `WorkoutSetEditor`.
- **Full Control**: Adjust workout title, date, start time, and **workout duration** (interactive hours and minutes picker via `WorkoutDurationDialog`).
- **Set & Exercise Management**: Add missed sets, delete erroneous sets, adjust weights/reps, reorder sets via drag-and-drop, or add/remove exercises.

### ⚙️ Machine Settings & Exercise Library
- **Pin & Seat Settings**: Store equipment settings (pin numbers, bench angles, seat heights, cable notches) directly on each exercise.
- **Categorized Exercise Catalog**: Filter by muscle group (Chest, Back, Legs, Shoulders, Arms, Core, Cardio).
- **Custom Exercise Creation**: Add custom exercises with category chips or delete unwanted exercises with confirmation safety dialogs.

### ☁️ Backup, Sync, Privacy & Versioning
- **100% Offline-First**: All data is stored locally on the device in SQLite. No account registration or external server dependencies.
- **Google Drive Sync & JSON Export**: One-tap backup and restore directly via native share sheet or file picker (`YYYY-MM-DD_HH-mm-ss_gym_book_backup.json`), serialized and validated by `BackupSerializer`.
- **Data Integrity Validation**: Rigorous schema validation protects against corrupted or incompatible backup files before restoring.
- **5-Day Backup Reminder**: Automated reminder system alerting the user when $\ge 5$ days have passed since the last backup (or if workouts exist with no backups), featuring a dismissible Home banner with 24-hour snooze and a navigation bar indicator badge.
- **Semantic Versioning Display**: App version is prominently displayed in the Cloud & Sync AppBar header badge and footer, synchronized with `pubspec.yaml`.

### 📝 Markdown Note Export
- **Clipboard Export**: Copy any completed workout session formatted in clean GitHub Markdown with 1 tap, ready to paste into Obsidian, Notion, Bear, Apple Notes, or text files.

---

## 📱 Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev/) (Material 3 with custom AMOLED true-black theme)
- **Language**: [Dart](https://dart.dev/)
- **Local Database**: [SQLite](https://pub.dev/packages/sqflite) (`sqflite` with foreign keys, indexes, and transactions)
- **State Management**: [Provider](https://pub.dev/packages/provider)
- **Data Visualization**: [fl_chart](https://pub.dev/packages/fl_chart)
- **File Sharing & Cloud Sync**: `share_plus` and `file_picker`
- **Sensory Feedback**: `audioplayers` for synthesized audio alerts and native system haptics
- **Testing**: Fast, comprehensive unit and widget test suite (`test/widget_test.dart` and `test/e2e_core_user_paths_test.dart`)

---

## 📁 Project Structure

```
lib/
├── constants/
│   └── app_version.dart           # Centralized Semantic Versioning (Major.Minor.Patch)
├── database/
│   └── db_helper.dart             # SQLite schema, migrations, CRUD, and transactions
├── domain/
│   └── progression_calculator.dart# Pure math calculations for 1RM and session progression
├── models/
│   ├── exercise.dart              # Exercise data model with category & machine settings
│   ├── exercise_progress.dart     # Domain progress analytics, 1RM, volume & deltas
│   ├── workout.dart               # Workout session model with volume, duration & focus
│   └── workout_set.dart           # Set model (weight, reps, order, warmup, note, status)
├── screens/
│   ├── active_workout_screen.dart # Live workout tracking and floating dock
│   ├── exercise_list_screen.dart  # Filterable exercise library & machine settings
│   ├── home_screen.dart           # Dashboard with backup banner & recent workouts
│   ├── sync_backup_screen.dart    # Cloud sync, timer sound toggle, reset & version display
│   ├── workout_detail_screen.dart # Readout of completed workout with Markdown copy
│   ├── workout_edit_screen.dart   # Past workout editor with duration picker
│   └── workout_history_screen.dart# Chronological workout history and progression tabs
├── services/
│   ├── backup_serializer.dart     # Pure serialization & validation for backups
│   ├── drive_sync_service.dart    # JSON database export/import via Share Sheet
│   ├── rest_timer_service.dart    # Decoupled countdown timer state machine
│   ├── sound_service.dart         # Synthesized PCM audio tone generator
│   └── workout_provider.dart      # Global reactive state provider
├── theme/
│   └── app_theme.dart             # Dark AMOLED color palette, focus colors & typography
├── utils/
│   └── workout_navigation_helper.dart # Safe repeat workout navigation guard
└── widgets/
    ├── active_workout_dock.dart       # Persistent floating dock during active sessions
    ├── exercise_card_widget.dart      # Live workout exercise card with Read-Only lock mode
    ├── exercise_progress_tab.dart     # Modular progression graphs and session history
    ├── numeric_stepper_field.dart     # Weight & Reps stepper controls with enabled flag
    ├── rest_timer_widget.dart         # Live rest timer countdown banner with quick adds
    ├── set_note_dialog.dart           # Set notes dialog with quick chips
    ├── workout_calendar_widget.dart   # Minimalist calendar grid with workout focus colors
    ├── workout_duration_dialog.dart   # Dedicated hour/minute duration editor
    ├── workout_focus_selector.dart    # Focus category selector (Legs, Upper, Full, Skill)
    ├── workout_history_card.dart      # Modular past workout display card
    └── workout_set_editor.dart        # Reorderable set editor for past workouts
```
