# GymBook 🏋️‍♂️

A fast, privacy-focused, offline-first gym workout logger built with Flutter. Designed with a clean AMOLED true-black interface for seamless tracking at the gym, progressive overload progression, and automated Google Drive backup without third-party subscriptions or cloud lock-in.

---

## ✨ Features

### ⏱️ Live Workout Tracking
- **Minimalist & Fast**: Minimal taps required during training.
- **Micro-Steppers**: Quick stepper buttons (`+2.5` / `-2.5` kg, `+1` / `-1` rep) for rapid weight adjustments.
- **Warmup & Notes**: Toggle warmup sets (`W`) and tag sets with quick notes (`"drop set"`, `"to failure"`, `"PR!"`, `"slow tempo"`, or custom text).
- **Auto Rest Timer**: Configurable countdown timer with audio feedback and customizable durations (30s to 5min).
- **Drag-and-Drop Set Reordering**: Reorder sets within an exercise on the fly using intuitive drag handles (`⠿`).

### 🔁 Progressive Overload (Repeat Past Workouts)
- **1-Tap Repeat**: Start new workout sessions directly from past workouts (Home screen, History, or Workout Detail).
- **Smart Carryover**: Automatically pre-fills previous exercises, weights, reps, and machine seat/pin settings with unchecked checkboxes for progressive overload benchmarking.

### ✏️ Past Workout Editing
- **Comprehensive Editor**: Edit past workout sessions at any time.
- **Full Control**: Adjust workout title, date, and start/end times with interactive date and time pickers.
- **Set & Exercise Management**: Add missed sets, delete erroneous sets, adjust weights/reps, reorder sets via drag-and-drop, or add/remove exercises.

### ⚙️ Machine Settings & Exercise Library
- **Pin & Seat Settings**: Store equipment settings (pin numbers, bench angles, seat heights, cable notches) directly on each exercise.
- **Custom Exercise Management**: Create custom exercises with category classification or delete unwanted exercises with confirmation safety dialogs.

### ☁️ Backup, Sync & Privacy
- **Offline First**: All data is stored locally on the device in SQLite. No account registration or external server dependencies.
- **Google Drive Sync**: One-tap backup and restore directly to your personal Google Drive (`appDataFolder` or Drive root).
- **Chronological Sorting**: Backups are prefixed with standard ISO-8601 timestamps (`YYYY-MM-DD_HH-mm-ss_gym_book_backup.json`) for chronological sorting.
- **Local JSON Export / Import**: Easily export or import full database backups as standalone JSON files.

### 📝 Markdown Note Export
- **Clipboard Export**: Copy any completed workout session formatted in clean GitHub Markdown with 1 tap, ready to paste into Obsidian, Notion, Bear, Apple Notes, or text files.

---

## 📱 Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev/) (Material 3 with custom AMOLED true-black theme)
- **Language**: [Dart](https://dart.dev/)
- **Local Database**: [SQLite](https://pub.dev/packages/sqflite) (`sqflite` with foreign keys and transactions)
- **State Management**: [Provider](https://pub.dev/packages/provider)
- **Cloud Storage**: Google Drive API v3 (`googleapis`, `google_sign_in`)
- **Sensory Feedback**: `audioplayers` for timer alerts and system haptics

---

## 📁 Project Structure

```
lib/
├── database/
│   └── db_helper.dart             # SQLite schema, migrations, CRUD, and transactions
├── models/
│   ├── exercise.dart              # Exercise data model with category & machine settings
│   ├── workout.dart               # Workout session model with volume & duration metrics
│   └── workout_set.dart           # Set model (weight, reps, order, warmup, note, status)
├── screens/
│   ├── active_workout_screen.dart # Live workout tracking and rest timer
│   ├── exercise_detail_screen.dart# Exercise history and settings management
│   ├── exercise_list_screen.dart  # Filterable exercise library
│   ├── history_screen.dart        # Chronological past workout list
│   ├── home_screen.dart           # Dashboard with quick actions & recent workouts
│   ├── settings_screen.dart       # Google Drive sync, units, and timer preferences
│   ├── workout_detail_screen.dart # Readout of past workout with Markdown copy & edit entry
│   └── workout_edit_screen.dart   # Past workout editor with drag-and-drop set reordering
├── services/
│   ├── google_drive_service.dart  # Google Sign-In and Drive v3 backup/restore
│   └── workout_provider.dart      # Global reactive state management
├── theme/
│   └── app_theme.dart             # Dark AMOLED color palette & typography
└── widgets/
    ├── exercise_card_widget.dart  # Reorderable exercise card for active workouts
    └── machine_settings_dialog.dart# Machine pin & seat configuration modal
```

---

## 🛠️ Development & Building

### Prerequisites
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (3.x or newer)
- [Android SDK](https://developer.android.com/studio) (API 34+ recommended)

### Run Static Analysis & Unit Tests
```bash
# Run unit test suite
flutter test

# Run analyzer
flutter analyze
```

### Build Production Release APK
```bash
flutter build apk --release
```
The output APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`

### Install on Device via ADB
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

---

## 📄 License
This project is for personal use and licensed under the MIT License.
