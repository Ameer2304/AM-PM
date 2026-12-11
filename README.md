# AM/PM

AM/PM is a local-first, Android-only personal skincare routine app (`1.20.1+31`). Add the products on your shelf once, and AM/PM automatically generates a weekly morning and night routine that respects layering order and separates strong actives (retinol and AHA), gives you a daily checklist with a streak counter, and sends local Morning/Night and product-expiry reminders. The entire core app works 100% offline with no accounts, analytics, or background network traffic; optional on-demand HTTPS extras (**Find online** via Open Beauty Facts, **Gemini assist** using your own Google AI Studio API key, and opt-in **Weather & UV guidance** via Open-Meteo for a chosen city with no GPS or location permission) can be turned off anytime in Settings -> **Online features**.

## Features

- **Product Shelf:** Track products with category (`Cleanser`, `Toner`, `Serum`, `Treatment`, `Moisturizer`, `Sunscreen`, `Mask`), preferred use time (`AM`, `PM`, `Both`), body/targeted zone (`Face`, `Neck & chest`, `Back`, `Lips`), active ingredients (`Retinol`, `Niacinamide`, `Alpha arbutin`, `Centella`, `AHA`, `Azelaic acid`, `Vitamin C`, `BHA`, `Benzoyl peroxide`, `Tranexamic acid`), optional **Find online** product & INCI lookup (Open Beauty Facts over HTTPS, review-before-save), optional **Gemini assist** (**Explain ingredients** & **Scan label** with your own encrypted API key, first-use consent, exact send preview, EXIF-stripped JPEG resize, and review-before-use through the offline INCI parser), offline catalog autocomplete, paste-ingredients INCI parser, "What if I buy this?" checker & wishlist, collapsible **Routine gaps** analyzer, optional concentration, step notes (<= 80 chars), 0–10 min wait times, 1–5 ratings, **Testing** tag, lifecycle status (`Active`, `Finished`, `Paused`) with Shelf filters, purchase price/date (customizable **Currency label**), local product photos & empties counter (**Empty...** quick actions), stored PAO months (`1..60`), add-expiry-to-calendar intent, **Ingredients to avoid** & **Ingredient guide** in Settings, search, sort, collapsible **Actives overview**, and **Expires soon** / **Expired** badges.
- **Automatic Weekly Routine & Frequency Controls:** Deterministic Monday–Sunday AM/PM plan enforcing layering order, AM-only sunscreen, active separation, pair-by-pair **Active guidelines** matrix (`Block`/`Caution`/`Tip` + evidence levels), body/targeted zone summaries with cross-zone strong-active tracking, confirm-only retinol ramp-up, routine templates, weekday pinning & step-order locks, travel mode with carry-on liquid checks, up to 60-day future-date preview, derived experience presets (`Beginner`/`Intermediate`/`Advanced`/`Custom`), **Buffer retinol with moisturizer**, **Minimal mode**, plain-text weekly plan sharing, and an **About** screen with **Diagnostic logs**.
- **Today Checklist, Weather & UV, Skin Diary, Streak & History:** Daily checklists with `done/total` counters, optional user-triggered **Weather & UV guidance** card powered by Open-Meteo (CC BY 4.0, chosen city with rounded ~1.1 km coordinates, no GPS/location permission, hidden when OFF or in Minimal mode), **Tonight** decision card with owned shelf alternatives, in-app step wait timers, daily skin check-in tags (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`), single-day overrides with optional skip reasons and **Undo**, temporary **Irritation mode** with optional 7-day gentle restart, midnight refresh, consecutive-day streak with 7/30/100-day milestone labels, History calendar with color-blind-safe shapes, collapsible **Monthly report**, descriptive **Check-in patterns**, local-only **Skin diary** (photos, zones, notes, before/after slider), and CSV history export.
- **Home Screen Widgets & Platform Shortcuts:** Resizable **Routine** (2×1+), **Streak**, and **Expiring soon** Android home screen widgets with light/dark theme sync and one-tap **Done**, plus an Android Quick Settings tile and launcher shortcuts.
- **Daily Morning & Night Reminders:** Local weekday notifications with **Done** and **Snooze 15 min** actions, optional **Weekend times**, **Quiet hours**, 30-min **Follow-up nudges**, **Sunscreen reapply**, **Evening streak check-in**, Settings shortcut to Android's **Notification sound and vibration** channel settings, and tap-to-open routing from cold start.
- **Pause Reminders:** Pause routine notifications for 1, 3, 7, or 14 days (with instant Resume) without breaking your streak.
- **M3 Expressive Accessibility & Themes:** Material Design 3 Expressive tonal palettes (`System`, `Light`, `Dark`, **Pure-black AMOLED**, and 5 **Accent colors**), reduced-motion-aware transitions (`AmPmMotion`), setup onboarding wizard with demo mode, Android text scaling support, and TalkBack tooltips.
- **Offline Backup, Restore & CSV Export:** Export all shelf products, daily checklist history, overrides, irritation mode, routine config, templates, reminder settings, avoid list, skin diary, wishlist, ingredient notes, and theme mode to a validated JSON file (or export daily log CSV) via the Android share sheet, and restore atomically without storage permissions or network access.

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
- [Privacy](docs/PRIVACY.md) — local-first storage, optional HTTPS lookup details, network audit, exact 6 Android permissions, backup contents, and data deletion.
- [Risks](docs/RISKS.md) — verified technical, platform, and operational risks with mitigations.
- [Test Report](docs/TEST_REPORT.md) — `flutter analyze` / `flutter test` results by file and repeatable manual/emulator verification checklist.
- [Development Guide](docs/DEVELOPMENT.md) — tool versions, emulator setup, commands, common Windows/Gradle issues, and commit style.
- [Release Guide](docs/RELEASE.md) — local keystore signing, split-per-ABI builds, signature verification, and `adb install -r`.
- [Changelog](docs/CHANGELOG.md) — version history built from git log.
- [Cleanup Report](docs/reports/CLEANUP_REPORT.md) & [Initial Analysis Report](docs/reports/ANALYSIS_REPORT.md) — historical project audits.

## Known Limitations

- **On-device storage & moving phones:** All shelf items, daily logs, photos, reminder settings, and preferences stay strictly on-device with Android Auto Backup and device-to-device transfer disabled (`android:allowBackup="false"`). To move phones, export a JSON backup from Settings and restore it on the new device (photos are not included in JSON backups). Your optional Gemini API key is stored encrypted in Android Keystore and excluded from all backups.
- **Android only:** iOS, web, and desktop targets have been removed.

> **Disclaimer:** AM/PM provides general skincare routine organization and layering guidance only. It is not medical or dermatological advice. Consult a qualified dermatologist for skin conditions or prescription treatments.

Started from the open-source project skeen by emeleonufavour.
