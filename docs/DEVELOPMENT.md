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

# Unit tests (routine engine, streak calculator, reminder messages/scheduling, backup_codec_test.dart)
flutter test

# Run on connected Android device or emulator
flutter run

# Build debug APK
flutter build apk --debug

# Build signed split-per-ABI release APKs (see docs/RELEASE.md)
flutter build apk --release --split-per-abi
```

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
   Passing `DateTimeComponents.dayOfWeekAndTime` on Android anchors the alarm to the current week and ignores a future pause date. `RoutineReminderService` passes `repeatWeekly: scheduledDate == normalDate` so paused alarms fire only on/after `pausedUntil`.
6. **Single `flutter analyze` info notice (`material_ui`):**
   Flutter 3.47+ flags `export 'package:flutter/material.dart';` in `lib/cores/cores.dart:3:1` as deprecated in favor of `package:material_ui/material_ui.dart`. That package is not bundled in the Flutter SDK, so this single `info` is intentionally left alone until `material_ui` ships or is adopted.
7. **Testing the home screen widget:**
   Add **AM/PM Routine** from the launcher Widgets picker after opening the app once, tap **Done** both live and after `adb shell am kill com.example.am_pm`, and reopen Today to confirm the slot and streak updated (on Android 15+, `am force-stop` cancels existing `PendingIntent`s until the first widget tap re-binds them).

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
