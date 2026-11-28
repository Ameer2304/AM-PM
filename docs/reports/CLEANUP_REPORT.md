# Project Directory Cleanup Report

Date: 2026-11-28

This report documents the directory audit and organization performed without changing app behavior or deleting any file.

## 1. Root & One-Level-Down Audit

Excluding `build/`, `.dart_tool/`, `.git/`, and `android/.gradle/`:

| Path | Category | Action | Reason |
|---|---|---|---|
| `pubspec.yaml` | Flutter tooling (required) | Left in place | Package manifest, dependencies, assets, and version (`1.0.1+2`). |
| `pubspec.lock` | Flutter tooling (required) | Left in place | Locked dependency versions for reproducible builds. |
| `analysis_options.yaml` | Dart/Flutter tooling (required) | Left in place | Static analyzer lint rules (`flutter_lints`). |
| `.gitignore` | Git configuration (required) | Updated | Added `android/.kotlin/`, `.gemini/`, `.antigravity/`, and `_to_review/`. |
| `.metadata` | Flutter tooling (required) | Left in place | Flutter project metadata (Android-only). |
| `README.md` | Documentation | Left in place | Root repository overview. |
| `ANALYSIS_REPORT.md` | Historical report | Moved to `docs/reports/ANALYSIS_REPORT.md` | Historical pre-cleanup audit report belongs in `docs/reports/`. |
| `docs/` | Documentation | Left in place | Holds `docs/RELEASE.md`, `docs/reports/`, and project documentation. |
| `android/` | Android/Gradle tooling (required) | Left in place | Android host project (`app/`, `gradle/`, `.kotlin/`, `gradlew`, `gradlew.bat`, `.gitignore`, `build.gradle`, `settings.gradle`, `gradle.properties`, git-ignored `local.properties` and `key.properties`). |
| `lib/` | Flutter source (required) | Left in place | Application source (`main.dart`, `app/`, `cores/`, `features/`). No files were misplaced. |
| `test/` | Flutter tests (required) | Reorganized internally | Reorganized to mirror `lib/features/<feature>/domain/`. |
| `assets/` | Flutter assets (required) | Left in place | App SVGs (`assets/svgs/`) and fonts (`assets/fonts/Poppins/`). |
| `dist/` | Generated local artifact | Left in place (git-ignored) | Holds locally built signed APKs (`AM-PM-1.0.0.apk`, `AM-PM-1.0.1-arm64.apk`, `AM-PM-1.0.1-x86_64.apk`). |
| `.idea/` | Local IDE folder | Left in place (git-ignored) | Android Studio / IntelliJ workspace files. |
| `.vscode/` | Local editor folder | Left in place | Contains `settings.json` with a generic Java/Gradle setting (`java.configuration.updateBuildConfiguration`); no machine-specific paths. |
| `.flutter-plugins-dependencies` | Generated Flutter file | Left in place (git-ignored) | Auto-generated plugin dependency metadata. |

No helper scripts were found at the project root, so no `scripts/` directory was created.

## 2. Files Moved (`git mv`)

| From | To | Reason |
|---|---|---|
| `ANALYSIS_REPORT.md` | `docs/reports/ANALYSIS_REPORT.md` | Group historical audit reports under `docs/reports/`. |
| `test/routine_engine_test.dart` | `test/features/routine/domain/routine_engine_test.dart` | Mirror `lib/features/routine/domain/routine_engine.dart`. |
| `test/streak_calculator_test.dart` | `test/features/daily_log/domain/streak_calculator_test.dart` | Mirror `lib/features/daily_log/domain/streak_calculator.dart`. |
| `test/reminder_message_builder_test.dart` | `test/features/reminders/domain/reminder_message_builder_test.dart` | Mirror `lib/features/reminders/domain/reminder_message_builder.dart`. |

All moved test files use `package:am_pm/...` imports, so no import paths needed adjustment.

## 3. Left Alone Inside `lib/`

Every file inside `lib/` already follows the feature-first structure (`lib/app/`, `lib/cores/{constants,navigator,shared,utils}/`, `lib/features/{daily_log,nav_bar,reminders,routine,track_product}/`), so no `lib/` files were moved.

## 4. Assets Audit

| Asset | Referenced in `pubspec.yaml`? | Used in Dart code? | Notes |
|---|---|---|---|
| `assets/svgs/log.svg` | Yes (`assets/svgs/`) | Yes (`Assets.log` in `nav_bar_view.dart`) | Active Today tab icon. |
| `assets/svgs/flower.svg` | Yes (`assets/svgs/`) | Yes (`Assets.flower` in `nav_bar_view.dart`) | Active Shelf tab icon. |
| `assets/fonts/Poppins/Poppins-Regular.ttf` (400) | Yes | Yes (`w400` / default) | Active. |
| `assets/fonts/Poppins/Poppins-Medium.ttf` (500) | Yes | Yes (`w500`) | Active. |
| `assets/fonts/Poppins/Poppins-SemiBold.ttf` (600) | Yes | Yes (`w600`) | Active. |
| `assets/fonts/Poppins/Poppins-Bold.ttf` (700) | Yes | Yes (`FontWeight.bold`) | Active. |
| `assets/fonts/Poppins/Poppins-Thin.ttf` (100) | Yes | No | Declared in `pubspec.yaml` (`Poppins` family), but no widget currently requests `w100`. Kept (not deleted). |
| `assets/fonts/Poppins/Poppins-ExtraLight.ttf` (200) | Yes | No | Declared in `pubspec.yaml`, but no widget currently requests `w200`. Kept (not deleted). |
| `assets/fonts/Poppins/Poppins-Light.ttf` (300) | Yes | No | Declared in `pubspec.yaml`, but no widget currently requests `w300`. Kept (not deleted). |
| `assets/fonts/Poppins/Poppins-ExtraBold.ttf` (800) | Yes | No | Declared in `pubspec.yaml`, but no widget currently requests `w800`. Kept (not deleted). |
| `assets/fonts/Poppins/Poppins-Black.ttf` (900) | Yes | No | Declared in `pubspec.yaml`, but no widget currently requests `w900`. Kept (not deleted). |

No completely unreferenced asset files exist outside `pubspec.yaml`. The 5 unused Poppins font weight files are listed above for optional future APK size trimming.

## 5. `_to_review/`

None — every file and directory in the repository was classified with confidence, so no files were moved to `_to_review/`.
