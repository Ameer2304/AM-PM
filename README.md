# AM/PM

AM/PM is an offline, Android-only personal skincare routine app. Add the products on your shelf once, and AM/PM automatically generates a weekly morning and night routine that respects layering order and separates strong actives (retinol and AHA), gives you a daily checklist with a streak counter, and sends local Morning/Night and product-expiry reminders—with no account, server, or internet connection required.

## Features

- **Product Shelf:** Track products with category (`Cleanser`, `Toner`, `Serum`, `Treatment`, `Moisturizer`, `Sunscreen`, `Mask`), preferred use time (`AM`, `PM`, `Both`), active ingredients (`Retinol`, `Niacinamide`, `Alpha arbutin`, `Centella`, `AHA`), optional active concentration label (up to 20 characters, display-only), optional short step notes (up to 80 characters, shown under the product name on Routine and Today without cluttering widgets or notifications), optional 0–10 minute wait times for in-app step timers on Today, optional 1–5 product ratings, a display-only **Testing** tag, optional lifecycle status (`Active`, `Finished`, `Paused`) with Shelf filter chips, optional purchase price (with customizable **Currency label** in Settings, default `RM`) and purchase date, an informational **Ingredients to avoid** list and searchable offline **Ingredient guide** (with personal notes) in Settings, optional opened/expiry dates with UI-only PAO quick-fill chips (`3M`–`36M` from the opened date; chip choice is not persisted), search, sort (`Newest`, `Name A-Z`, `Type`, `Expiry soonest`), a collapsible **Actives overview** (ingredient counts, duplicate-active notices, and weekly exposure summary), and **Expires soon** / **Expired** badges.
- **Automatic Weekly Routine & Frequency Controls:** Deterministic Monday–Sunday AM/PM plan that enforces layering order, keeps sunscreen AM-only, separates retinol and AHA onto different nights, schedules mask nights on rest days, lets you preview any date up to 60 days ahead without changing your live schedule, lets you pick derived experience level presets (`Beginner` 1/1/1, `Intermediate` 2/1/1, `Advanced` 3/2/1, or `Custom`), adjust weekly retinol/AHA/mask nights, or enable optional **Buffer retinol with moisturizer** or **Minimal mode** in Settings (with a live plan preview, Reset to defaults, and an **About** screen with What's New and a privacy summary), lets you share the planned Monday–Sunday schedule as plain text from the Routine tab, and flags shelf issues (such as missing sunscreen or expired products).
- **Today Checklist, Step Timers, Skin Check-in, Minimal Mode, Single-Day Overrides, Irritation Mode, Streak & History:** Daily morning and night checklists with per-card progress counters (`2/5`), optional in-app step wait timers (`Start timer`, `mm:ss` countdown, `Cancel`, one-shot finish vibration), optional multi-select daily skin check-in tags (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`, hidden in Minimal mode), optional **Minimal mode** (shows only the current slot with a big **Done** button), single-day overrides (**Skip tonight's/today's active**, **Skip this routine** with optional skip reason tags, or **Swap tonight** with one-tap **Undo**, without editing your weekly plan), temporary **Irritation mode** (pauses strong actives for 3–14 days with an optional 7-day gentle restart), automatic midnight refresh, consecutive-day streak counter with calm 7/30/100-day milestone labels, and a History calendar screen (opened from Today's header) with current/best streak, monthly completion and neutral skip counts, color-blind-safe status shapes (`Done`, `Partial`, `Missed`, `Paused`), read-only day detail sheets (including skip reasons and skin check-ins), a collapsible **Monthly report** (AM/PM logged days, Mon–Sun breakdown, most/least used products, upcoming 30-day expiries), and CSV history export (`date,morning,night,status`).
- **Home Screen Widget:** Resizable Android home screen widget (min 2×1) showing Morning before 15:00 and Night from 15:00 with step count, first 3 steps, light/dark theme sync, one-tap **Done** check-off (including when the app is closed), and tap-to-open Today.
- **Daily Morning & Night Reminders:** Local weekday notifications showing that day's exact product order and night label, with **Done** and **Snooze 15 min** notification actions that work without opening the app, a Settings shortcut to Android's **Notification sound and vibration** channel settings, and tap-to-open Today (or Shelf for expiry reminders), even from a cold start.
- **Pause Reminders:** Pause routine notifications for 1, 3, 7, or 14 days (with instant Resume) without breaking your streak.
- **Accessibility & Themes:** Persisted `System`, `Light`, and `Dark` theme selection in Settings (matching the adaptive launcher icon and light/dark native splash screen), Android system text scaling support, and TalkBack tooltips on icon-only controls.
- **Offline Backup, Restore & CSV Export:** Export all shelf products, daily checklist history, single-day overrides, irritation mode window, routine frequency settings, reminder settings, pause dates, ingredient avoid list, and theme preference to a JSON file (or export daily log dates and status as an unencrypted CSV from Settings or History) via the Android share sheet, and restore from any validated JSON backup file without storage permissions or network access.

## Screenshots

| Screen | Light | Dark |
| :--- | :---: | :---: |
| **Today** | ![Today (Light)](docs/screenshots/today-light.png) | ![Today (Dark)](docs/screenshots/today-dark.png) |
| **History** | ![History (Light)](docs/screenshots/history-light.png) | ![History (Dark)](docs/screenshots/history-dark.png) |
| **Routine** | ![Routine (Light)](docs/screenshots/routine-light.png) | ![Routine (Dark)](docs/screenshots/routine-dark.png) |
| **Shelf** | ![Shelf (Light)](docs/screenshots/shelf-light.png) | ![Shelf (Dark)](docs/screenshots/shelf-dark.png) |
| **Settings** | ![Settings (Light)](docs/screenshots/settings-light.png) | ![Settings (Dark)](docs/screenshots/settings-dark.png) |
| **Home Widget** | ![Widget (Light)](docs/screenshots/widget-light.png) | ![Widget (Dark)](docs/screenshots/widget-dark.png) |

## Quick Start

```powershell
flutter pub get
flutter test
flutter run
```

## Documentation

- [Project Board](BOARD.md) — current status, next up, backlog, done history, decisions log, and release status.
- [Requirements](docs/REQUIREMENTS.md) — scope, functional and non-functional requirements, screens, and code/test traceability.
- [Architecture](docs/ARCHITECTURE.md) — `lib/` layout, Riverpod graph, Hive keys, data models, notification IDs, and startup/tap routing.
- [Routine Rules](docs/ROUTINE_RULES.md) — plain-language specification of `RoutineEngine`, warning decision table, and sample 7-day plan.
- [Data Dictionary](docs/DATA_DICTIONARY.md) — Hive keys, JSON shapes, validation limits, corrupt backups, notification IDs, and widget snapshot schema.
- [Backup Format](docs/BACKUP_FORMAT.md) — offline JSON backup schema (`schemaVersion: 1`), validation rules, and atomic restore ordering.
- [Privacy](docs/PRIVACY.md) — local-only storage, network audit, Android permissions, backup contents, and data deletion.
- [Risks](docs/RISKS.md) — verified technical, platform, and operational risks with mitigations.
- [Test Report](docs/TEST_REPORT.md) — `flutter analyze` / `flutter test` results by file and repeatable manual/emulator verification checklist.
- [Development Guide](docs/DEVELOPMENT.md) — tool versions, emulator setup, commands, common Windows/Gradle issues, and commit style.
- [Release Guide](docs/RELEASE.md) — local keystore signing, split-per-ABI builds, signature verification, and `adb install -r`.
- [Changelog](docs/CHANGELOG.md) — version history built from git log.
- [Cleanup Report](docs/reports/CLEANUP_REPORT.md) & [Initial Analysis Report](docs/reports/ANALYSIS_REPORT.md) — historical project audits.

## Known Limitations

- **On-device storage only:** All shelf items, daily logs, reminder settings, and theme preferences are stored locally in Hive (no automatic cloud sync); export a backup from Settings before uninstalling or switching devices.
- **Android only:** iOS, web, and desktop targets have been removed.
- **Analyzer notice:** `flutter analyze` reports one remaining `info` in `lib/cores/cores.dart:3:1` recommending `package:material_ui/material_ui.dart` (skipped because `material_ui` is not bundled in the Flutter SDK).

> **Disclaimer:** AM/PM provides general skincare routine organization and layering guidance only. It is not medical or dermatological advice. Consult a qualified dermatologist for skin conditions or prescription treatments.

Started from the open-source project skeen by emeleonufavour.
