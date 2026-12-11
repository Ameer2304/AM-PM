# Development Guide

- **Version:** `1.20.1` (`1.20.1+31`)
- **Last updated:** 2026-12-12

## 1. Required Tool Versions

Verified working toolchain for this repository:

| Tool | Version in Use | Notes |
|---|---|---|
| **Flutter SDK** | `3.50.1` (`stable` channel) | Bundles Dart `3.14.0` (`pubspec.yaml` constraint: `>=3.5.0 <4.0.0`); pinned in `.github/workflows/ci.yml`. |
| **JDK** | OpenJDK **17** (`Temurin 17.0.21.1+2`) | Required by `android/app/build.gradle` (`JavaVersion.VERSION_17`) and Gradle. |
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

# Static analysis (expect 0 errors, 0 warnings, 0 infos)
flutter analyze

# Unit & widget tests (see docs/TEST_REPORT.md for current file & test counts)
flutter test

# Run on connected Android device or emulator
flutter run

# Build debug APK (does not require android/key.properties)
flutter build apk --debug

# Build, verify, and copy signed release APKs (requires android/key.properties & build-tools; checks kAppVersion, whats_new.dart & docs headers; see docs/RELEASE.md)
powershell -ExecutionPolicy Bypass -File tool\release.ps1
```

GitHub Actions CI (`.github/workflows/ci.yml`) runs `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug` on pushes and pull requests using Flutter `3.50.1`.

Test suites mirror `lib/` under `test/cores/` and `test/features/` — see [TEST_REPORT.md](TEST_REPORT.md) for the complete file-by-file breakdown and total test count.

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
6. **`material_ui` barrel export (`lib/cores/cores.dart`):**
   `lib/cores/cores.dart` exports `package:material_ui/material_ui.dart` (`material_ui: ^1.13.0`), so `flutter analyze` exits `0` with `0` issues (enforced by CI and `tool/release.ps1`).
7. **Testing home screen widgets, Quick Settings tile & local bridge plugin (`packages/am_pm_widget_bridge`):**
   `packages/am_pm_widget_bridge` is a local Android path plugin (no pub.dev dependencies or new permissions) registered via `GeneratedPluginRegistrant` so widget refreshes work from both the UI engine and headless notification/widget engines. Add **AM/PM Routine**, **AM/PM Streak**, and **AM/PM Expiring soon** from the launcher Widgets picker after opening the app once, tap **Done** on the Routine widget or on a routine notification both live and after `adb shell am kill com.example.am_pm`, and verify the widgets update immediately and Today reflects the checked slot on reopen (on Android 15+, `am force-stop` cancels existing `PendingIntent`s until the first widget tap re-binds them). Also verify the Quick Settings tile (`RoutineTileService`) and app-icon long-press shortcuts (`shortcuts.xml`) manually on device.
8. **Always call `RoutinePlanner`, never `RoutineEngine` directly:**
   Every production caller in `lib/` must invoke `RoutinePlanner.generate` or `RoutinePlanner.buildPmSteps` (`lib/features/routine/domain/routine_planner.dart`) rather than calling `RoutineEngine.generate` or `RoutineEngine.buildPmSteps` directly so Face-zone filtering, weekday pinning, step-order locks, and optional retinol buffering stay consistent across UI, widgets, reminders, previews, and share text. `test/features/routine/domain/routine_planner_guard_test.dart` scans `lib/` and fails `flutter test` if any file outside `routine_planner.dart` (and `routine_engine.dart`) violates this rule.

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
