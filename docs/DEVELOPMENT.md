# Development Guide

## 1. Required Tool Versions

Verified working toolchain for this repository:

| Tool | Version in Use | Notes |
|---|---|---|
| **Flutter SDK** | `3.50.1` (`stable` channel) | Bundles Dart `3.14.0` (`pubspec.yaml` constraint: `>=3.5.0 <4.0.0`); as last verified 2026-12-01. |
| **JDK** | OpenJDK **17** (`Temurin 17.0.21.1+2`) | Required by `android/app/build.gradle` (`JavaVersion.VERSION_17`) and Gradle; as last verified 2026-12-01. |
| **Android Gradle Plugin** | `9.3.1` | Configured in `android/settings.gradle` with built-in Kotlin & new DSL. |
| **Gradle Wrapper** | `9.5.0` | Configured in `android/gradle/wrapper/gradle-wrapper.properties`. |
| **Android SDK** | Platform Tools + Build Tools `36.1.0` | `compileSdk`, `minSdk`, `targetSdk`, and `ndkVersion` come from Flutter's Gradle plugin. |
| **Core Library Desugaring** | `com.android.tools:desugar_jdk_libs:2.1.4` | Required by `flutter_local_notifications` `^17.2.4`. |

## 2. Emulator Setup

List configured Android Virtual Devices (AVDs) and launch the emulator from PowerShell:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -list-avds
& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd Pixel_10_Pro_XL -no-audio
```

Wait until the device reports `device` status:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
```

## 3. Common Commands

```powershell
# Install dependencies
flutter pub get

# Static analysis (expect 0 errors, 0 warnings, 1 known material_ui info)
flutter analyze

# Unit & widget tests (24 test files under test/, listed below)
flutter test

# Run on connected Android device or emulator
flutter run

# Build debug APK (does not require android/key.properties)
flutter build apk --debug

# Build, verify, and copy signed release APKs (requires android/key.properties & build-tools; checks kAppVersion & whats_new.dart; see docs/RELEASE.md)
powershell -ExecutionPolicy Bypass -File tool\release.ps1
```

Test files under `test/` (24 files):

- `test/cores/utils/notification_service_test.dart` — Notification tap payload routing, `09:00` expiry fire-time calculation, and expiry lead-time validation boundaries.
- `test/cores/utils/safe_storage_test.dart` — Storage write failure rollback across notifiers, `am_pm_corrupt_*` preservation, and safe product ID generation.
- `test/features/about/about_test.dart` — Verifies shared `kAppVersion` (`lib/cores/constants/app_version.dart`) equals `pubspec.yaml` and `whats_new.dart` has bullets for that version.
- `test/features/backup/data/backup_service_test.dart` — Atomic backup restore rollback on mid-restore write failure (including `bufferRetinol` and product `note`) and post-write refresh ordering.
- `test/features/backup/domain/backup_codec_test.dart` — `schemaVersion: 1` backup JSON encode/decode, invalid/corrupt rejection, legacy compatibility (without `routineConfig`/`bufferRetinol`/`note`/`dayOverrides`/`irritationMode`), and product ID/note validation.
- `test/features/daily_log/domain/history_calendar_test.dart` — Monday-first History calendar grid generation, day status precedence, future days, and monthly stats.
- `test/features/daily_log/domain/history_csv_formatter_test.dart` — CSV export formatting, BOM/newline checks, and status parity with `HistoryCalendarBuilder`.
- `test/features/daily_log/domain/streak_calculator_test.dart` — Date-key parsing/formatting, `milestoneFor` thresholds, current streak, longest streak, and paused-day skipping.
- `test/features/daily_log/presentation/text_scaling_overflow_test.dart` — Widget layout overflow checks at `TextScaler.linear(2.0)` on Today (including streak milestones and 80-char step notes in light/dark) + Adjust sheet, History + Day sheet, Settings (experience presets + retinol buffer switch) + Irritation Mode sheet, `AddProductBottomSheet` (PAO chips + 80-char note counter/cap), Shelf Actives overview, Routine (date preview + 80-char step notes in light/dark), and `AboutView`.
- `test/features/reminders/domain/notification_action_coordinator_test.dart` — Notification action ack-first handoff, 5 s timeout fallback, `actionId` deduplication, already-done skip, and serialized FIFO UI queue.
- `test/features/reminders/domain/reminder_message_builder_test.dart` — Routine reminder IDs (`2147483002..2147483015`), message formatting, and next-fire calculations with pause floors.
- `test/features/reminders/domain/routine_notification_actions_test.dart` — Action/payload/snooze ID parsing, `+15 min` snooze scheduling guards, and snooze cancellation on completion.
- `test/features/routine/domain/day_override_test.dart` — Single-day skip active, skip routine, night swaps (Rest/Retinol/AHA/Mask), layering/conflict guards, 60-day pruning, and reminder/widget/streak integration.
- `test/features/routine/domain/irritation_mode_test.dart` — Irritation mode duration/phase calculation, strong-active removal, 7-day gentle restart 1st-kept cap, JSON validation, and bounded (`2147483200..2147483273`) alarm scheduling.
- `test/features/routine/domain/retinol_buffer_test.dart` — Pure `applyRetinolBuffer` and `RoutinePlanner` parity across Routine, Today, swaps, date preview, widget, reminders, and weekly share text.
- `test/features/routine/domain/routine_config_test.dart` — Weekly active/mask frequency limits (`0..3` retinol/AHA, dynamic mask ceiling), `experienceLevelFor` presets, `bufferRetinol` JSON parsing, and `1.3.0` storage clamping.
- `test/features/routine/domain/routine_date_preview_test.dart` — Future-date preview (`today..today+60`), expiry filtering/notes, Irritation Mode/gentle restart, and today-only override parity.
- `test/features/routine/domain/routine_engine_test.dart` — Layering order, strong-active separation/rotation, masks, warnings, and 288-combination config regression matrix.
- `test/features/routine/domain/routine_planner_guard_test.dart` — Architecture guard scanning `lib/` to fail if `RoutineEngine.generate` or `RoutineEngine.buildPmSteps` is referenced outside `routine_planner.dart` and `routine_engine.dart`.
- `test/features/routine/domain/weekly_plan_formatter_test.dart` — Plain-text weekly plan formatting (Monday-first order, night labels, ordered steps, warnings under `Notes`, long names, empty shelf).
- `test/features/track_product/domain/actives_overview_test.dart` — Shelf active counts, expired product exclusion, duplicate notices, and weekly exposure counts from `RoutinePlan`.
- `test/features/track_product/domain/pao_date_test.dart` — Month-end clamping, leap-year handling, and `3M`–`36M` PAO calculations.
- `test/features/track_product/domain/product_note_test.dart` — `SkinCareProduct.note` JSON normalization/validation (`<= 80` chars, trim, reject >80/non-string) and confirmation that notes never alter plan order, counts, widget text, or reminder text.
- `test/features/widget/domain/widget_summary_test.dart` — Widget `15:00` slot switching, step previews, snapshot JSON round-trip, and one-tap `markSlotDone`.

## 4. Common Problems Seen in This Repo

1. **Hardcoded JDK path in `android/gradle.properties`:**
   Earlier commits set `org.gradle.java.home=C:/src/jdk-17`, which fails on machines with a different JDK install path. That line was removed in commit `14c8ead`; configure `JAVA_HOME` (or Android Studio's embedded JDK 17) in your environment instead.
2. **Multiple `adb` binaries / `adb` not on `PATH` on Windows:**
   If `adb` is missing from `PATH` or another SDK ships an older `adb` version (causing ADB server version mismatches), invoke the Android SDK binary explicitly:
   ```powershell
   $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
   & $adb devices
   ```
3. **AGP 9.x & Gradle 9.5.0 Kotlin plugin warnings:**
   `android/gradle.properties` uses `android.builtInKotlin=true` and `android.newDsl=true`, and `android/app/build.gradle` intentionally omits the legacy `id "kotlin-android"` plugin and `kotlinOptions` block. Re-adding them reintroduces AGP 9 deprecation warnings.
4. **Testing local notifications with `adb`:**
   Running `adb shell am force-stop com.example.am_pm` tells Android to cancel all `AlarmManager` alarms for the package. To test cold-start notifications while keeping scheduled alarms intact, return to the Home screen and kill the process instead:
   ```powershell
   & $adb shell input keyevent KEYCODE_HOME
   & $adb shell am kill com.example.am_pm
   ```
   Inspect scheduled alarms at any time with:
   ```powershell
   & $adb shell dumpsys alarm | Select-String -Pattern "com.example.am_pm" -Context 0,3
   ```
5. **`flutter_local_notifications` 17.2.4 weekly repeat + pause quirk:**
   Passing `DateTimeComponents.dayOfWeekAndTime` on Android anchors the alarm to the current week and ignores a future pause date. Since `1.1.1`, `RoutineReminderService` passes `repeatWeekly: true` and `delayFirstFire: scheduledDate != normalDate`; when `delayFirstFire` is `true` on Android, `LocalNotificationService._scheduleDelayedWeeklyAndroid` schedules via the plugin's Android `MethodChannel` with `scheduledNotificationRepeatFrequency: 1` (`Weekly`) so alarms wait until on or after `pausedUntil` and resume weekly automatically without opening the app.
6. **Single `flutter analyze` info notice (`material_ui`):**
   Flutter 3.47+ flags `export 'package:flutter/material.dart';` in `lib/cores/cores.dart:3:1` as deprecated in favor of `package:material_ui/material_ui.dart`. That package is not bundled in the Flutter SDK, so this single `info` is intentionally left alone until `material_ui` ships or is adopted.
7. **Testing the home screen widget & local bridge plugin (`packages/am_pm_widget_bridge`):**
   `packages/am_pm_widget_bridge` is a local Android path plugin (no pub.dev dependencies or new permissions) registered via `GeneratedPluginRegistrant` so widget refreshes work from both the UI engine and headless notification/widget engines. Add **AM/PM Routine** from the launcher Widgets picker after opening the app once, tap **Done** on the widget or on a routine notification both live and after `adb shell am kill com.example.am_pm`, and verify the widget updates immediately and Today reflects the checked slot on reopen (on Android 15+, `am force-stop` cancels existing `PendingIntent`s until the first widget tap re-binds them).
8. **Always call `RoutinePlanner`, never `RoutineEngine` directly:**
   Every production caller in `lib/` must invoke `RoutinePlanner.generate` or `RoutinePlanner.buildPmSteps` (`lib/features/routine/domain/routine_planner.dart`) rather than calling `RoutineEngine.generate` or `RoutineEngine.buildPmSteps` directly so optional retinol buffering stays consistent across UI, widget, reminders, previews, and share text. `test/features/routine/domain/routine_planner_guard_test.dart` scans `lib/` and fails `flutter test` if any file outside `routine_planner.dart` (and `routine_engine.dart`) violates this rule.

## 5. Commit Style

This repository uses short, lowercase, imperative commit messages—one focused change per commit—with an optional scope prefix when targeting a single area:

- `remove skincare_goals`
- `shelf: product type, use time, actives, edit`
- `settings: theme`
- `fix root route for notification tap`
- `organize project files`
- `docs: project documentation`

## 6. Project Board

Track planned work, decisions, and releases in [BOARD.md](../BOARD.md) — update the board after each finished feature.
