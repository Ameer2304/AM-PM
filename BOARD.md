# AM/PM

Local-first, Android-only personal skincare routine app that turns your product shelf into a weekly AM/PM plan, daily checklist, and local reminders, with optional on-demand HTTPS extras (offline core always works without internet).

- **Last updated:** 2026-12-12
- **Current version:** `1.20.0` (`1.20.0+30`)
- **Current focus:** Release `1.20.0+30` shipped — migrated to official `material_ui` (`AMPM-036`, `0` analyzer issues), updated `file_picker`/`permission_handler`/`flutter_lints` and added interactive widget flow tests (`AMPM-012`), and added opt-in Open-Meteo **Weather & UV guidance** (`AMPM-021`, chosen city with rounded ~1.1 km coordinates, zero GPS/location permissions). `518/518` tests pass, signed APKs built via `tool/release.ps1 -Emulator` (exact 6 permissions), and `emulator-5554` verification passed (S26 Ultra real-phone check pending manual). Only the 6 High-priority items remain in **Backlog**.
- **Docs:** [Requirements](docs/REQUIREMENTS.md) · [Routine Rules](docs/ROUTINE_RULES.md) · [Data Dictionary](docs/DATA_DICTIONARY.md) · [Backup Format](docs/BACKUP_FORMAT.md) · [Privacy](docs/PRIVACY.md) · [Risks](docs/RISKS.md) · [Test Report](docs/TEST_REPORT.md) · [Architecture](docs/ARCHITECTURE.md)

## Status at a glance

| Status | Count |
|---|---:|
| Done | 114 |
| In progress | 0 |
| Next up | 0 |
| Backlog | 6 |
| Future / scope change | 0 |
| Not planned | 14 |

## In progress

Nothing in progress.

## Next up

Nothing queued yet — pick the next item from **Backlog**.

## Backlog

### High

| ID | Item | Notes |
|---|---|---|
| `AMPM-014` | Replace Hive JSON strings with a typed database (Drift) | Schema-typed local SQLite with a safe one-time migration from `am_pm_local_cache`. |
| `AMPM-042` | Camera ingredient label scan with on-device text recognition | Local on-device OCR for scanning ingredient labels offline. Also: image quality check and manual correction after the scan. |
| `AMPM-079` | Scheduled automatic backup to a user-picked folder (keep last 5 versions) and "last backup N days ago" warning | Uses Android folder picker (Storage Access Framework) and local scheduling (WorkManager or AlarmManager); backup restore keeps existing counts confirmation before replacing; may need SAF / WorkManager dependency; no internet permission; offline. |
| `AMPM-080` | Optional encrypted backup with a passphrase | Use an audited Dart/Flutter crypto package with standard AES-GCM and a proper key derivation (no custom crypto); document the lost-passphrase consequence in `docs/BACKUP_FORMAT.md`; adds an audited crypto dependency; no new permissions; offline. |
| `AMPM-081` | App lock (fingerprint or PIN) with optional hiding of photos and notes | Needs a biometric dependency (e.g. `local_auth`) and Android `USE_BIOMETRIC` permission; update `docs/PRIVACY.md` when built; offline. |
| `AMPM-020` | Cloud sync and accounts | Optional cross-device sync and accounts while keeping offline-first local core; needs auth/backend setup and `docs/PRIVACY.md` / `docs/RISKS.md` update when built. |

### Design and polish

All current design and polish items are done.

## Future / scope change

Nothing queued.

## Not planned

| Item | Reason |
|---|---|
| Create or edit Samsung Modes & Routines from the app | No public way for an app to create routines was found; the home screen widget and the app's own notifications cover this need. |
| Warnings for shellfish-derived skincare ingredients | Declined by the owner. |
| AI detection of skin conditions from photos | Out of scope; accuracy and safety cannot be guaranteed. |
| Social feeds and public profiles | Needs accounts and moderation; against the offline principle. |
| Affiliate or purchase-pushing recommendations | Shelf suggestions only identify routine gaps. |
| Guilt-based gamification (punitive streak resets, shaming copy) | Against the product principles. |
| Menstrual-cycle based routine syncing | Sensitive personal data and no verified rules to base it on. |
| Brand batch-code manufacture-date decoder | Formats differ per brand and change, so results cannot be verified. |
| Sending skin photos or routine logs to external AI services | Against the privacy promise; planned AI features (`AMPM-018`) must not send skin photos or routine logs. |
| Medical diagnosis or prescriptions | Out of scope. |
| Malay language support (`AMPM-011`) | Declined by the owner. |
| Google Play publishing (`AMPM-022`) | Declined by the owner; personal sideloaded app only. |
| iOS version (`AMPM-023`) | Declined by the owner; Android-only personal app. |
| Google Assistant / voice actions (`AMPM-044`) | Declined by the owner. |

## Done

### 1.20.0 (`1.20.0+30`)

- `AMPM-036`: Migrated `lib/cores/cores.dart` from `package:flutter/material.dart` to `package:material_ui/material_ui.dart` (`material_ui: ^1.13.0`, verified `flutter.dev` publisher), eliminating the last `flutter analyze` `info` (`0` issues), and tightened `.github/workflows/ci.yml` and `tool/release.ps1` to require zero analyzer issues (2026-12-12)
- `AMPM-012`: Upgraded compatible dependencies (`file_picker: ^13.6.1`, `permission_handler: ^11.4.0`, `flutter_lints: ^6.0.0`, plus transitive official packages; kept `flutter_riverpod: ^2.6.1` per Decisions log, `permission_handler` on `11.x` for Flutter 3.50's `compileSdk 36`, and `flutter_local_notifications: ^17.2.4` / `timezone: ^0.9.4` until live alarm hardware verification) and added interactive multi-screen widget flow tests in `test/features/app/app_flows_widget_test.dart` covering 3-tab navigation, Today checklist -> streak -> History, Adjust Night / Swap tonight + Undo at `2.0×`, Shelf search & Delete confirmation dialog at `2.0×`, and Settings Minimal mode -> Today single-slot Done (2026-12-12)
- `AMPM-021`: Added optional, user-triggered **Weather & UV guidance** (`lib/features/weather/`) using Open-Meteo HTTPS (CC BY 4.0, free, no API key, no GPS or Android location permission — user chooses a city in Settings -> **Online features**, storing rounded ~1.1 km coordinates in device-local Hive key `am_pm_weather_uv` excluded from backups). Pure `WeatherGuidanceBuilder` surfaces descriptive non-medical AM UV/SPF and PM dry/humid air tips on Today (`TodayWeatherCard`, hidden in Minimal mode or when Online features / Weather & UV is OFF) only when the user taps **Check weather & UV** / **Refresh**, plus `test/features/weather/weather_feature_test.dart`, About Open-Meteo CC BY 4.0 credit, and `network_guard_test.dart` allow-listing (2026-12-12)
- Verification (`1.20.0+30`): `+16` new unit, `2.0×` widget, and interactive flow tests (`518/518` pass across `67` files, `0` real network calls, `0` `flutter analyze` issues); built signed `dist/AM-PM-1.20.0-arm64.apk` (`20,982,255` bytes) and `dist/AM-PM-1.20.0-x86_64.apk` (`22,348,742` bytes, exact 6 permissions) via `tool/release.ps1 -Emulator`; verified backup export/restore & product/diary photo pickers (`file_picker 13.6.1`), `POST_NOTIFICATIONS` fresh grant/deny/`Open app settings`/toggle (`permission_handler 11.4.0`), Weather & UV ON/OFF/offline/no-location/Minimal mode, Light/Dark+Sage/AMOLED+Sage themes across Today/Shelf/Routine/History/Settings, 2 products + Done/Skip, 14 weekly alarms (`2147483002..2147483015`), live Home Widget (`Morning · Done` / `Streak: 1 day`), live fired Morning reminder (`id=2147483012`), and zero `FATAL EXCEPTION` / `E/flutter` in `logcat` on `emulator-5554` (2026-12-12)

### 1.19.0 (`1.19.0+29`)

- `AMPM-018` (Part A — Key & settings): Added Settings -> **Online features** -> **Gemini assist** section (`gemini_config.dart`, `gemini_key_store.dart`, `gemini_settings_notifier.dart`, `gemini_settings_section.dart`, `gemini_repository.dart`) targeting `gemini-3.5-flash-lite` over HTTPS with `x-goog-api-key` header, 30 s timeout, zero retries, and plain status mapping (`Key rejected`, `Rate limit reached, try later`, `Service unavailable`). Stored the user's API key in `flutter_secure_storage: ^11.2.0` (Android Keystore) while keeping the exact 6 APK permissions; added `backup_rules.xml` & `data_extraction_rules.xml` so Android Auto Backup / device transfer never backs up the key; excluded key and Gemini flags (`am_pm_gemini_enabled`, `am_pm_gemini_consent`) from AM/PM backups; extended `network_guard_test.dart` to permit ONLY `product_lookup_repository.dart` and `gemini_repository.dart` (`da7a1d6`, 2026-12-10)
- `AMPM-018` (Part B — Explain ingredients & Scan label): Added optional, user-triggered **Explain ingredients** (sends only up to 40 first-listed unique INCI items, requests structured JSON, validates & sanitizes every string, shows read-only list with `"AI-generated, may be wrong, not medical advice"`) and **Scan label** (system photo picker with zero new permissions, native `AmPmWidgetBridgePlugin.prepareLabelImage` off-main-thread downscale <= 1280 px & fresh EXIF-stripped JPEG, editable review sheet -> existing offline `IngredientDictionary` INCI parser -> fills form only after **Use**, never auto-saves). Added one-time `GeminiConsentDialog` (documenting Google's March 23, 2026 free-tier Unpaid Services terms) and mandatory exact-payload `GeminiSendPreviewDialog` (**Send / Cancel**) before every request; fixed a pre-existing `TextEditingController` disposal bug in `_PasteIngredientsDialog` (`d518a5b`, 2026-12-10)
- Verification (`1.19.0+29`): `+30` new unit & `2.0×` light/dark widget tests (`502/502` pass across `65` files, `0` real network calls, `1` known `material_ui` `info` in `flutter analyze`); built signed `dist/AM-PM-1.19.0-arm64.apk` (`20,632,001` bytes) and `dist/AM-PM-1.19.0-x86_64.apk` (`22,014,875` bytes, exact 6 permissions) via `tool/release.ps1 -Emulator`; verified invalid key -> `Key rejected` + **Remove**, consent dialog + exact preview + **Cancel**, buttons hidden without key & with switch OFF, offline error message, backup export/restore excluding key, 14 weekly alarms, live Home Widget & fired Night notification (`id=2147483009`), and zero `FATAL EXCEPTION` / `E/flutter` / app key leaks in `logcat` on `emulator-5554` (real-key Gemini calls = `NEEDS MANUAL`) (2026-12-10)

### 1.18.0 (`1.18.0+28`)

- Internet foundation (Part A): Added `android.permission.INTERNET` and `android:usesCleartextTraffic="false"` to `AndroidManifest.xml`, updated `tool/release.ps1` to enforce the exact 6 release APK permissions, isolated HTTPS-only networking in `lib/cores/network/http_json_client.dart` (`dart:io` `HttpClient`, 10 s timeout, no retries, 1 MB cap, `User-Agent: AM-PM/<version>`, guarded JSON decode), added Settings -> **Online features** (`am_pm_online_features`, default ON, excluded from backups, reset to ON), and added `test/cores/network/network_guard_test.dart` guarding the offline core (`3b302e7`, 2026-12-10)
- `AMPM-019`: Added optional **Find online** product & INCI lookup powered by **Open Beauty Facts** (`https://world.openbeautyfacts.org/cgi/search.pl`, ODbL v1.0; `skincare-api.herokuapp.com` probed HTTP 404 dead, OBF `/api/v2/search` ignores `search_terms`) behind `ProductLookupProvider` (`product_lookup.dart`, `product_lookup_repository.dart`, `online_lookup_sheet.dart`, `add_product_bm.dart`). Sanitizes untrusted strings, caps at 20 results, ignores unknown fields/URLs, discards raw responses, prefills through the existing offline `IngredientDictionary` INCI path for manual review before saving, hides **Find online** when **Online features** is OFF, and credits Open Beauty Facts in the lookup sheet, **About**, and `docs/PRIVACY.md` (`7fd43ec`, 2026-12-10)
- Verification (`1.18.0+28`): `+22` new unit & `2.0×` light/dark widget tests (`472/472` pass, `0` real network calls, `1` known `material_ui` `info` in `flutter analyze`); built signed `dist/AM-PM-1.18.0-arm64.apk` (`20,466,797` bytes) and `dist/AM-PM-1.18.0-x86_64.apk` (`21,849,671` bytes, exact 6 permissions) via `tool/release.ps1 -Emulator`; verified online search/prefill/save, offline error + manual add, Online features OFF, backup export/restore, 14 weekly alarms (`2147483002..2147483015`), unchanged live Home Widget & fired Night reminder (`id=2147483009`), and zero `FATAL EXCEPTION` / `E/flutter` in `logcat` on `emulator-5554` (2026-12-10)

### 1.17.1 (`1.17.1+27`)

- `AMPM-024`: Adopted **Material Design 3 Expressive** as AM/PM's visual design system — upgraded `AmPmTheme` (`lib/cores/constants/theme.dart`) to `ColorScheme.fromSeed` tonal palettes (light, dark, and AMOLED pure-black surface ladder), `AmPmShapes` tokens (`20dp` cards, `28dp` sheets/dialogs, `18dp` FAB, pill buttons), native M3 `NavigationBar` (`NavBarView`), semantic `Button`, and tonal `surfaceContainerLow` / `primaryContainer` cards across Today, Routine, Shelf, History, and Settings (2026-12-08; shipped in `1.17.1+27`)
- `AMPM-025`: Added `AmPmMotion` (`AmPmMotion.duration(context)` respecting `MediaQuery.disableAnimationsOf(context)`) driving `NavigationBar`, completed routine `AnimatedContainer` state transitions on Today, and `AnimatedSize` expand/collapse transitions on Shelf and History cards (2026-12-08; shipped in `1.17.1+27`)
- Hardening (`1.17.1+27`): Added `+27` unit & `2.0×` light/dark widget tests (`450/450` pass, `1` known `material_ui` `info` in `flutter analyze`), fixed `PopupMenuItem` / Empty sheet `2.0×` overflow & failed-save wishlist guard, `SkinDiaryView` `2.0×` date-row/photo-row wrapping & dialog alignment, `BackupDecodeError` test assertion, `OnboardingWizardView` test scroll, and `HomeWidgetService.addExpiryToCalendar` test override; verified signed `1.17.1+27` APKs (`arm64` `20,204,597` bytes / SHA-256 `9ecd530d06fdd26f6760c55fe1db3c1d4d1ed3262ba6292fe060b00a93809cd1`, `x86_64` `21,587,471` bytes / SHA-256 `1f4a108c51ddeb8d0160a8af5d7134a48b33911af75209e00fc0439969f8780e`, 5 permissions, no `INTERNET`) and `emulator-5554` smoke (2026-12-10)

### 1.17.0 (`1.17.0+26`)

#### Routine & actives
- `AMPM-007`: Added confirm-only **Retinol ramp-up** (`RetinolRampUp`, `RetinolRampUpNotifier`, Hive key `am_pm_retinol_ramp_up` with corrupt preservation) starting at 1 night/week and only raising frequency when explicitly confirmed in Settings, plus `retinol_ramp_up_test.dart` (2026-12-08)
- `AMPM-009`: Extended `ActiveIngredient` with `azelaicAcid`, `vitaminC`, `bha`, `benzoylPeroxide`, and `tranexamicAcid`, added pure-Dart `ActiveRuleEvaluator` (`Block` / `Caution` / `Tip` levels) surfaced in `RoutineView`'s **Active guidelines** card, updated `backup_codec_test.dart`, and added `active_rules_test.dart` (2026-12-08)
- `AMPM-015`: Upgraded `ActiveRuleEvaluator` (`lib/features/routine/domain/active_rules.dart`) to a data-driven pair-by-pair `kActiveCompatibilityRules` matrix with `RuleEvidenceLevel` (`Verified`, `Precaution`, `Limited evidence`), `ruleForPair`, plain-English reasons, and source references surfaced in `RoutineView`'s **Active guidelines** card (2026-12-08)
- `AMPM-016`: Added **Routine templates** (`RoutineTemplate`, `RoutineTemplatesNotifier`, Hive key `am_pm_routine_templates`, `RoutineTemplatesView` in Settings) with 3 built-in presets (`Minimal 3-step`, `Barrier repair`, `Scar & tone focused`), **Apply** via `RoutineConfigNotifier.applyConfig`, **Save current routine**, **Duplicate**, and **Delete**, plus `routine_template_test.dart` and `2.0×` light/dark widget tests (2026-12-08)
- `AMPM-052`: Added optional `pinnedWeekdays` (`1..7`) and `stepOrderLock` (`1..20`) on `SkinCareProduct`, applied via `applyPinningAndOrderLocks` / `applyStepOrderLocks` in `RoutinePlanner` while preserving `docs/ROUTINE_RULES.md` safety rules (expired excluded, sunscreen AM-only & last, Retinol/AHA never paired), editable in `AddProductBottomSheet`, validated in `BackupCodec`, plus `routine_pinning_test.dart` (2026-12-08)
- `AMPM-067`: Added **Travel mode** (`TravelMode`, `TravelModeNotifier`, Hive key `am_pm_travel_mode`, `TravelModeView` in Settings) filtering Today to lightweight essentials (cleanser, moisturizer, sunscreen) for a trip date range without altering the weekly plan, plus optional `volumeMl` (`1..2000`) on `SkinCareProduct`/`BackupCodec`/`AddProductBottomSheet` for 100 ml item / 1000 ml carry-on packing checks, plus `travel_mode_test.dart` and `2.0×` light/dark widget tests (2026-12-08)
- `AMPM-077`: Added pure-Dart `ProductAlternativesFinder` (`lib/features/routine/domain/product_alternatives.dart`) suggesting up to 2 owned, active, non-expired, `ROUTINE_RULES`-compatible shelf alternatives (respecting slot, Irritation Mode, and Retinol/AHA separation) when a scheduled or shelf product is paused, finished, or expired, surfaced on Today's Morning note and Tonight decision card, plus `product_alternatives_test.dart` (2026-12-07)
- `AMPM-082`: Added `BodyZone` (`Face`, `Neck & chest`, `Back`, `Lips`) on `SkinCareProduct`/`BackupCodec`/`AddProductBottomSheet`, pure-Dart `ZoneRoutineAnalyzer` (`lib/features/routine/domain/zone_routine.dart`), and a **Body & targeted zones** card on `RoutineView` with cross-zone strong-active tracking (2026-12-08)

#### Shelf & products
- `AMPM-008`: Completed stored Period After Opening (`paoMonths`, `1..60`, omitted in JSON when `null`, lenient local read, `effectiveExpiryDate` fallback via `addMonthsClamped`) on `SkinCareProduct`, persisted from `AddProductBottomSheet` (auto-recomputing expiry when opened date changes), shown as `PAO: <N>M` on Shelf cards, validated in `BackupCodec`, plus `product_pao_test.dart` and `2.0×` light/dark widget tests (2026-12-07)
- `AMPM-010`: Added pure-Dart `ShelfGapAnalyzer` (`lib/features/track_product/domain/shelf_gap_analyzer.dart`) detecting missing routine essentials on non-empty shelves (highlighting daily SPF when retinol/AHA is present, plus missing sunscreen, cleanser, and moisturizer; ignoring paused, finished, and expired items; zero brand recommendations) and a collapsible **Routine gaps** card on `TrackProductView`, `shelf_gap_analyzer_test.dart`, and `2.0×` light/dark widget tests (2026-12-07)
- `AMPM-017`: Added local `photoPath` and `emptyCount` (`0..999`) on `SkinCareProduct`/`BackupCodec`, photo picker in `AddProductBottomSheet`, thumbnail & `Empties: N` display on Shelf cards, and an **Empty...** quick action sheet (mark finished, mark finished & add to wishlist, or swap in unopened spare) in `TrackProductView` (2026-12-08)
- `AMPM-043`: Added bundled offline `ProductCatalog` (`lib/features/track_product/domain/product_catalog.dart`, 46 staples with brand, variant, type, use time, volume ml/g, and actives) and wired live autocomplete suggestions into `AddProductBottomSheet` to prefill form fields on tap (2026-12-08)
- `AMPM-057`: Added offline **"What if I buy this?" checker & wishlist** (`PurchaseChecker`, `WishlistItem`, `WishlistNotifier`, Hive key `am_pm_wishlist`, `WishlistCheckerView` opened from Shelf app bar) checking ingredient matches (`IngredientDictionary`), routine fit, same-type and same-active shelf overlaps, avoid-list matches, and `ActiveRuleEvaluator` interactions with **Save to wishlist** and **Move to shelf**, plus `purchase_checker_test.dart` and `2.0×` light/dark widget tests (2026-12-08)
- `AMPM-060` + `AMPM-038`: Added offline INCI/alias `IngredientDictionary` (`Exact` / `Alias` / `Partial` / `Unknown` confidence, standard INCI nomenclature) and wired a **Paste ingredients** dialog in `AddProductBottomSheet` to preview confidence, flag unrecognized tokens, auto-tick matched actives, and allow manual edits, plus `ingredient_dictionary_test.dart` (2026-12-08)
- `AMPM-075`: Added **Add expiry to calendar** action on Shelf cards using Android `ACTION_INSERT` (`CalendarContract`) via `AmPmWidgetBridgePlugin` and `HomeWidgetService.addExpiryToCalendar` with zero calendar permissions (2026-12-08)

#### Today & History
- `AMPM-013`: Added local-only **Skin diary** (`SkinDiaryEntry`, `SkinDiaryNotifier`, Hive key `am_pm_skin_diary`, `SkinDiaryView` opened from History app bar) with zone tags (`Full face`, `Forehead`, `Cheeks`, `Chin`, `Nose`, `Neck & chest`), local photo picker (`file_picker`), notes, and a before/after comparison slider (2026-12-08)
- `AMPM-078`: Added pure-Dart `TonightDecisionBuilder` (`lib/features/daily_log/domain/tonight_decision.dart`) and a **Tonight** decision card on `DailyLogView` (hidden in Minimal mode) explaining tonight's routine label, step summary, and plain-English reasons across weekly schedule, single-day skips/swaps, Irritation Mode / gentle restart, and paused/finished/expired alternatives, plus `tonight_decision_test.dart` and `2.0×` light/dark widget tests (2026-12-07)
- `AMPM-083`: Added pure-Dart `SkinCorrelationAnalyzer` (`lib/features/daily_log/domain/skin_correlation.dart`) and a collapsible **Check-in patterns** card on `HistoryView` with `1d`/`2d`/`3d` lookback window chips and an explicit "Observation, not proof" disclaimer showing shelf products logged prior to each skin check-in tag (2026-12-08)

#### Reminders, widgets & platform
- `AMPM-045`: Added optional 30-minute **Follow-up nudge** (`ReminderSettings.followUpEnabled`, default off, omitted in JSON at default; one-shot IDs `2147483104` Morning / `2147483105` Night via `RoutineNotificationActions.computeFollowUpFireTime` and `RoutineReminderService`, auto-cancelled on slot check-off, widget/notification **Done**, skip, pause, or disable), optional `schemaVersion: 1` backup validation, Settings switch, `reminder_nudges_test.dart`, and `2.0×` light/dark widget tests (2026-12-07)
- `AMPM-046`: Added optional **Weekend times** (`weekendTimesEnabled`, `weekendMorningTime` default `09:00`, `weekendNightTime` default `22:00`) and **Quiet hours** (`quietHoursEnabled`, `quietHoursStart` default `23:00`, `quietHoursEnd` default `07:00`, handling overnight & daytime ranges; deferring reminders to quiet-hours end and suppressing follow-up nudges inside quiet hours) on `ReminderSettings`, wired into `RoutineReminderService`, `BackupCodec`, and Settings, plus `quiet_hours_weekend_test.dart` and `2.0×` light/dark widget tests (2026-12-07)
- `AMPM-047`: Added optional **Sunscreen reapply** reminder (`ReminderSettings.sunscreenReapplyEnabled`, default off; `sunscreenReapplyTime`, default `13:00`; notification ID `2147483110` on `am_pm_reminders` via `LocalNotificationService.scheduleRoutinePrompt`, payload `routine:morning`, pause-aware), optional `schemaVersion: 1` backup validation, Settings toggle + time picker, and tests (2026-12-07)
- `AMPM-048`: Added optional **Evening streak check-in** prompt (`ReminderSettings.streakReminderEnabled`, default off; `streakReminderTime`, default `22:00`; today-only one-shot ID `2147483111`, neutral non-guilt wording, payload `routine:night` opening Today, auto-cancelled when today is completed or skipped), optional `schemaVersion: 1` backup validation, Settings toggle + time picker, and tests (2026-12-07)
- `AMPM-065`: Added Android Quick Settings tile (`RoutineTileService`) and static launcher shortcuts (`shortcuts.xml`: Today, Shelf/Add product) registered in `AndroidManifest.xml` with zero new permissions or dependencies (2026-12-08)
- `AMPM-066`: Added **Streak** (`StreakWidgetProvider`) and **Expiring soon** (`ExpiringSoonWidgetProvider`) Android home screen widgets sharing `am_pm_widget_prefs`, wired `expiringSoonText` into `WidgetDaySnapshot` across all 5 snapshot push sites, and added unit tests in `widget_summary_test.dart` (2026-12-08)
- `AMPM-071`: Added `OnboardingWizardView` (experience level preset, optional reminder times, optional 6-product `buildDemoShelf()` demo mode) accessible from Settings with an explicit backup confirmation guard when `am_pm_demo_mode_active` is set, plus `demo_data_test.dart` (2026-12-08)
- `AMPM-072`: Added **Pure-black AMOLED dark mode** toggle and 5-option **Accent color** picker (`Rose`, `Sage`, `Slate`, `Amber`, `Plum`) via `ThemeOptions` / `ThemeOptionsNotifier` (Hive key `am_pm_theme_options`, corrupt preservation, UI-only preference) wired into `AmPmTheme.buildLightTheme`/`buildDarkTheme`, `AmPmApp`, and Settings Appearance card; Material You `dynamic_color` package skipped to stay zero-dependency (2026-12-08)
- `AMPM-084`: Added GitHub Actions CI workflow (`.github/workflows/ci.yml`) running `flutter pub get`, `flutter analyze --no-fatal-infos`, and `flutter test` on push/PR (2026-12-08)
- `AMPM-085`: Added bounded in-memory session ring buffer (`maxEntries = 200`, `DiagnosticLogEntry`, `exportPlainText`, `clearEntries`) in `AppLogger` and local-only **Diagnostic logs** viewer (`DiagnosticLogsView`, opened from `AboutView`, with level filter chips, Copy, and Clear; zero network upload), plus `diagnostic_logger_test.dart` and `2.0×` light/dark widget tests (2026-12-07)

### 1.16.0 (`1.16.0+25`)

- `AMPM-061`: Added optional display-only `concentration` (`String?`, max 20 chars, trimmed, omitted in JSON; invalid/over-length local read = `null`) on `SkinCareProduct`, editable in `AddProductBottomSheet` and shown secondary on Shelf cards without changing routine order, warnings, widget, or reminders, optional `"concentration"` in `schemaVersion: 1` backups, `product_concentration_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)
- `AMPM-064`: Added pure-Dart `MonthlyReportBuilder` (`lib/features/daily_log/domain/monthly_report.dart`) and a collapsible **Monthly report** card on `HistoryView` showing Morning vs. Night logged days, Mon–Sun completion breakdown (`done/tracked`), most and least used shelf products, and upcoming expiries in the next 30 days, `monthly_report_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)
- `AMPM-041`: Added offline searchable Settings > **Ingredient guide** (`IngredientGuideView`, `IngredientGuideRules`, `kIngredientGuideEntries` reusing verified `docs/ROUTINE_RULES.md` wording for Retinol, AHA, Niacinamide, Alpha arbutin, Centella, Sunscreen, and Masks) with personal notes per entry (`IngredientNotesNotifier`, Hive key `am_pm_ingredient_notes`, max 200 chars, corrupt preservation, rollback), `ingredient_guide_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)

### 1.15.0 (`1.15.0+24`)

- `AMPM-053`: Added optional display-only `ProductStatus` (`Active`, `Finished`, `Paused`; default `Active`, omitted in JSON; missing/unknown local read = `Active`; archive/timeline/7-status lifecycle skipped for minimal scope) on `SkinCareProduct`, status chips in `AddProductBottomSheet`, Shelf status filter chips (`All`, `Active`, `Finished`, `Paused`), and non-Active status tags on Shelf cards without changing routine order, widget, or reminders, optional `"status"` in `schemaVersion: 1` backups, `product_status_test.dart`, and `2.0×` light/dark widget tests (`3e5b193`, 2026-12-07)
- `AMPM-054`: Added optional `priceCents` (`int? >= 0`, omitted in JSON; negative/non-int local read = `null`) and date-only `purchasedOn` (`yyyy-MM-dd`, omitted in JSON) on `SkinCareProduct`, editable in `AddProductBottomSheet` and displayed small/secondary on Shelf cards, plus Settings **Currency label** (`CurrencyLabelNotifier`, Hive key `am_pm_currency_label`, default `RM`, max 10 chars, excluded from backups, corrupt preservation; store/cost-per-month/collection stats skipped for minimal scope), optional `"priceCents"` and `"purchasedOn"` in `schemaVersion: 1` backups, `product_purchase_test.dart`, and `2.0×` light/dark widget tests (`9b1f86d`, 2026-12-07)
- `AMPM-059`: Added Settings > **Ingredients to avoid** (`AvoidListView`, `AvoidListNotifier`, Hive key `am_pm_avoid_list`, pure `AvoidListRules` allowing up to 20 entries of up to 40 chars with case-insensitive deduplication, corrupt preservation, and **Clear avoid list** confirmation), neutral informational substring match note against product name/note in `AddProductBottomSheet` (never blocks saving or alters routines), optional `"avoidList"` in `schemaVersion: 1` backups with atomic 8-key restore, `avoid_list_test.dart`, and `2.0×` light/dark widget tests (`4e23d72`, 2026-12-07)

### 1.14.0 (`1.14.0+23`)

- Cleanup: Removed unused `routine_models.dart` import in `test/features/track_product/domain/product_note_test.dart:2:8` so `flutter analyze` has 0 warnings and only the 1 known `material_ui` `info` (`2a6f211`, 2026-12-06)
- `AMPM-051`: Added optional per-product `waitMinutes` (`0..10` whole minutes, `0` = none, omitted in JSON; missing/out-of-range local read = `0`; existing 80-char `note` not parsed) on `SkinCareProduct` and `"Wait time (optional)"` stepper in `AddProductBottomSheet`, plus in-app `StepTimerController` on Today (`Start timer` button, `mm:ss` countdown, `Cancel`, one active timer at a time, one-shot 250 ms finish vibration via `AmPmWidgetBridgePlugin.vibrateOnce` using existing `VIBRATE` permission, stops when app closes; notifications/alarms/background work skipped for minimal scope), optional `"waitMinutes"` in `schemaVersion: 1` backups, `step_timer_test.dart`, and `2.0×` light/dark widget tests (`1b66ccd`, 2026-12-06)
- `AMPM-056`: Added optional display-only boolean `testing` (`"Trying this product"`, default `false`, omitted in JSON; missing/non-bool local read = `false`; 14-day timer, patch-test log, and unverified two-actives warning skipped for minimal scope) on `SkinCareProduct`, toggled in `AddProductBottomSheet` and shown as a small `"Testing"` chip on Shelf cards without changing routine order, widget, or reminders, optional `"testing"` in `schemaVersion: 1` backups, `product_testing_test.dart`, and `2.0×` light/dark widget tests (`a5fb0cc`, 2026-12-06)
- `AMPM-062`: Added optional daily skin check-in with fixed tags `kSkinCheckInTags` (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`; multi-select plus none; scores, breakout count, trigger tags, baseline, advice, and charts skipped for minimal scope) stored as optional `skinCheckIn` on `DailyLogRecord` in `am_pm_daily_logs` (missing = none; unknown local tags ignored; preserved across step toggles, skip reasons, and widget **Done**), shown as `"How is your skin today?"` chips on Today (skippable, streak/reminder neutral, hidden in Minimal mode) and `"Skin check-in: <tags>"` in History day detail, optional `"skinCheckIn"` in `schemaVersion: 1` backups, `skin_check_in_test.dart`, and `2.0×` light/dark widget tests (`ef8d6db`, 2026-12-06)

### 1.13.0 (`1.13.0+22`)

- `AMPM-050`: Added optional skip reason tags (`kSkipReasons`: `Tired`, `Irritated skin`, `Travelling`, `Out of product`, `Forgot`, `Other`, no free text) on `DailyLogRecord` in `am_pm_daily_logs` (missing = none; unknown local value reads as `Other`; valid only on a skipped slot and cleared on unskip; one-tap skip preserved), dismissible `"Reason (optional)"` chips on Today after skipping, neutral monthly skip summary (`"Skips this month: <N> - <Tag> <C>, ..."`) and `"Reason: <tag>"` in History day detail (streak rules unchanged), optional `"skipReason"` validation in `schemaVersion: 1` backups, `skip_reason_test.dart`, and `2.0×` light/dark widget tests (`ae43814`, 2026-12-06)
- `AMPM-055`: Added optional 1–5 integer `rating` (`null` = unrated; out-of-range local read = `null`; existing 80-char `note` from `1.12.0` kept as is without adding a second notes field; multi-axis sub-ratings skipped for minimal scope) on `SkinCareProduct`, displayed as `<N>/5` on Shelf cards and editable via a `"Rating (optional)"` 5-star picker + `"Clear"` in `AddProductBottomSheet` (no routine order, widget, or notification text changes), optional `"rating"` validation in `schemaVersion: 1` backups, `product_rating_test.dart`, and `2.0×` light/dark widget tests (`bf13920`, 2026-12-06)
- `AMPM-049`: Added Settings > Routine `"Minimal mode"` switch (`MinimalModeNotifier`, Hive bool key `am_pm_minimal_mode`, default off, corrupt preservation, excluded from `schemaVersion: 1` backups as a UI-only preference, reset to off by **Reset to defaults**; cleanse-only routine rewrite and notification changes skipped for minimal scope) making Today show only the current slot (`Morning` `< 15:00`, `Night` `>= 15:00`) with a big full-width **Done** button and hiding Hint, streak/milestone flair, Irritation banner/button, non-current slot, recovery note, and step secondary note/detail lines, `minimal_mode_test.dart`, and `2.0×` light/dark widget tests (`6a4efcd`, 2026-12-06)

### 1.12.0 (`1.12.0+21`)

- `AMPM-039`: Added optional short `note` (`<= 80` chars, trimmed, empty stored as `null` and omitted in JSON) to `SkinCareProduct`, a `"Note (optional)"` text field with character counter and enforced 80-char cap in `AddProductBottomSheet`, secondary-line note rendering under product names on Routine and Today step rows (leaving step order, counts, home screen widget text, and reminder text untouched), optional `"note"` validation in `schemaVersion: 1` backups (missing imports as none, non-string or `> 80` chars rejects the import), plus `routine_planner_guard_test.dart` scanning `lib/` to enforce calling `RoutinePlanner` instead of `RoutineEngine.generate`/`buildPmSteps` directly (note: Settings toggle to hide notes was skipped as not requested in the 1.12.0 scope; notes are already optional per product), `product_note_test.dart`, light/dark `textScaler: 2.0` tests, and emulator verification (`6e91fcb`, 2026-12-06)

### 1.11.0 (`1.11.0+20`)

- `AMPM-037`: Added derived experience level presets (`Beginner` `1/1/1`, `Intermediate` `2/1/1`, `Advanced` `3/2/1`, and non-selectable `Custom`) above the Settings > Routine steppers backed by `kExperienceLevelPresets` and pure `experienceLevelFor(RoutineConfig)` (no new Hive key or backup field, neutral disclaimer `"Presets are app conventions to start from, not medical advice."`, Reset to defaults selects `Intermediate`), plus unit and `textScaler: 2.0` widget tests (`8a6c299`, 2026-12-06)
- `AMPM-040`: Added optional `bufferRetinol` (`bool`, default `false`) to `RoutineConfig` (`am_pm_routine_config` and optional `schemaVersion: 1` backup `data.routineConfig`) and **Buffer retinol with moisturizer** switch in Settings > Routine. Implemented pure `applyRetinolBuffer` in single shared wrapper `RoutinePlanner` (`lib/features/routine/domain/routine_planner.dart`) routing all 6 production `RoutineEngine.generate` / `buildPmSteps` call sites without editing `RoutineEngine` internals (`Moisturizer (buffer)` directly before Retinol on retinol nights across Routine, Today, swaps, date preview, widget, reminders, and weekly share text; AHA/Mask/Rest/Morning, missing moisturizer, and Irritation Mode unchanged), plus unit, backup rollback, `textScaler: 2.0`, and emulator tests (`8a6c299`, 2026-12-06)

### 1.10.0 (`1.10.0+19`)

- `AMPM-076`: Added **Preview a date** on the Routine tab (`today..today+60 days`) backed by pure `previewRoutineFor` (`lib/features/routine/domain/routine_date_preview.dart`) calling `RoutineEngine.generate(today: previewDate)`, displaying `"Preview for <date> - not your live schedule"`, expiry notes (`expires before/on this date`), Irritation Mode / gentle-restart indicator, today's overrides on today only, and **Back to live plan** (tab switch / Back resets to live) without touching storage, reminders, or widgets (`ae51a46`, 2026-12-04)
- `AMPM-058`: Added collapsible **Actives overview** card on Shelf (collapsed by default, hidden when empty) backed by pure `activesOverview` (`lib/features/track_product/domain/actives_overview.dart`), counting all `ActiveIngredient`s across non-expired products + excluded expired count, neutral duplicate notices (`"<N> products contain <active>"`), and weekly exposure counted from the real `RoutinePlan`, plus unit and `textScaler: 2.0` widget tests (`ae51a46`, 2026-12-04)
- `AMPM-073` *(About and What's New screen)*: Added **About** in Settings opening `AboutView` (`lib/features/about/about_view.dart`) with shared `kAppVersion` (`lib/cores/constants/app_version.dart`, aliased by `BackupCodec.backupAppVersion`), `"What's new"` bullets from `lib/features/about/whats_new.dart`, short privacy & permissions summary, `"This app is not medical advice."`, and `tool/release.ps1` sync checks for `kAppVersion` and `whats_new.dart`; diagnostic log viewer split to Backlog `AMPM-085` (`ae51a46`, 2026-12-04)

### 1.9.0 (`1.9.0+18`)

- `AMPM-074` *(local release script)*: Added Windows PowerShell 5.1-compatible [`tool/release.ps1`](tool/release.ps1) running `flutter analyze` (allowing only the known `material_ui` `info`), `flutter test`, `flutter build apk --release --split-per-abi`, `aapt2` version/permission checks, `apksigner` SHA-256 certificate verification, and copying to `dist/` (with `-KeepOld` and `-Emulator` switches) without modifying tracked files or printing signing secrets; GitHub Actions CI split to `AMPM-084` (`21c73da`, 2026-12-03)
- `AMPM-063`: Added pure `StreakCalculator.milestoneFor(int)` (`7`, `30`, `100` days; `null` below `7`) and calm `<N>-day streak` / `Nice and steady.` label in Today's `_StreakLine` (hidden below `7` and on excused days; zero sound/confetti/notifications/storage/loss copy), plus unit and `textScaler: 2.0` widget tests (`677bb64`, 2026-12-03)
- `AMPM-069`: Added pure `formatWeeklyPlan(RoutinePlan)` (`lib/features/routine/domain/weekly_plan_formatter.dart`) and a Routine app bar **Share weekly plan** action using `share_plus` (plain text Monday–Sunday plan + night labels + `Notes` warnings, `"Add products first."` guard when empty; image capture skipped as unrequested), plus unit tests and `docs/PRIVACY.md` update (`677bb64`, 2026-12-03)

### 1.8.0 (`1.8.0+17`)

- `AMPM-068`: Added pure-Dart `HistoryCsvFormatter` (`date,morning,night,status` from first logged day to today; `morning`/`night` in `done|skipped|missing`; `status` shared with `HistoryCalendarBuilder.dayStatus`; no product names/notes/personal data) and **Export history as CSV** in Settings (Backup card) and the History overflow menu via `BackupService.exportHistoryCsv()` (`share_plus` cache-file flow, `"No history to export yet."` toast when empty), plus unit tests and `docs/PRIVACY.md` update (`ec924ce`, 2026-12-03)
- `AMPM-070`: Added **Notification sound and vibration** row in Settings wired through `HomeWidgetService` and `AmPmWidgetBridgePlugin` to open `ACTION_CHANNEL_NOTIFICATION_SETTINGS` for `am_pm_reminders` (create-if-missing without changing existing channel settings), falling back to `ACTION_APP_NOTIFICATION_SETTINGS`, API 24–25 settings (`minSdk` 24), `openAppSettings()`, and a short error toast; zero new permissions (`ec924ce`, 2026-12-03)
- `AMPM-008` *(partial — ticket stays in Backlog)*: Shipped UI-only PAO quick-fill chips (`3M`–`36M`, pure `addMonthsClamped`, disabled without opened date, helper text toggle, `isReminderValid` guard, `textScaler: 2.0` wrap test, no model/backup change); stored PAO and warning thresholds remain in Backlog (`ec924ce`, 2026-12-03)

### 1.7.1 (`1.7.1+16`)

- `AMPM-033`: Removed the `0.85..0.99` `textScaler` clamp in `lib/app/am_pm_app.dart` and double-scaling in `Sizers.sp` (`lib/cores/utils/sizer.dart`), fixed responsive layouts, scrollable sheets/dialogs, dynamic `AppBar.toolbarHeight`, `>= 48dp` icon touch targets, and TalkBack tooltips/semantics across all screens (`NavBarView`, `DailyLogView`, `HistoryView`, `RoutineView`, `IrritationModeSheet`, `TrackProductView`, `AddProductBottomSheet`, `RemindersView`, `CalendarDropdown`, `DropDownWidget`, `HintTipCard`, `Toast`), added 3 widget overflow tests at `TextScaler.linear(2.0)` (`test/features/daily_log/presentation/text_scaling_overflow_test.dart`, 176 passing across 15 files), and verified `1.0`/`1.3`/`2.0` + Home widget on `emulator-5554` (`77227c6`, 2026-12-03)
- `AMPM-035`: Removed `lib/cores/shared/app_bar.dart` (`CustomAppBar`) + barrel export, unused `AppRouter` helpers, unused `Button` constructors (`loading`, `smallSized`, `textOnly`, `icon`), `AmPmTheme.theme`, `ExpiryReminder.fromJson`, `Toast.showSuccessToast`, `AppLogger.logSuccess`, `WidgetExtension.expand`, `SessionManager.getCachedBuiltInType` (kept `deleteStoredBuiltInType` as actively used), `LocalNotificationService.resolvedTimezoneName`, `RoutineView.route`, `RemindersView.route`, `cupertino_icons`, 5 unused Poppins font weights/TTFs, and old APKs in `dist/` (`AM-PM-1.7.1-arm64.apk` shrunk by `348,580` bytes); bumped to `1.7.1+16` (`77227c6`, 2026-12-03)

### 1.7.0 (`1.7.0+15`)

- `AMPM-005`: Added **Irritation mode** (started from Today `"Skin feels irritated"` or Settings with `Mild` 3d / `Moderate` 7d / `Strong` 14d presets, `3/5/7/10/14` day chips, `"Gentle restart afterwards"` default ON, neutral disclaimer, and **End early** / **Turn off**). Added pure-Dart `IrritationMode` + `IrritationModeResolver` (`analyzeRestartWindow`, keeping 1st planned Retinol + 1st planned AHA night in the 7-day restart and capping extras to `"Rest night"`) without mutating `RoutineEngine`, `RoutineConfig`, or weekly `RoutinePlan`; persisted in `am_pm_irritation_mode` with rollback/corrupt preservation, scheduled bounded mode one-shots `2147483200..2147483273` (`<= 34` UI / `<= 48` max alarms), synced History, Widget, and optional `schemaVersion: 1` `data.irritationMode` atomic 7-key backup restore; 173 unit tests across 14 files, signed APK + emulator checks verified, and version bump to `1.7.0+15` (`e7710f8`, 2026-12-03)

### 1.6.1 (`1.6.1+14`)

- Fixed stale swapped and active-skipped reminder text: kept repeating weekly alarms (`2147483002..2147483015`) strictly on planned `RoutinePlan` text and used today-only override one-shots (`2147483102` Morning / `2147483103` Night, same Done/Snooze actions & payloads) via pure-Dart `RoutineNotificationActions.decideSlotSchedule(...)` while delaying today's weekly alarm to next week (`delayFirstFire: true`); cancelled override one-shots on Undo, Skip, Done (Today/widget/notification), Pause, Disable, and midnight rollover; removed the stale-text risk from `docs/RISKS.md`; 158 unit tests across 13 files, emulator T1–T4 verified, signed APK verified, and version bump to `1.6.1+14` (`b4531c0`, 2026-12-02)

### 1.6.0 (`1.6.0+13`)

- `AMPM-004`: Added single-day routine overrides for today only (**Skip tonight's/today's active**, **Skip this routine**, and Night-only **Swap tonight** to `Rest`, `Retinol`, `AHA`, or `Mask` night) with neutral inline banners and one-tap **Undo**, without editing `RoutinePlan` or `RoutineConfig`. Added pure-Dart `DayOverrideResolver` reusing `RoutineEngine.buildPmSteps`, Hive storage `am_pm_day_overrides` with 60-day pruning and corrupt-value preservation, streak-neutral History (`"Skipped by you"`), today-only reminder suppression (`delayFirstFire: true`) and Undo restore, home screen widget skipped/swapped rendering, optional `dayOverrides` in `schemaVersion: 1` backups (atomic 6-key restore), 151 passing unit tests across 13 files, signed APK + emulator verification, and version bump to `1.6.0+13` (postponing, automatic rescheduling of later nights, and skip-reason tags `AMPM-050` remain out of scope / backlog) (`3887186`, 2026-12-02)

### 1.5.1 (`1.5.1+12`)

- Fixed all four `1.5.0` notification-action verification defects: extracted the widget `MethodChannel` into local Android path plugin `packages/am_pm_widget_bridge` (`AmPmWidgetBridgePlugin`, registered via `GeneratedPluginRegistrant` on all engines) so killed-app notification **Done** refreshes the home widget immediately; added pure-Dart `NotificationActionCoordinator` (immediate sync ack, 5 s timeout, stable `actionId` deduplication, already-done write skip, serialized FIFO UI queue shared with live widget taps) and removed dead `reloadFromDisk()`/`reloadFromStorage()`; kept `activeChannel` across config changes and guarded `homeWidgetBackgroundEntryPoint` against dual-Hive opens via `IsolateNameServer`; corrected docs from `routine_snooze_15` to `routine_snooze`; added 8 coordinator tests (133 total), verified T1–T5 on `emulator-5554`, and bumped version to `1.5.1+12` (`79617e8`, 2026-12-02)

### 1.5.0 (`1.5.0+11`)

- `AMPM-006`: Added **Done** and **Snooze 15 min** actions to Morning and Night routine reminder notifications (reusing `routine:morning`/`routine:night` payloads, snooze IDs `2147483100`/`2147483101`, `ActionBroadcastReceiver` + `IsolateNameServer` live handoff and headless Hive fallback, automatic snooze cancellation on completion/pause/disable, 16 unit tests, emulator T1–T5 verified, and version bump to `1.5.0+11`; Skip remains gated on `AMPM-004`) (`83fa416`, 2026-12-02)
- `AMPM-031`: Validated `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`, and keystore existence) early on release tasks in `android/app/build.gradle`, added tracked `android/key.properties.example`, updated `docs/RELEASE.md`, fixed stale pause docs in `docs/ARCHITECTURE.md` and `docs/DEVELOPMENT.md`, and removed local paths from tracked files (2026-12-02)

### Documentation

- Added [Requirements](docs/REQUIREMENTS.md) covering scope, functional/non-functional requirements (`FR-001`..`FR-023`, `NFR-001`..`NFR-009`), light/dark screens, and code/test traceability (2026-12-02)
- Verified [Routine Rules](docs/ROUTINE_RULES.md) against `RoutineEngine` and added a warning decision table (2026-12-02)
- Added [Data Dictionary](docs/DATA_DICTIONARY.md) documenting all Hive keys, JSON shapes, corrupt backups, notification IDs, and widget `SharedPreferences` snapshot schema aligned with [Backup Format](docs/BACKUP_FORMAT.md) (2026-12-02)
- Added [Privacy](docs/PRIVACY.md) documenting local-only storage, network audit, Android permissions, unencrypted backup warnings, and data deletion (2026-12-02)
- Added [Risks](docs/RISKS.md) and [Test Report](docs/TEST_REPORT.md) with verified `1.4.1+10` automated results (`109` unit tests, `1` known analyzer `info`) and repeatable manual/emulator checklist (2026-12-02)
- `AMPM-034`: Refreshed light and dark emulator screenshots for Today, History, Routine, Shelf, Settings (including Routine & Backup), and Home Widget in `docs/screenshots/` (2026-12-02)

### 1.4.1 (`1.4.1+10`)

- `AMPM-029`: Surfaced Hive write failures across `SessionManager` and all notifiers with state rollback and one-shot save-error toasts, preserved corrupt startup payloads under `am_pm_corrupt_<name>_<timestamp>`, and made `BackupService.applyBackup` atomic with snapshot rollback before notification/widget updates (`9572d4a`, 2026-12-02)
- `AMPM-030`: Enforced unique integer product IDs in `1..2147482999` in `BackupCodec.decode`, fixed `SkinCareProduct.generateId` range/collision safety, added unit tests, and bumped version to `1.4.1+10` (`9572d4a`, 2026-12-02)

### 1.4.0 (`1.4.0+9`)

- `AMPM-002`: Added the History screen (`HistoryView`) opened from Today's header with a Monday-first month calendar (no calendar package), color-blind-safe status shapes (`Done`, `Partial`, `Missed`, `Paused`, `Empty`), outlined Today, non-selectable future days, read-only day bottom sheet, `StreakCalculator.longestStreak`, `HistoryCalendarBuilder`, unit tests, and version bump to `1.4.0+9` (`69b6c28`, 2026-12-02)

### 1.3.1 (`1.3.1+8`)

- Aligned Routine settings steppers, `RoutineConfig` validation, and `BackupCodec` with `RoutineEngine` limits (`0..3` retinol/AHA, `0..(7 - retinol - AHA)` dynamic mask ceiling with auto-clamp), added mask nights to the live preview, clamped stored `1.3.0` Hive configs on load, updated tests, and bumped version to `1.3.1+8` (`5a0dbf3`, 2026-12-02)

### 1.3.0 (`1.3.0+7`)

- `AMPM-003`: Added **Routine** frequency steppers (Retinol, AHA, Mask nights/week, `0..7`, defaults `2/1/1`) in Settings with `retinol + AHA <= 7` blocking, soft irritation note (`retinol > 4` or `AHA > 3`), live `RoutineEngine` preview, Reset to defaults, Hive persistence (`am_pm_routine_config`), optional `routineConfig` in `schemaVersion: 1` backups, unit & 288-combo engine regression tests, and version bump to `1.3.0+7` (`289b841`, 2026-12-02)

### 1.2.0 (`1.2.0+6`)

- `AMPM-001`: Added a resizable Android home screen widget (min 2×1) with one-tap **Done** check-off (live and headless background Hive writes), Morning/Night 15:00 switch, first 3 steps from `RoutineEngine`, light/dark theme sync, Today-tab tap routing, unit tests, and version bump to `1.2.0+6` (`0cd831f`, 2026-12-02)

### 1.1.2 (`1.1.2+5`)

- Fixed off-by-one expiry reminder validation (`isReminderValid`) by sharing `LocalNotificationService.computeExpiryFireTime` and `ExpiryReminder.period`, added boundary unit tests, and bumped version to `1.1.2+5` (`687d8aa`, 2026-12-02)

### 1.1.1 (`1.1.1+4`)

- `AMPM-027`: Requested `POST_NOTIFICATIONS` when saving an expiry reminder and after restoring a backup with reminders enabled, skipping the prompt when already granted and warning if denied (`70c2552`, 2026-12-01)
- `AMPM-028`: Re-armed weekly routine alarms after a reminder pause ends by scheduling delayed weekly alarms so reminders resume automatically without opening the app (`70c2552`, 2026-12-01)
- `AMPM-032`: Scheduled expiry reminders at `09:00` local time instead of `00:00` with unit tests and bumped version to `1.1.1+4` (`70c2552`, 2026-12-01)

### 1.1.0 (`1.1.0+3`)

- Untracked local agent files (`.agents/` and `AGENTS.md`) while keeping them on disk (`a5e886f`, 2026-12-01)
- Added `.agents` and `AGENTS.md` to `.gitignore` (`c457394`, 2026-12-01)
- Added project board (`BOARD.md`) (`5e0d3a6`, 2026-12-01)
- Version bump to `1.1.0+3` and offline JSON backup export and restore with `BackupCodec` (`schemaVersion: 1`), validation, tests, and `docs/BACKUP_FORMAT.md` (`ad2d6b2`, 2026-12-01)
- Ponytail agent instructions (`AGENTS.md`) and lean project skills (`55566c4`, 2026-11-28; untracked in `a5e886f`)
- Project documentation (`README.md`, `docs/ARCHITECTURE.md`, `docs/ROUTINE_RULES.md`, `docs/DEVELOPMENT.md`, `docs/CHANGELOG.md`), emulator screenshots, and Dart doc comments (`c50553e`, 2026-11-28)
- Repository directory cleanup, `docs/reports/CLEANUP_REPORT.md`, and mirrored `test/` layout (`afbe3d3`, 2026-11-28)

### 1.0.1 (`1.0.1+2`)

- Root `/` route fix for notification tap handling (`0c59044`, 2026-11-28)
- Version bump to `1.0.1+2` and split-per-ABI arm64 release guide (`d1eb060`, 2026-11-28)
- Vector AM/PM adaptive launcher icon and light/dark Android 12+ native splash; removed typing splash and `Orelega` font (`e11309d`, 2026-11-28)
- Dismissible first-run hint cards on Today and Shelf plus actives helper label (`e3a8269`, 2026-11-28)
- Pause reminders (`1`, `3`, `7`, `14` days + Resume) with streak protection and unit tests (`04d907e`, 2026-11-28)
- Notification taps open Today (routine) and Shelf (expiry) on warm and cold starts (`d5f3b44`, 2026-11-28)
- Renamed Reminders screen to Settings and added persisted `System`/`Light`/`Dark` theme switching (`d52450d`, 2026-11-28)
- Shelf search bar, sort chips (`Newest`, `Name A-Z`, `Type`, `Expiry soonest`), and Expires soon / Expired badges (`ac1474a`, 2026-11-28)
- Gradle cleanup for AGP 9 built-in Kotlin and new DSL; removed hardcoded JDK path; Android-only `.metadata` (`14c8ead`, 2026-11-28)
- Fixed Flutter/Dart deprecations (`withValues`, `ColorScheme.surface`, `AppBarTheme.backgroundColor`) (`bc27b42`, 2026-11-28)
- Removed dead `skincare_goals` feature, legacy notification helpers, unused routes, and unused SVGs (`0a52ff3`, 2026-11-28)

### 1.0.0 (`1.0.0+1`)

- Local release keystore signing config, R8/ProGuard keep rules, and initial `docs/RELEASE.md` (`45efcf7`, 2026-11-28)
- Daily Morning/Night routine reminders with `flutter_timezone` and Android exact-alarm & boot receivers (`5c41f54`, 2026-11-28)
- Today checklist, Hive persistence (`am_pm_daily_logs`), and consecutive-day `StreakCalculator` (`adfe4cf`, 2026-11-28)
- 3-tab bottom navigation (`Today`, `Routine`, `Shelf`) and weekly Routine screen (`baeed25`, 2026-11-28)
- Pure-Dart `RoutineEngine` (layering order, strong-active night separation, mask nights, warnings) and unit tests (`caba347`, 2026-11-28)
- Upgraded Shelf with stable product IDs, product type, use time, actives, edit sheet, and optional opened/expiry dates (`e8c52ac`, 2026-11-28)
- Added verification results to initial analysis report (`6d86b0e`, 2026-11-28)
- Renamed app and package from `skeen` to **AM/PM** (`52571be`, 2026-11-28)
- Removed unused legacy code and assets (`a73be9e`, 2026-11-28)
- Pre-cleanup audit snapshot and initial analysis report (`1bd06cc`, 2026-11-28)
- Stripped `skeen` fork to an offline Android-only base (`a978be4`, 2026-11-23)
- Initial baseline fork from `skeen` (`eb0994a`, 2026-11-23)

## Known issues and limitations

- **Android only:** iOS, web, and desktop targets have been removed (not planned; `AMPM-023`).
- **On-device storage in `1.20.0` (manual backups):** All personal data stays in local Hive storage (optional cloud sync/accounts `AMPM-020` is queued in Backlog); export a JSON backup from Settings before uninstalling or switching devices (see [README](README.md) and [Backup Format](docs/BACKUP_FORMAT.md)).

## Decisions log

| Date | Decision | Why |
|---|---|---|
| 2026-11-23 | Flutter and Android only | Personal phone target; cutting iOS, web, and desktop keeps maintenance and build overhead minimal. |
| 2026-11-23 | Fully offline — no server, accounts, or cloud sync | Privacy, zero hosting cost, and instant startup; offline JSON backup covers device transfers. |
| 2026-11-23 | Hive (`am_pm_local_cache`) for local storage | Already present in the `skeen` baseline and sufficient for small personal shelf/log datasets until a typed DB (`AMPM-014`) is warranted. |
| 2026-11-23 | Riverpod `2.6` and Navigator `1.0` | Keep the baseline's working state and routing stack instead of rewriting for marginal gain. |
| 2026-11-28 | Routine rules live in the app's own pure-Dart `RoutineEngine`, not generated by AI | Deterministic, offline, unit-testable, and safe from LLM hallucinations (see [Routine Rules](docs/ROUTINE_RULES.md)). |
| 2026-11-28 | Strong actives (retinol, AHA) are night-only and never on the same night | Conservative, irritation-safe default schedule enforced by `RoutineEngine`. |
| 2026-11-28 | Releases are signed with one personal keystore kept outside the repository | Keeps secrets out of git while guaranteeing every in-place APK upgrade uses the same signing key (preserving Hive data). |
| 2026-11-28 | Distribute as a sideloaded APK, no Play Store account | Personal app; avoids Play Console fees, review delays, and store compliance overhead. |
| 2026-11-28 | Third-party skill packs (36 skills + a rules file) were auto-installed without being asked and reverted; minimal local Ponytail rules were kept instead (see 2026-12-01). | Avoided unrequested skill bloat, extra agent quota cost, and review overhead (`55566c4`). |
| 2026-12-01 | Visual design direction is still undecided | Deferring visual overhaul (`AMPM-024`) until core features stabilize avoids redoing UI work. |
| 2026-12-01 | Ponytail skills and `AGENTS.md` are kept on disk for local use, gitignored and untracked. Other skills are installed only when the owner asks, one at a time. | Keeps repo history free of local agent tooling while preserving the local workflow and avoiding skill bloat. |
| 2026-12-02 | Home screen widget uses a native `AppWidgetProvider` + `MethodChannel` + `SharedPreferences` bridge instead of `home_widget` | `home_widget` 0.10.0 pulls in WorkManager/Glance, merging 3 disallowed permissions (`ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `FOREGROUND_SERVICE`) and a Flutter KGP deprecation warning; the native bridge adds zero dependencies and zero permissions. |
| 2026-12-02 | Product principles adopted: offline-first with no accounts; advanced modules optional so the core checklist stays fast; skin observations are descriptive, never medical; no guilt-based streak resets or shaming copy; shelf suggestions only point out routine gaps, never push purchases. | Keeps the expanded roadmap aligned with privacy, speed, safety, and non-commercial boundaries (recorded in [Requirements](docs/REQUIREMENTS.md)). |
| 2026-12-02 | Routine notification **Done** and **Snooze 15 min** reuse `routine:morning`/`routine:night` payloads, assign snooze IDs `2147483100`/`2147483101`, hand off to the live UI isolate via `IsolateNameServer` (with headless Hive fallback when killed), and re-arm the single weekly ID after **Done** dismisses it. | Preserves `1.4.1` notification compatibility, avoids new permissions/dependencies, keeps notification visible if Hive write fails, and works around `flutter_local_notifications` `cancel(id)` wiping next week's recurring alarm. |
| 2026-12-02 | Move `com.example.am_pm/widget` `MethodChannel` into local Android path plugin `packages/am_pm_widget_bridge` and coordinate live/headless notification actions through pure-Dart `NotificationActionCoordinator` (immediate sync ack, 5 s timeout, FIFO UI queue). | `GeneratedPluginRegistrant` attaches the widget channel to every Flutter engine (including `ActionBroadcastReceiver`'s headless engine) with zero pub.dev dependencies or permissions, while ack-first handoff and FIFO queuing prevent dual-Hive opens and duplicate writes. |
| 2026-12-02 | Single-day overrides (`AMPM-004`) live in a separate date-keyed Hive map (`am_pm_day_overrides`, pruned at 60 days) resolved at read time via `DayOverrideResolver` + `RoutineEngine.buildPmSteps`, leaving `RoutinePlan` and `RoutineConfig` immutable and using `delayFirstFire: true` to skip today's reminder while preserving weekly alarms. | Keeps the weekly schedule untouched, reuses every layering and Retinol/AHA separation rule without duplicating engine logic, avoids new permissions or dependencies, and stays backwards compatible in `schemaVersion: 1` backups. |
| 2026-12-02 | Keep weekly routine alarms (`2147483002..2147483015`) strictly on planned text and route today-only swaps (`swap_*`) and active skips (`skip_active`) through non-repeating override one-shots (`2147483102` Morning / `2147483103` Night) decided by pure `RoutineNotificationActions.decideSlotSchedule`. | Eliminates the `1.6.0` stale-text hazard where a swapped or active-skipped notification repeated next week if the app was not opened, while preserving **Done** / **Snooze 15 min** actions and adding zero permissions or dependencies. |
| 2026-12-03 | Layer `IrritationModeResolver` (`am_pm_irritation_mode`) before `DayOverrideResolver` without mutating `RoutineEngine`/`RoutinePlan`, cap 7-day gentle restart chronologically at 1st Retinol + 1st AHA night, and emit bounded mode one-shots (`2147483200..2147483273`, `<= 34` UI / `<= 48` max) only on affected strong-active occurrences. | Keeps the weekly plan intact on the Routine tab, respects existing single-day overrides, keeps total AlarmManager alarms far under Android OEM limits with zero new permissions/dependencies, and avoids touching `RoutineEngine`. |
| 2026-12-06 | Keep experience level (`AMPM-037`) derived via `experienceLevelFor(RoutineConfig)` with no new storage key, and apply optional retinol buffering (`AMPM-040`) through a single wrapper `RoutinePlanner` around `RoutineEngine.generate` / `RoutineEngine.buildPmSteps`. | Avoids schema bloat for presets while guaranteeing Routine, Today, swaps, date preview, widget, reminders, and weekly share text always see the exact same step order without modifying `RoutineEngine` internals. |
| 2026-12-06 | Keep `am_pm_minimal_mode` (`AMPM-049`) out of `schemaVersion: 1` backups as a UI-only preference (like hint flags) and keep `AMPM-055` to a single optional 1–5 `rating` reusing the existing 80-char `note` field. | `schemaVersion: 1` has no generic `settings` object, and both choices keep the backup schema and data model minimal without breaking backwards compatibility. |
| 2026-12-06 | Keep `AMPM-051` step wait timers strictly in-app (`StepTimerController` + `AmPmWidgetBridgePlugin.vibrateOnce` using existing `VIBRATE`), `AMPM-056` to a display-only `testing` boolean chip, and `AMPM-062` to 6 fixed descriptive tags on `DailyLogRecord`. | Delivers the core user workflows with zero new permissions, zero alarm/notification/engine churn, and backwards-compatible optional fields in `schemaVersion: 1` backups. |
| 2026-12-10 | Allow internet-connected features (`AMPM-018` Gemini-assisted features, `AMPM-019` online product lookup, `AMPM-020` cloud sync/accounts) and move them to Backlog | Owner expanded project scope beyond strict zero-network; core shelf, routine rules, checklist, and reminders remain offline-first, while `INTERNET` permission and `docs/PRIVACY.md` updates wait until the first network feature is built. |
| 2026-12-10 | Use `dart:io` `HttpClient` behind `lib/cores/network/http_json_client.dart` (HTTPS-only, `android:usesCleartextTraffic="false"`, 10 s timeout, 1 MB cap, no retry loop, zero third-party networking dependencies) and Open Beauty Facts `/cgi/search.pl` (ODbL v1.0) behind `ProductLookupProvider` for `AMPM-019`. | Live probe showed `skincare-api.herokuapp.com` is dead (HTTP 404) and Open Beauty Facts `/api/v2/search` ignores `search_terms`, whereas `/cgi/search.pl` returns real cosmetics + INCI results quickly; isolating `HttpClient` in `lib/cores/network/` with `network_guard_test.dart` guarantees the offline core cannot leak network calls. |
| 2026-12-12 | Implement `AMPM-021` (Weather & UV guidance) using Open-Meteo HTTPS with a user-chosen city and rounded (~1.1 km) area coordinates instead of Android GPS permissions, and migrate `lib/cores/cores.dart` to `material_ui: ^1.13.0` (`AMPM-036`). | Avoids adding `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION` permissions or new packages while keeping all network calls strictly user-triggered; `material_ui` removes the final `flutter analyze` `info` cleanly. |

## Release status

- **Current version:** `1.20.0` (`1.20.0+30`)
- **Files in `dist/`** (git-ignored; built via `tool/release.ps1 -Emulator`):
  - `dist/AM-PM-1.20.0-arm64.apk` — **install this on your arm64 phone** (`20,982,255` bytes, SHA-256 `9b97b0a2e0a1f8500b430bca8dbd366cb9fb9211ecf7d27f2df8052f39582567`)
  - `dist/AM-PM-1.20.0-x86_64.apk` — signed `x86_64` APK copied via `-Emulator` (`22,348,742` bytes, SHA-256 `be0bbde28ae0d5b800606b3434d047897e81e9e197e0e2ecf79c20d5e03194b8`)
- **Signing certificate SHA-256** (from [Release Guide](docs/RELEASE.md)):
  `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`
- **Install / upgrade command** (preserves local Hive data):
  ```powershell
  adb install -r dist\AM-PM-1.20.0-arm64.apk
  ```
- Full build and signature verification steps live in [docs/RELEASE.md](docs/RELEASE.md).

## How to update this board

- [ ] When a feature is finished, move its row to **Done** (under the target version) with the short commit hash and `YYYY-MM-DD` date.
- [ ] Update **Last updated**, **Current version**, **Current focus**, and the counts in **Status at a glance**.
- [ ] Add new ideas to **Backlog** using the next unused `AMPM-NNN` ID (never reuse an ID).
- [ ] Record any significant architectural, product, or process decision in the **Decisions log**.
