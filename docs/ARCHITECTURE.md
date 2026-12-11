# Architecture

- **Version:** `1.20.1` (`1.20.1+31`)
- **Last updated:** 2026-12-12

AM/PM is a single-module, offline-core Flutter application with optional on-demand HTTPS features (`AMPM-019` online product lookup via Open Beauty Facts, `AMPM-018` Gemini assist, and `AMPM-021` Weather & UV guidance via Open-Meteo), structured by feature under `lib/features/` with shared infrastructure under `lib/cores/` and root app wiring under `lib/app/`. All network I/O is isolated in `lib/cores/network/` and guarded by `test/cores/network/network_guard_test.dart` (allowing only `product_lookup_repository.dart`, `gemini_repository.dart`, and `weather_repository.dart`).

## 1. Project Structure

```text
lib/
├── main.dart                                                       # Entry point: awaits Setup.run(), launches ProviderScope(AmPmApp)
├── app/
│   ├── app.dart                                                    # App module barrel export
│   └── am_pm_app.dart                                              # Root ConsumerStatefulWidget (MaterialApp, themes, reminder/widget sync, action & tap listeners)
├── cores/
│   ├── cores.dart                                                  # Central barrel exporting Flutter Material and core constants/navigator/shared/utils/app
│   ├── constants/
│   │   ├── app_version.dart                                        # Single kAppVersion constant shared with BackupCodec and AboutView
│   │   ├── assets.dart                                             # Bundled asset path constants (Poppins font family)
│   │   ├── constants.dart                                          # Constants barrel export
│   │   ├── font_size.dart                                          # Responsive typography size constants (kfsTiny..kfsExtraLarge)
│   │   ├── palette.dart                                            # Shared color constants and legacy surface/text tokens
│   │   ├── theme.dart                                              # AmPmTheme (M3 Expressive light/dark/AMOLED palettes), AmPmShapes, AmPmMotion, AccentPalette, ThemeModeNotifier, ThemeOptionsNotifier
│   │   └── weights.dart                                            # FontWeight shorthand constants (w400..w700)
│   ├── navigator/
│   │   ├── app_router.dart                                         # Global navigatorKey for notification and widget routing
│   │   ├── error_route.dart                                        # Fallback screen for unknown named routes
│   │   ├── navigator.dart                                          # Navigator barrel export
│   │   └── route_generator.dart                                    # RouteGenerator mapping '/', '/nav_bar', and '/track_product'
│   ├── network/
│   │   ├── http_json_client.dart                                   # HttpJsonClient interface + HTTPS-only DartHttpJsonClient (getJson & postJson, 10 s default / 30 s Gemini timeout, 1 MB cap, no retries; NOT exported via cores.dart)
│   │   └── online_features_notifier.dart                           # OnlineFeaturesNotifier persisting am_pm_online_features (default ON, excluded from backups)
│   ├── shared/
│   │   ├── buttons.dart                                            # Reusable primary and bordered Button widget
│   │   ├── calendar_dropdown.dart                                  # Date picker field wrapper for opened/expiry/purchase dates
│   │   ├── dropdown_widget.dart                                    # Reusable DropdownWidget selector
│   │   ├── hint_tip_card.dart                                      # Dismissible first-run hint banner widget
│   │   ├── photo_unavailable_placeholder.dart                      # Neutral "Photo not available" placeholder for missing local photos
│   │   ├── scaffold_widget.dart                                    # BaseScaffold wrapper handling SafeArea, scroll, and padding
│   │   ├── shared.dart                                             # Shared widgets barrel export
│   │   ├── text_field_widget.dart                                  # Styled OutlineInputBorder TextFieldWidget
│   │   └── text_widget.dart                                        # Typography TextWidget wrapper respecting system text scaling
│   └── utils/
│       ├── extensions.dart                                         # DateTime, BuildContext, and String formatting helpers
│       ├── logger.dart                                             # AppLogger bounded 200-entry diagnostic ring buffer and log export
│       ├── notification_service.dart                               # LocalNotificationService (tz setup, routine/expiry channels, exact alarms, tap payloads)
│       ├── photo_storage_service.dart                              # Durable app-private <filesDir>/photos/ copy (<= 1600 px EXIF-stripped JPEG), delete, cache migration & orphan cleanup
│       ├── session_manager.dart                                    # Hive 'am_pm_local_cache' wrapper (KeyValueStore) with rollback and corrupt preservation
│       ├── setup.dart                                              # App startup bootstrap (Hive init, notification initialization, portrait lock)
│       ├── sizer.dart                                              # Screen spacing and scaling helpers (Sizers)
│       ├── toast.dart                                              # App toast / snackbar helper overlay
│       └── utils.dart                                              # Utilities barrel export
└── features/
    ├── features.dart                                               # Feature module barrel export
    ├── about/
    │   ├── about_view.dart                                         # Static AboutView (version, What's new, privacy summary, non-medical notice)
    │   ├── diagnostic_logs_view.dart                               # Local-only DiagnosticLogsView (level filter, copy, clear)
    │   └── whats_new.dart                                          # Version-keyed release notes bullets displayed in AboutView
    ├── backup/
    │   ├── backup.dart                                             # Backup module barrel export
    │   ├── data/
    │   │   └── backup_service.dart                                 # BackupService: JSON backup export/restore with atomic rollback and CSV history export
    │   └── domain/
    │       └── backup_codec.dart                                   # Pure-Dart BackupCodec (schemaVersion: 1 encode, strict decode, validation)
    ├── daily_log/
    │   ├── domain/
    │   │   ├── daily_log_record.dart                               # DailyLogRecord model, completion check, skip reasons, and skin check-in tags
    │   │   ├── history_calendar.dart                               # Pure-Dart HistoryCalendarBuilder (Monday-first grid, status precedence, stats)
    │   │   ├── history_csv_formatter.dart                          # Pure-Dart RFC 4180 CSV formatter (date,morning,night,status)
    │   │   ├── monthly_report.dart                                 # Pure-Dart MonthlyReportBuilder (AM/PM logs, Mon-Sun breakdown, usage, expiries)
    │   │   ├── skin_correlation.dart                               # Pure-Dart SkinCorrelationAnalyzer (1d/2d/3d observational check-in patterns)
    │   │   ├── skin_diary_entry.dart                               # SkinDiaryEntry model and fixed body-zone tags
    │   │   ├── step_timer.dart                                     # StepTimerController in-app wait countdown timer with finish callback
    │   │   ├── streak_calculator.dart                              # Pure-Dart StreakCalculator (current, longest, 7/30/100-day milestones)
    │   │   └── tonight_decision.dart                               # Pure-Dart TonightDecisionBuilder explaining tonight's routine and reasons
    │   └── presentation/
    │       ├── daily_log_view.dart                                 # Today tab UI (AM/PM checklists, step timers, check-in, Minimal mode, overrides)
    │       ├── history_view.dart                                   # History calendar screen, day detail sheet, Monthly report, and Check-in patterns
    │       ├── skin_diary_view.dart                                # Local-only SkinDiaryView with photo picker, zone tags, and before/after slider
    │       └── notifiers/
    │           ├── daily_log_notifier.dart                         # DailyLogNotifier persisting daily logs and cancelling completed slot alarms
    │           └── skin_diary_notifier.dart                        # SkinDiaryNotifier persisting am_pm_skin_diary entries with rollback
    ├── gemini/
    │   ├── data/
    │   │   ├── gemini_key_store.dart                               # Encrypted local API key store (flutter_secure_storage / Android Keystore, excluded from backups)
    │   │   ├── gemini_repository.dart                              # Sole Gemini caller of http_json_client.dart (x-goog-api-key header, 30 s timeout, no retries)
    │   │   └── label_image_service.dart                            # System image picker + native prepareLabelImage (<= 1280 px JPEG, EXIF stripped)
    │   ├── domain/
    │   │   ├── gemini_config.dart                                  # Single source of truth for Gemini model (gemini-3.5-flash-lite), endpoints, disclaimer & error messages
    │   │   └── gemini_models.dart                                  # GeminiSanitizer (cap 40, control/bidi strip), JSON schema validation & request builders
    │   └── presentation/
    │       ├── notifiers/
    │       │   └── gemini_settings_notifier.dart                   # GeminiSettingsNotifier (enabled/consent Hive bools, hasKey only — never exposes raw key)
    │       └── widgets/
    │           ├── gemini_consent_dialog.dart                      # Mandatory first-use consent dialog citing https://ai.google.dev/gemini-api/terms
    │           ├── gemini_results_sheets.dart                      # Read-only IngredientExplainSheet & editable ScanLabelReviewSheet with mandatory disclaimer
    │           ├── gemini_send_preview_dialog.dart                 # Exact send preview (ingredient text or resized EXIF-stripped JPEG) with Send / Cancel
    │           └── gemini_settings_section.dart                    # Settings > Online > Gemini assist switch + masked API key Save/Test/Remove UI
    ├── nav_bar/
    │   ├── nav_bar.dart                                            # Navigation bar module barrel export
    │   ├── nav_bar_notifier.dart                                   # NavBarNotifier managing active tab index (0 Today, 1 Routine, 2 Shelf)
    │   └── nav_bar_view.dart                                       # Root M3 NavigationBar shell hosting Today, Routine, and Shelf tabs
    ├── onboarding/
    │   ├── domain/
    │   │   └── demo_data.dart                                      # buildDemoShelf() returning a 6-product sample shelf for onboarding
    │   └── presentation/
    │       └── onboarding_wizard_view.dart                         # OnboardingWizardView (experience preset, reminder times, optional demo shelf)
    ├── reminders/
    │   ├── reminders.dart                                          # Reminders module barrel export
    │   ├── data/
    │   │   ├── routine_notification_action_handler.dart            # Headless ActionBroadcastReceiver entrypoint for notification Done and Snooze
    │   │   └── routine_reminder_service.dart                       # RoutineReminderService scheduling/cancelling 14 weekly alarms, nudges, and overrides
    │   ├── domain/
    │   │   ├── notification_action_coordinator.dart                # Live UI ack-first handoff vs headless fallback coordinator with FIFO queue
    │   │   ├── reminder_message_builder.dart                       # Weekly AM/PM ID mapping (2147483002..2147483015) and notification text formatting
    │   │   ├── reminder_settings.dart                              # ReminderSettings & ReminderTime models (pause, weekend times, quiet hours, nudges)
    │   │   └── routine_notification_actions.dart                   # Pure-Dart action parsing, snooze/override/nudge ID allocation, and slot scheduling
    │   └── presentation/
    │       ├── notifiers/
    │       │   └── reminder_settings_notifier.dart                 # ReminderSettingsNotifier persisting am_pm_reminder_settings and requesting permission
    │       └── views/
    │           └── reminders_view.dart                             # Settings screen (reminders, nudges, quiet hours, Routine, Appearance, Backup, guides)
    ├── routine/
    │   ├── routine.dart                                            # Routine module barrel export
    │   ├── domain/
    │   │   ├── active_rules.dart                                   # Pure-Dart ActiveRuleEvaluator and kActiveCompatibilityRules matrix
    │   │   ├── day_override.dart                                   # Single-day SlotOverride models and DayOverrideResolver
    │   │   ├── irritation_mode.dart                                # IrritationMode model and IrritationModeResolver (Recovery & gentle restart)
    │   │   ├── product_alternatives.dart                           # ProductAlternativesFinder suggesting compatible shelf replacements
    │   │   ├── retinol_ramp_up.dart                                # Confirm-only RetinolRampUp model and readiness logic
    │   │   ├── routine_date_preview.dart                           # Read-only future date preview helper (today..today+60)
    │   │   ├── routine_engine.dart                                 # Core pure-Dart RoutineEngine (layering order, Retinol/AHA separation, warnings)
    │   │   ├── routine_models.dart                                 # RoutineConfig, RoutinePlan, RoutineStep, and experience presets
    │   │   ├── routine_planner.dart                                # Single production RoutinePlanner wrapper applying buffer, pinning, and locks
    │   │   ├── routine_template.dart                               # Built-in and custom RoutineTemplate presets
    │   │   ├── travel_mode.dart                                    # TravelMode model, essentials filter, and carry-on liquid packing check
    │   │   ├── weekly_plan_formatter.dart                          # Plain-text Monday-Sunday weekly plan formatter for sharing
    │   │   └── zone_routine.dart                                   # ZoneRoutineAnalyzer tracking cross-zone actives across BodyZone values
    │   └── presentation/
    │       ├── notifiers/
    │       │   ├── day_overrides_notifier.dart                     # DayOverridesNotifier persisting single-day overrides with 60-day pruning
    │       │   ├── irritation_mode_notifier.dart                   # IrritationModeNotifier persisting active irritation windows with rollback
    │       │   ├── minimal_mode_notifier.dart                      # MinimalModeNotifier persisting Today Minimal mode switch
    │       │   ├── retinol_ramp_up_notifier.dart                   # RetinolRampUpNotifier persisting ramp-up confirmation state
    │       │   ├── routine_config_notifier.dart                    # RoutineConfigNotifier persisting retinol/AHA/mask/buffer settings
    │       │   ├── routine_templates_notifier.dart                 # RoutineTemplatesNotifier persisting custom routine presets
    │       │   └── travel_mode_notifier.dart                       # TravelModeNotifier persisting trip date range and mode toggle
    │       ├── providers/
    │       │   └── routine_plan_provider.dart                      # Riverpod provider recomputing RoutinePlan via RoutinePlanner
    │       ├── views/
    │       │   ├── routine_templates_view.dart                     # RoutineTemplatesView for browsing, applying, saving, and deleting presets
    │       │   ├── routine_view.dart                               # Routine tab UI (weekly AM/PM plan, date preview, active guidelines, zones, share)
    │       │   └── travel_mode_view.dart                           # TravelModeView configuring trip dates and checking 100ml/1000ml carry-on limits
    │       └── widgets/
    │           └── irritation_mode_sheet.dart                      # Bottom sheet for starting, adjusting, or ending Irritation Mode
    ├── track_product/
    │   ├── track_product.dart                                      # Track product module barrel export
    │   ├── data/
    │   │   └── product_lookup_repository.dart                      # OpenBeautyFactsLookupProvider (one of three allowed callers of http_json_client.dart outside lib/cores/network/)
    │   ├── domain/
    │   │   ├── actives_overview.dart                               # Pure-Dart shelf actives count, duplicates, and weekly exposure summary
    │   │   ├── avoid_list.dart                                     # AvoidListRules validation and substring matching
    │   │   ├── ingredient_dictionary.dart                          # Offline INCI/alias IngredientDictionary with confidence scoring
    │   │   ├── ingredient_guide.dart                               # Bundled IngredientGuide entries and search helper
    │   │   ├── pao_date.dart                                       # Pure PAO month choices and addMonthsClamped leap/month-end math
    │   │   ├── product_catalog.dart                                # Bundled 46-item offline ProductCatalog for form autocomplete
    │   │   ├── product_lookup.dart                                 # ProductLookupProvider interface, OnlineProductResult sanitization, and lookup exceptions
    │   │   ├── purchase_checker.dart                               # Pure-Dart PurchaseChecker (overlap, avoid list, active interaction analysis)
    │   │   ├── shelf_gap_analyzer.dart                             # Pure-Dart ShelfGapAnalyzer detecting missing SPF/cleanser/moisturizer
    │   │   ├── entities/
    │   │   │   └── expiry_reminder.dart                            # ExpiryReminder enum (1 week, 2 weeks, 1 month before)
    │   │   └── models/
    │   │       └── skincare_product.dart                           # SkinCareProduct model (enums, BodyZone, pinning, PAO, price, JSON, ID generation)
    │   └── presentation/
    │       ├── notifiers/
    │       │   ├── avoid_list_notifier.dart                        # AvoidListNotifier persisting user avoid list entries
    │       │   ├── currency_label_notifier.dart                    # CurrencyLabelNotifier persisting user price currency label
    │       │   ├── ingredient_notes_notifier.dart                  # IngredientNotesNotifier persisting per-ingredient guide notes
    │       │   ├── skin_product_notifier.dart                      # ProductNotifier managing shelf CRUD and expiry alarm scheduling
    │       │   └── wishlist_notifier.dart                          # WishlistNotifier persisting wishlist items
    │       └── ui/
    │           ├── components/
    │           │   ├── add_product_bm.dart                         # Add/Edit Product bottom sheet (Find online, catalog autocomplete, INCI paste, PAO, pinning)
    │           │   └── online_lookup_sheet.dart                    # OnlineLookupSheet modal (search, results up to 20, offline/error states, OBF credit)
    │           └── views/
    │               ├── avoid_list_view.dart                        # AvoidListView managing Settings > Ingredients to avoid
    │               ├── ingredient_guide_view.dart                  # IngredientGuideView searchable offline guide with personal notes
    │               ├── track_product_view.dart                     # Shelf tab UI (search, sort, status filters, gaps, actives overview, Empty... sheet)
    │               └── wishlist_checker_view.dart                  # WishlistCheckerView ('What if I buy this?' checker & wishlist management)
    ├── weather/
    │   ├── data/
    │   │   └── weather_repository.dart                             # OpenMeteoWeatherRepository (third allowed caller of http_json_client.dart; rounded ~1.1 km coords, zero GPS permissions)
    │   ├── domain/
    │   │   └── weather_models.dart                                 # WeatherLocation, WeatherSnapshot, WeatherGuidanceBuilder (UV/humidity bands, non-medical disclaimer)
    │   └── presentation/
    │       ├── notifiers/
    │       │   └── weather_notifier.dart                           # WeatherNotifier persisting am_pm_weather_uv (excluded from backups)
    │       └── widgets/
    │           ├── today_weather_card.dart                         # TodayWeatherCard showing user-triggered UV/humidity tips (hidden when OFF or Minimal mode)
    │           └── weather_settings_section.dart                   # Settings > Online > Weather & UV guidance switch & city picker
    └── widget/
        ├── widget.dart                                             # Widget module barrel export
        ├── data/
        │   └── home_widget_service.dart                            # HomeWidgetService MethodChannel bridge, background Done entrypoint, Android settings/calendar intents
        └── domain/
            └── widget_summary.dart                                 # Pure-Dart WidgetSummaryBuilder (15:00 cutoff, top 3 steps, streak, expiring soon, markSlotDone)

test/                                                               # Mirrored Dart unit, interactive flow, and 2.0× widget test suites (see docs/TEST_REPORT.md for counts)
├── cores/                                                          # Shared core tests (network client/guard/switch, theme options, logger, notifications, safe storage)
└── features/                                                       # Feature unit & widget tests (about, backup, daily_log, gemini, onboarding, reminders, routine, track_product, widget)

.github/                                                            # CI workflows
└── workflows/
    └── ci.yml                                                      # GitHub Actions CI (Flutter 3.50.1: pub get, analyze, test, debug APK)

packages/                                                           # Local path plugins bundled in-repo (zero network/extra permissions)
└── am_pm_widget_bridge/                                            # Android plugin exposing MethodChannel('com.example.am_pm/widget') across all FlutterEngines

tool/                                                               # Local developer & release automation scripts
└── release.ps1                                                     # Signed split-ABI release, version sync, analyzer/test gate, apksigner & permission verifier

docs/                                                               # Architecture, requirements, rules, schemas, reports, and emulator screenshots
├── ARCHITECTURE.md                                                 # Project structure, Riverpod graph, Hive keys, models, and notification/widget design
├── BACKUP_FORMAT.md                                                # Offline JSON backup schemaVersion: 1 specification
├── CHANGELOG.md                                                    # Release history generated from git log
├── DATA_DICTIONARY.md                                              # Hive storage keys, notification ID ranges, and widget snapshot schema
├── DEVELOPMENT.md                                                  # Local environment setup, build/test commands, and commit conventions
├── PRIVACY.md                                                      # Offline storage guarantees, Android permissions audit, and data deletion
├── RELEASE.md                                                      # Keystore signing, split-ABI release builds, and adb upgrade guide
├── REQUIREMENTS.md                                                 # Scope, functional/non-functional requirements, and traceability
├── ROUTINE_RULES.md                                                # Plain-language RoutineEngine specification and warning rules
├── RISKS.md                                                        # Technical, platform, and operational risks with mitigations
├── TEST_REPORT.md                                                  # Automated test results by file and repeatable emulator/device checklist
├── reports/                                                        # Historical audit and cleanup reports
└── screenshots/                                                    # Light and dark emulator screenshots for README/docs

android/                                                            # Android host project (Gradle, AGP 9 built-in Kotlin, manifest, native widget/tile receivers)
├── app/                                                            # Main Android app module (build.gradle, ProGuard rules, Kotlin widgets/tile, manifests, resources)
├── gradle/                                                         # Gradle wrapper distribution metadata
├── build.gradle                                                    # Top-level Android Gradle configuration
├── settings.gradle                                                 # Gradle project & Flutter plugin loader settings
├── gradle.properties                                               # JVM & AndroidX build flags
├── key.properties.example                                          # Template for local release signing configuration (real key.properties is git-ignored)
├── gradlew                                                         # Gradle wrapper script (Unix)
└── gradlew.bat                                                     # Gradle wrapper script (Windows)
```

## 2. State Management (Riverpod)

All state is managed with `flutter_riverpod` (`^2.6.1`). The dependency graph is acyclic:

| Provider | Type | Watches / Reads | Purpose |
|---|---|---|---|
| `sessionManagerProvider` | `Provider<SessionManager>` | — | Wraps the open Hive box `am_pm_local_cache`. |
| `notificationServiceProvider` | `Provider<LocalNotificationService>` | `Setup.notificationService` | Exposes the single initialized notification service instance. |
| `themeModeProvider` | `StateNotifierProvider<ThemeModeNotifier, ThemeMode>` | watches `sessionManagerProvider` | Holds and persists `ThemeMode` (`system`, `light`, `dark`). |
| `themeOptionsProvider` | `StateNotifierProvider<ThemeOptionsNotifier, ThemeOptions>` | reads `sessionManagerProvider` | Holds and persists M3 Expressive appearance preferences (`am_pm_theme_options`: pure-black AMOLED dark mode & 5 accent color seeds, excluded from backups). |
| `navNotifier` | `NotifierProvider<NavBarNotifier, int>` | reads `Setup.notificationService` on build | Active bottom-nav tab index (`0` Today, `1` Routine, `2` Shelf). |
| `skinCareProductProvider` | `StateNotifierProvider<ProductNotifier, List<SkinCareProduct>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Product shelf CRUD, Hive persistence, and expiry notification scheduling. |
| `currencyLabelProvider` | `StateNotifierProvider<CurrencyLabelNotifier, String>` | reads `sessionManagerProvider` | Persists the free-form currency label (`am_pm_currency_label`, default `RM`, max 10 chars, excluded from backups). |
| `avoidListProvider` | `StateNotifierProvider<AvoidListNotifier, List<String>>` | reads `sessionManagerProvider` | Persists user-defined ingredients to avoid (`am_pm_avoid_list`, up to 20 entries, max 40 chars each, included in backups). |
| `ingredientNotesProvider` | `StateNotifierProvider<IngredientNotesNotifier, Map<String, String>>` | reads `sessionManagerProvider` | Persists personal notes per Ingredient guide entry (`am_pm_ingredient_notes`, max 200 chars each, included in backups). |
| `wishlistProvider` | `StateNotifierProvider<WishlistNotifier, List<WishlistItem>>` | reads `sessionManagerProvider` | Persists offline wishlist items (`am_pm_wishlist`, max 50 items, included in backups). |
| `routineConfigProvider` | `StateNotifierProvider<RoutineConfigNotifier, RoutineConfig>` | reads `sessionManagerProvider` | Persists weekly retinol (`0..3`), AHA (`0..3`), mask (`0..(7 - retinol - AHA)`), and optional `bufferRetinol` (`am_pm_routine_config`); derives experience level via `experienceLevelFor`. |
| `routineTemplatesProvider` | `StateNotifierProvider<RoutineTemplatesNotifier, List<RoutineTemplate>>` | reads `sessionManagerProvider` | Exposes 3 built-in presets plus user-saved custom templates (`am_pm_routine_templates`, max 20 custom, included in backups). |
| `retinolRampUpProvider` | `StateNotifierProvider<RetinolRampUpNotifier, RetinolRampUp?>` | reads `sessionManagerProvider` | Persists confirm-only retinol ramp-up state (`am_pm_retinol_ramp_up`, device-local). |
| `travelModeProvider` | `StateNotifierProvider<TravelModeNotifier, TravelMode?>` | reads `sessionManagerProvider` | Persists travel mode trip range and carry-on check flag (`am_pm_travel_mode`, device-local). |
| `minimalModeProvider` | `StateNotifierProvider<MinimalModeNotifier, bool>` | reads `sessionManagerProvider` | Persists the Today Minimal mode switch (`am_pm_minimal_mode`, default `false`, excluded from backups, reset to `false` by Reset to defaults). |
| `routinePlanProvider` | `Provider<RoutinePlan>` | watches `skinCareProductProvider`, `routineConfigProvider` | Recomputes the 7-day `RoutinePlan` via `RoutinePlanner.generate` (Face-zone filtering + `RoutineEngine.generate` + `applyPinningAndOrderLocks` + `applyRetinolBuffer`) whenever the shelf or routine config changes (and when invalidated at midnight). |
| `dayOverridesProvider` | `StateNotifierProvider<DayOverridesNotifier, Map<String, DaySlotOverrides>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Persists per-date, per-slot single-day overrides (`am_pm_day_overrides`), prunes entries older than 60 days on load, drops pre-existing strong swaps when Irritation Mode starts, and cancels pending snoozes, override one-shots, follow-up nudges, and day-0 irritation one-shots on today's skip or undo. |
| `irritationModeProvider` | `StateNotifierProvider<IrritationModeNotifier, IrritationMode?>` | reads `sessionManagerProvider` | Persists `IrritationMode` (`am_pm_irritation_mode`), auto-clears expired windows on load/midnight refresh, and supports persist-before-mutate `start` / `endEarly`. |
| `dailyLogProvider` | `StateNotifierProvider<DailyLogNotifier, Map<String, DailyLogRecord>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Stores daily checked product IDs, skip reasons, skin check-in tags, and completion flags keyed by `"yyyy-MM-dd"`; cancels pending snooze, override one-shot, follow-up nudge, evening streak prompt, and day-0 irritation one-shot alarms when today's slot completes. |
| `skinDiaryProvider` | `StateNotifierProvider<SkinDiaryNotifier, List<SkinDiaryEntry>>` | reads `sessionManagerProvider` | Persists local-only skin diary entries (`am_pm_skin_diary`, max 200 entries, metadata included in backups). |
| `routineReminderServiceProvider` | `Provider<RoutineReminderService>` | reads `notificationServiceProvider` | Serializes canceling and scheduling the 14 weekday routine alarms, today-only override one-shots, 30-min follow-up nudges, sunscreen reapply, evening streak check-in, and bounded irritation-mode / gentle-restart one-shots. |
| `reminderSettingsProvider` | `StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Morning/Night enable flags and times, weekend times, quiet hours, follow-up nudges, sunscreen reapply, evening streak check-in, and pause windows (`pausedUntil`, `pausedDates`). |
| `reminderSchedulerProvider` | `Provider<void>` | watches `reminderSettingsProvider`, `skinCareProductProvider`, `routineConfigProvider`, `routinePlanProvider`, `dayOverridesProvider`, `irritationModeProvider`; reads `routineReminderServiceProvider`, `dailyLogProvider` | Side-effect provider watched in `AmPmApp.build` that calls `RoutineReminderService.reschedule(...)` with active Irritation Mode, today's override, effective routine, and slot-done flags. |
| `lastBackupProvider` | `StateNotifierProvider<LastBackupNotifier, DateTime?>` | reads `sessionManagerProvider` | Stores and displays the timestamp of the last successful backup share (`am_pm_last_backup_at`). |
| `backupServiceProvider` | `Provider<BackupService>` | receives `Ref` | Exports JSON backups (13 `data` sections) and UTF-8 CSV history (`HistoryCsvFormatter`) to cache + share sheet; picks, validates, and atomically restores 12 Hive keys (snapshot + rollback on write failure) before refreshing alarms and the home screen widgets. |
| `httpJsonClientProvider` | `Provider<HttpJsonClient>` | — | Exposes the HTTPS-only `DartHttpJsonClient` (`dart:io` `HttpClient`) so repositories can be faked cleanly in tests. |
| `onlineFeaturesProvider` | `StateNotifierProvider<OnlineFeaturesNotifier, bool>` | reads `sessionManagerProvider` | Persists Settings -> **Online features** (`am_pm_online_features`, default `true`, excluded from backups, reset to `true` on defaults). |
| `productLookupProvider` | `Provider<ProductLookupProvider>` | reads `httpJsonClientProvider` | Exposes `OpenBeautyFactsLookupProvider` for `OnlineLookupSheet` (one of three allowed feature callers of `httpJsonClientProvider`). |
| `geminiRepositoryProvider` | `Provider<GeminiRepository>` | reads `httpJsonClientProvider` | Exposes `GeminiRepository` for optional `Explain ingredients` / `Scan label` calls with the user's own API key. |
| `weatherProvider` | `StateNotifierProvider<WeatherNotifier, WeatherState>` | reads `sessionManagerProvider`, `weatherRepositoryProvider` | Persists opt-in Weather & UV settings/location/cache (`am_pm_weather_uv`, excluded from backups) and fetches Open-Meteo forecasts on demand. |
| `photoStorageServiceProvider` | `Provider<PhotoStorageService>` | — | Copies picked photos to durable `<filesDir>/photos/` (`<= 1600 px` EXIF-stripped JPEG), deletes managed files on removal, migrates legacy cache paths on startup, and cleans orphan files. |
| `homeWidgetServiceProvider` | `Provider<HomeWidgetService>` | `HomeWidgetService.instance` | Bridges Flutter and Android's `RoutineWidgetProvider` / `StreakWidgetProvider` / `ExpiringSoonWidgetProvider` / `AmPmWidgetBridgePlugin` over `MethodChannel('com.example.am_pm/widget')`, including opening Android's notification channel settings (`am_pm_reminders`) and `CalendarContract` `ACTION_INSERT` expiry intents. |
| `widgetSyncProvider` | `Provider<void>` | watches `skinCareProductProvider`, `routineConfigProvider`, `routinePlanProvider`, `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, `themeModeProvider`; reads `homeWidgetServiceProvider` | Side-effect provider watched in `AmPmApp.build` that pushes an updated daily JSON snapshot (including `streakText` and `expiringSoonText`) to Android `SharedPreferences` and refreshes all widget providers. |

UI bindings:
- `AmPmApp` watches `themeModeProvider`, `themeOptionsProvider`, `reminderSchedulerProvider`, and `widgetSyncProvider`, and reads `dayOverridesProvider` and `irritationModeProvider` when handling live widget/notification actions.
- `NavBarView` watches `navNotifier`.
- `DailyLogView` watches `skinCareProductProvider`, `routinePlanProvider`, `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, `minimalModeProvider`, and `travelModeProvider`, and listens to `navNotifier`.
- `HistoryView` (pushed from Today's header) watches `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, `skinCareProductProvider`, and `routinePlanProvider`, rendering monthly views, **Monthly report**, and **Check-in patterns** in-memory and pushing `SkinDiaryView`.
- `RoutineView` watches `skinCareProductProvider`, `routinePlanProvider`, `routineConfigProvider`, `dayOverridesProvider`, and `irritationModeProvider`, formats `routinePlanProvider` via `formatWeeklyPlan` for the app bar share action, surfaces `ActiveRuleEvaluator` guidelines and `ZoneRoutineAnalyzer` body zones, and computes read-only date previews via `previewRoutineFor`.
- `TrackProductView` watches `skinCareProductProvider`, `currencyLabelProvider`, and `routinePlanProvider` (for collapsible **Routine gaps** and **Actives overview** cards), pushes `WishlistCheckerView`, and exposes **Empty...** quick actions and calendar expiry intents. `AddProductBottomSheet` watches `onlineFeaturesProvider` to show/hide **Find online**, and `OnlineLookupSheet` reads `productLookupProvider`.
- `RemindersView` (Settings) watches `reminderSettingsProvider`, `routineConfigProvider`, `routinePlanProvider`, `retinolRampUpProvider`, `travelModeProvider`, `minimalModeProvider`, `currencyLabelProvider`, `avoidListProvider`, `irritationModeProvider`, `themeModeProvider`, `themeOptionsProvider`, `onlineFeaturesProvider`, and `lastBackupProvider`, and pushes `AboutView` (-> `DiagnosticLogsView`), `AvoidListView`, `IngredientGuideView`, `RoutineTemplatesView`, `TravelModeView`, and `OnboardingWizardView`.

## 3. Local Storage (Hive)

All persisted data lives in a single Hive box named **`am_pm_local_cache`** (opened in `Setup.run()` and accessed through `SessionManager`). Every key is prefixed with `am_pm_` (see [DATA_DICTIONARY.md](DATA_DICTIONARY.md) for full field-by-field validation limits):

| Hive Key | Dart Type Stored | Owner | JSON / Value Shape |
|---|---|---|---|
| `am_pm_products_list` | `String` (JSON array) | `ProductNotifier` | Product objects (`id`, `name`, `type`, `useTime`, `actives`, plus optional dates, `expiryReminder`, `note`, `rating`, `waitMinutes`, `testing`, `status`, `priceCents`, `purchasedOn`, `concentration`, `paoMonths`, `pinnedWeekdays`, `stepOrderLock`, `volumeMl`, `emptyCount`, `photoPath`, `zone`) |
| `am_pm_daily_logs` | `String` (JSON object) | `DailyLogNotifier` | `{"2026-11-28": {"am": [1, 4, 5, 6], "pm": [1, 3, 4, 5], "done": true, "skipReason": "Tired", "skinCheckIn": ["Calm", "Dry"]}}` |
| `am_pm_reminder_settings` | `String` (JSON object) | `ReminderSettingsNotifier` | Morning/Night flags & times, optional weekend times, quiet hours, follow-up nudge, sunscreen reapply, evening streak check-in, `pausedUntil`, and `pausedDates` |
| `am_pm_routine_config` | `String` (JSON object) | `RoutineConfigNotifier` | `{"retinolNights": 2, "ahaNights": 1, "maskNights": 1, "bufferRetinol": false}` |
| `am_pm_day_overrides` | `String` (JSON object) | `DayOverridesNotifier` | `{"2026-12-02": {"morning": "skip_slot", "night": "swap_retinol"}}` (pruned after 60 days on load) |
| `am_pm_irritation_mode` | `String` (JSON object) | `IrritationModeNotifier` | `{"startDate": "2026-12-03", "endDate": "2026-12-09", "severity": "moderate", "gentleRestart": true}` (expired modes cleared on load) |
| `am_pm_avoid_list` | `String` (JSON array) | `AvoidListNotifier` | `["fragrance", "essential oil"]` (deleted when empty; max 20 entries × 40 chars) |
| `am_pm_skin_diary` | `String` (JSON array) | `SkinDiaryNotifier` | Local-only skin diary entries (`id`, `date`, optional `photoPath`, `zones`, `note`; max 200 entries; metadata included in backups) |
| `am_pm_wishlist` | `String` (JSON array) | `WishlistNotifier` | Offline wishlist items (`id`, `name`, `type`, `useTime`, `actives`, optional `ingredientsText`; max 50 items; included in backups) |
| `am_pm_routine_templates` | `String` (JSON array) | `RoutineTemplatesNotifier` | User-saved custom `RoutineTemplate` presets (max 20 custom; included in backups) |
| `am_pm_ingredient_notes` | `String` (JSON object) | `IngredientNotesNotifier` | `{"retinol": "Start slow"}` (deleted when empty; max 200 chars per entry; included in backups) |
| `am_pm_theme_mode` | `String` | `ThemeModeNotifier` | `"system"`, `"light"`, or `"dark"` (legacy `bool` tolerated on read) |
| `am_pm_theme_options` | `String` (JSON object) | `ThemeOptionsNotifier` | `{"amoledDark": false, "accent": "rose"}` (UI-only, excluded from backups) |
| `am_pm_minimal_mode` | `bool` | `MinimalModeNotifier` | `true` for Today minimal layout (UI-only, excluded from backups) |
| `am_pm_currency_label` | `String` | `CurrencyLabelNotifier` | Free-form currency label for Shelf prices (default `"RM"`, max 10 chars; UI-only, excluded from backups) |
| `am_pm_retinol_ramp_up` | `String` (JSON object) | `RetinolRampUpNotifier` | `{"startDate": "2026-12-01", "currentNights": 1}` (device-local, excluded from backups) |
| `am_pm_travel_mode` | `String` (JSON object) | `TravelModeNotifier` | `{"startDate": "...", "endDate": "...", "checkCarryOnVolume": true}` (device-local, excluded from backups) |
| `am_pm_onboarding_completed` | `bool` | `OnboardingWizardView` | `true` once onboarding wizard is completed or skipped |
| `am_pm_demo_mode_active` | `bool` | `OnboardingWizardView` | `true` while sample demo shelf is active (triggers backup confirmation guard in Settings) |
| `am_pm_hint_today_dismissed` | `bool` | `DailyLogView` | `true` once the Today first-run tip card has been dismissed |
| `am_pm_hint_shelf_dismissed` | `bool` | `TrackProductView` | `true` once the Shelf first-run tip card has been dismissed |
| `am_pm_last_backup_at` | `String` | `LastBackupNotifier` | ISO-8601 timestamp saved after a successful backup export share (excluded from exported JSON) |
| `am_pm_corrupt_<name>_<ts>` | `String` | `SessionManager` | Raw undecodable payload preserved on startup decode failure (latest 1 copy per `<name>`) so subsequent edits never silently overwrite corrupt data |

Storage writes in `SessionManager` (backed by the minimal `KeyValueStore` interface) rethrow on failure. Every notifier persists before updating in-memory state (or rolls back to storage on error) and returns a failure result so UI callers display `"Could not save changes. Please try again."` once per failed action.

## 4. Data Models

### `SkinCareProduct` (`lib/features/track_product/domain/models/skincare_product.dart`)
- `id` (`int`): unique integer in `1..2147482999` (`2147483000` and above are reserved for routine reminders) generated via `SkinCareProduct.generateId(existingIds: ...)` and enforced by `BackupCodec.decode`.
- `name` (`String`): display name (required).
- `type` (`ProductType`): `cleanser`, `toner`, `serum`, `treatment`, `moisturizer`, `sunscreen`, `mask` (JSON default on missing/unknown: `serum`).
- `useTime` (`UseTime`): `am`, `pm`, `both` (JSON default: `both`).
- `actives` (`Set<ActiveIngredient>`): `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`, `azelaicAcid`, `vitaminC`, `bha`, `benzoylPeroxide`, `tranexamicAcid`.
- `openedDate` (`DateTime?`), `expiryDate` (`DateTime?`), `paoMonths` (`int?`, `1..60`): dates stored as Unix epoch ms; `effectiveExpiryDate` falls back to `addMonthsClamped(openedDate, paoMonths)` when `expiryDate` is null (`AMPM-008`).
- `expiryReminder` (`ExpiryReminder?`): `oneWeekBefore` (`"1 week before"`), `twoWeeksBefore` (`"2 weeks before"`), `oneMonthBefore` (`"1 month before"`). Automatically cleared whenever `expiryDate == null`.
- Optional metadata & customization fields (all omitted in JSON at defaults and validated in `BackupCodec`): `note` (`<= 80` chars), `rating` (`1..5`), `waitMinutes` (`0..10`), `testing` (`bool`), `status` (`Active`/`Finished`/`Paused`), `priceCents` (`>= 0`), `purchasedOn` (`yyyy-MM-dd`), `concentration` (`<= 20` chars), `pinnedWeekdays` (`1..7`), `stepOrderLock` (`1..20`), `volumeMl` (`1..2000`), `emptyCount` (`0..999`), `photoPath` (local path string), and `zone` (`BodyZone`: `face`, `neckChest`, `back`, `lips`).

### `DailyLogRecord` (`lib/features/daily_log/domain/daily_log_record.dart`)
- `amCheckedIds` (`Set<int>`), `pmCheckedIds` (`Set<int>`), `done` (`bool`).
- `skipReason` (`String?`): optional fixed tag from `kSkipReasons` (`Tired`, `Irritated skin`, `Travelling`, `Out of product`, `Forgot`, `Other`), only valid while a slot is skipped.
- `skinCheckIn` (`Set<String>`): optional multi-select tags from `kSkinCheckInTags` (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`), neutral to streaks/reminders.

### `ReminderSettings` & `ReminderTime` (`lib/features/reminders/domain/reminder_settings.dart`)
- `morningEnabled` (`bool`, default `false`), `morningTime` (`07:30`); `nightEnabled` (`bool`, default `false`), `nightTime` (`21:30`).
- Optional weekend times (`weekendTimesEnabled`, `09:00` / `22:00`), quiet hours (`quietHoursEnabled`, `23:00..07:00`), 30-min follow-up nudge (`followUpEnabled`), midday sunscreen reapply (`sunscreenReapplyEnabled`, `13:00`), and evening streak check-in (`streakReminderEnabled`, `22:00`).
- `pausedUntil` (`DateTime?`) and `pausedDates` (`Set<String>`): `"yyyy-MM-dd"` keys covered by pauses so paused days neither increment nor break a streak.

### `RoutineConfig` & `RoutinePlanner` (`lib/features/routine/domain/routine_models.dart`, `routine_planner.dart`)
- Single source of truth for frequency limits and presets shared by Settings UI, `RoutineEngine`, and `BackupCodec`: `retinolNightsPerWeek` (`0..3`, default `2`), `ahaNightsPerWeek` (`0..3`, default `1`), `maskNightsPerWeek` (`0..(7 - retinol - AHA)`, default `1`), and optional `bufferRetinol` (`bool`, default `false`).
- `kExperienceLevelPresets` defines app-convention presets (`Beginner` `1/1/1`, `Intermediate` `2/1/1`, `Advanced` `3/2/1`); `experienceLevelFor(RoutineConfig)` derives the active level (or `ExperienceLevel.custom`) without storing a new field.
- `RoutinePlanner` wraps all production calls to `RoutineEngine.generate` and `RoutineEngine.buildPmSteps`, filtering to `BodyZone.face`, applying `applyPinningAndOrderLocks` / `applyStepOrderLocks` (`AMPM-052`), and applying `applyRetinolBuffer` (`AMPM-040`) in one place so Routine, Today, swaps, date preview, widget, reminders, and weekly share text always share the exact same step order. **Rule:** Never call `RoutineEngine.generate` or `RoutineEngine.buildPmSteps` directly anywhere in `lib/` outside `lib/features/routine/domain/routine_planner.dart` (and `routine_engine.dart` itself); enforced automatically by `test/features/routine/domain/routine_planner_guard_test.dart`.

### `SlotOverride` & `DaySlotOverrides` (`lib/features/routine/domain/day_override.dart`)
- Pure-Dart models representing single-day, per-slot (`morning` / `night`) routine overrides (`skip_active`, `skip_slot`, and PM-only `swap_rest`, `swap_retinol`, `swap_aha`, `swap_mask`) resolved on demand by `DayOverrideResolver` without mutating `RoutinePlan` or `RoutineConfig`.
- Days where all scheduled slots are skipped via `skip_slot` are unioned with `pausedDates` as excused dates for `StreakCalculator` and marked `isSkippedByUser` in `HistoryCalendarBuilder`.

### `IrritationMode` & `IrritationModeResolver` (`lib/features/routine/domain/irritation_mode.dart`)
- Pure-Dart model (`startDate`, `endDate` spanning `1..30` days, `severity`, `gentleRestart`, `endedEarly`) and pure filter (`IrritationModeResolver`) layered cleanly before `DayOverrideResolver`: removes Retinol/AHA and non-sunscreen strong-active products while active (`Recovery night`, AM Sunscreen kept) and caps strong nights to 1 Retinol + 1 AHA during the optional 7-day gentle restart (`analyzeRestartWindow`) without mutating `RoutineEngine` or `RoutinePlan`.

## 5. Notification ID Scheme & Collision Safety

AM/PM schedules two independent families of Android local notifications and **never** calls `cancelAllNotifications()`:

1. **Product expiry reminders** (channel `am_pm_expiry_reminder_channel`):
   - ID = `product.id`, bounded strictly to `1..2147482999` via `SkinCareProduct.generateId(existingIds: ...)` (and enforced on backup import), so collision with the `2147483000+` routine reminder band is impossible.
   - Managed solely by `ProductNotifier`, which cancels and reschedules only `product.id` on product update or deletion.
2. **Daily routine reminders, snoozes, override one-shots & irritation-mode one-shots** (channel `am_pm_reminders`):
   - Weekly IDs = `2147483000 + weekday * 2 + slot`, where `weekday` is `1` (Mon) to `7` (Sun) and `slot` is `0` (Morning) or `1` (Night), occupying the 14 fixed IDs **`2147483002`..`2147483015`** near the top of signed 32-bit `int` space (`2,147,483,647`). These repeating alarms always carry the **planned** `RoutinePlan` text.
   - One-shot snooze IDs = **`2147483100`** (Morning) and **`2147483101`** (Night), inside the reserved `2147483000..2147483647` band and disjoint from all other IDs. Scheduling a second snooze for the same slot replaces the prior snooze.
   - Today-only override one-shot IDs = **`2147483102`** (Morning) and **`2147483103`** (Night), used when a single-day swap (`swap_*`) or active skip (`skip_active`) changes today's notification text before fire time.
   - 30-minute follow-up nudge one-shot IDs = **`2147483104`** (Morning) and **`2147483105`** (Night) (`AMPM-045`), cancelled on slot completion, skip, pause, quiet hours, or disable.
   - Optional daily prompt IDs = **`2147483110`** (midday sunscreen reapply, `AMPM-047`) and **`2147483111`** (evening streak check-in, `AMPM-048`, auto-cancelled when today is completed or skipped).
   - Irritation-mode & gentle-restart one-shot IDs = **`2147483200..2147483273`** (`2147483200 + dayIndex * 2 + slot`, `dayIndex` `0..36` covering up to a 30-day backup mode + 7-day restart), scheduled only on occurrences whose effective text differs from the repeating weekly plan (`<= 34` pending alarms max for UI-started modes up to 14d + 7d; `<= 48` max for 30d backup-restored modes + 7d).
   - `RoutineReminderService` cancels all 14 weekly IDs, both override one-shot IDs, and all 74 irritation-mode one-shot IDs (`allIrritationOneShotIds()`) on every reschedule, and cancels a slot's snooze ID when that slot is disabled, paused, or skipped for today. `DailyLogNotifier`, `DayOverridesNotifier`, `routine_notification_action_handler`, and `HomeWidgetService` cancel a slot's pending snooze, override one-shot, and day-0 irritation one-shot when today's slot is marked complete or skipped.

Because product IDs are strictly capped at `2147482999`, routine IDs occupy `2147483002..2147483273`, and neither feature cancels outside its own ID set, routine reschedules cannot wipe expiry alarms and deleting a product cannot cancel routine reminders.

## 6. Reminder Rescheduling & Triggers

`RoutineReminderService.reschedule(settings, plan, ...)` serializes calls through a future chain (`_pendingOp`) so concurrent updates never race:

1. Cancels all 14 routine reminder IDs (`2147483002`..`2147483015`), both today-only override one-shot IDs (`2147483102`, `2147483103`), and all 74 irritation-mode one-shot IDs (`2147483200..2147483273`).
2. Returns early if both Morning and Night are disabled (after cancelling pending snoozes for disabled/paused slots).
3. Checks `canScheduleExactAlarms()` to choose `exactAllowWhileIdle` vs `inexactAllowWhileIdle`.
4. Computes `notBeforeDate = settings.isPausedOn(now) ? settings.pausedUntil : null`.
5. For each weekday `1..7` and each enabled slot, delegates scheduling to `RoutineNotificationActions.planWeekdaySlotSchedule(...)` (building on `decideSlotSchedule(...)`):
   - Repeating weekly alarms (`2147483002..2147483015`) **always** use the planned `RoutinePlan` message—swapped, active-skipped, recovery, or restart-capped text is never written into a repeating alarm.
   - If the slot is skipped for **today** (`skip_slot`), cancels any pending snooze/override one-shot and delays that weekday's weekly alarm past today (`delayFirstFire: true`). Undoing the skip before today's fire time restores today's fire automatically.
   - If a today-only swap (`swap_*`) or active skip (`skip_active`) changes today's text and the slot is enabled, unpaused, not yet done today, and its reminder time has not passed today, delays today's weekly alarm (`delayFirstFire: true`, planned text) and schedules ONE non-repeating one-shot notification for today under `2147483102` (Morning) or `2147483103` (Night) with the effective text, **Done** / **Snooze 15 min** actions, and `routine:morning` / `routine:night` payload.
   - When an active `IrritationMode` (or 7-day gentle restart) is present, only occurrences in that window whose planned slot has a strong active and whose effective text differs from the weekly plan (recovery nights and capped extra strong nights) emit bounded one-shots (`2147483200 + dayIndex * 2 + slot`) and push `weeklyNotBeforeDate` past the affected date; gentle days and kept 1st Retinol/1st AHA nights stay on the normal weekly alarm without consuming extra one-shot alarms.
   - Ending Irritation Mode early, turning off gentle restart, Undo, skipping, marking the slot done, pausing, disabling, or crossing midnight all cancel any stale one-shots immediately.
   - Since `1.1.1` (`AMPM-028`), when `delayFirstFire` is `true` on Android, `LocalNotificationService._scheduleDelayedWeeklyAndroid` invokes `flutter_local_notifications`'s Android `MethodChannel` with `scheduledNotificationRepeatFrequency: 1` (`Weekly`) so the first fire waits until `weeklyNotBeforeDate` and then repeats weekly automatically without opening the app.

**What triggers a reschedule:**
- App startup (`AmPmApp` watches `reminderSchedulerProvider`).
- Any Shelf, Routine config, single-day override, or Irritation Mode change (`ProductNotifier`, `RoutineConfigNotifier`, `DayOverridesNotifier`, or `IrritationModeNotifier`).
- Any Settings reminder change (toggling Morning/Night, changing times, pausing, or resuming).
- App resume, midnight timer, or returning to Today once a pause or Irritation Mode expires (`DailyLogView._refreshTodayIfNeeded()`).
- Device reboot: `AndroidManifest.xml` registers `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver` with `RECEIVE_BOOT_COMPLETED` and `USE_EXACT_ALARM` so Android restores pending alarms automatically.

## 7. App Start Flow & Notification-Tap Routing

```text
main()
 └─► Setup.run()
      ├─ WidgetsFlutterBinding.ensureInitialized()
      ├─ Hive.initFlutter() + Hive.openBox('am_pm_local_cache')
      ├─ Setup.notificationService.initializeNotifications()
      │   ├─ tz.initializeTimeZones() + FlutterTimezone.getLocalTimezone()
      │   │   (fallback: 'Asia/Kuala_Lumpur')
      │   ├─ FlutterLocalNotificationsPlugin.initialize(
      │   │     onDidReceiveNotificationResponse: _onNotificationResponse)
      │   └─ getNotificationAppLaunchDetails() -> stores _pendingLaunchPayload
      └─ SystemChrome.setPreferredOrientations([portraitUp, portraitDown])
 └─► runApp(ProviderScope(child: AmPmApp()))
      ├─ AmPmApp.initState(): subscribes to notificationPayloadStream
      ├─ AmPmApp.build(): watches themeModeProvider & reminderSchedulerProvider;
      │                   sets home: const NavBarView()
      └─ NavBarNotifier.build(): consumes _pendingLaunchPayload for cold start
```

**Notification payloads & tap routing (`LocalNotificationService.targetTabForPayload`):**
- `routine:morning` / `routine:night` -> tab `0` (**Today**).
- `product:expiry` -> tab `2` (**Shelf**).
- **Cold start (app was killed):** `initializeNotifications()` captures `getNotificationAppLaunchDetails().notificationResponse?.payload` into `_pendingLaunchPayload`, and `NavBarNotifier.build()` consumes it on first build to open directly on the target tab.
- **Warm start (app already running):** `_onNotificationResponse` emits on `notificationPayloadStream`; `_AmPmAppState._handleNotificationPayload` sets `navNotifier` to the target tab and calls `navigatorKey.currentState?.popUntil((route) => route.isFirst)` to dismiss any open secondary screen (such as Settings) and return to `NavBarView`.

### Notification Actions (**Done** and **Snooze 15 min**)

Morning and Night routine notifications (and their snoozes) attach two non-UI Android actions (`showsUserInterface: false`): **Done** (`routine_done`, `cancelNotification: false`) and **Snooze 15 min** (`routine_snooze`, `cancelNotification: true`). Expiry reminders attach no actions.

- **Broadcast entry point:** `AndroidManifest.xml` declares `com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver` (`android:exported="false"`, kept in `proguard-rules.pro`), which dispatches taps to the top-level `@pragma('vm:entry-point')` callback `onDidReceiveBackgroundNotificationResponse` in `lib/features/reminders/data/routine_notification_action_handler.dart` without launching `MainActivity`.
- **Live UI handoff vs. headless fallback (`NotificationActionCoordinator`):**
  - Pure-Dart `NotificationActionCoordinator` (`lib/features/reminders/domain/notification_action_coordinator.dart`) coordinates handoff with a 5-second ack timeout (`notificationActionAckTimeout`), stable `actionId` (`<slot>:<sentAtMs>`) deduplication, and a serialized FIFO UI work queue.
  - When `AmPmApp` is alive in memory (foreground or background), it registers a `ReceivePort` under `IsolateNameServer` (`am_pm_notification_action_sync`). Upon receiving a forwarded action, `AmPmApp` sends an immediate synchronous ack before awaiting any async work and executes the action on its serialized FIFO queue (shared with live widget taps). `DailyLogNotifier` writes to the single open Hive box, Today/History update immediately, and `widgetSyncProvider` pushes a fresh home widget snapshot right away.
  - When the app process is dead (no registered port, or unacknowledged after 5 s), the background isolate opens `am_pm_local_cache` fresh from disk, performs the action (reading active `am_pm_irritation_mode` alongside overrides), and closes Hive in a `finally` block before any IPC—enforcing the single-open-Hive-per-process rule (POSIX `flock`/`fcntl` locks are per-process on Android/Linux, so two isolates opening the same Hive box concurrently in one process can corrupt the box). Because `ActionBroadcastReceiver`'s `FlutterEngine` automatically registers `AmPmWidgetBridgePlugin` via `GeneratedPluginRegistrant`, the background isolate pushes the refreshed widget snapshot immediately via `HomeWidgetService.instance.pushSnapshot` without opening the app.
- **Done (`routine_done`):** Re-reads Hive (`products`, `routine_config`, `day_overrides`, `irritation_mode`, `daily_logs`), skips the Hive write when the slot is already marked done, otherwise marks the slot complete using the shared `WidgetSummaryBuilder.markSlotDone` logic and persists before dismissing. On write failure, it logs the error and leaves the notification visible so the user knows it did not save. On success (or when already done), `dismissNotificationAndPreserveWeekly` cancels the shade notification plus any pending snooze (`2147483100`/`2147483101`), override one-shot (`2147483102`/`2147483103`), and day-0 irritation one-shot (`2147483200`/`2147483201`) for that slot; when dismissing a weekly ID, it immediately re-schedules that single weekly ID respecting `planWeekdaySlotSchedule` (when dismissing a snooze, override one-shot, or mode one-shot, the delayed planned weekly alarm is already intact and left untouched).
- **Snooze 15 min (`routine_snooze`):** `ActionBroadcastReceiver` dismisses only the shade notification (leaving all 14 weekly alarms untouched). The callback checks `shouldScheduleSnooze` (skipping if paused at `now` or `fireTime`, already done, or empty) and schedules a one-shot exact alarm at `now + 15 min` under ID `2147483100` (Morning) or `2147483101` (Night) with the same message, payload, and actions.

## 8. Home Screen Widgets, Quick Settings & Platform Bridge

Android's `AppWidgetProvider` (`RoutineWidgetProvider.kt`, `StreakWidgetProvider.kt`, `ExpiringSoonWidgetProvider.kt`) cannot read Hive directly, so AM/PM uses a lightweight native **`AppWidgetProvider` + `AmPmWidgetBridgePlugin` + `SharedPreferences`** bridge (local path plugin `packages/am_pm_widget_bridge`, zero pub.dev dependencies, zero new Android permissions):

- **Shared Android plugin (`packages/am_pm_widget_bridge`):** `AmPmWidgetBridgePlugin` is registered via `GeneratedPluginRegistrant` on every `FlutterEngine` (UI, widget headless, and notification headless), exposing `MethodChannel('com.example.am_pm/widget')` everywhere so both live app updates and killed-app notification **Done** actions save `widget_snapshot` to `am_pm_widget_prefs` and broadcast `ACTION_APPWIDGET_UPDATE` to all three widget providers. The plugin also handles opening Android notification channel settings (`am_pm_reminders`), one-shot step-timer finish vibration (`vibrateOnce`), and `CalendarContract` `ACTION_INSERT` expiry intents (`addExpiryToCalendar`).
- **Quick Settings tile & launcher shortcuts (`AMPM-065`):** `RoutineTileService.kt` registers an Android Quick Settings tile and `res/xml/shortcuts.xml` provides static launcher shortcuts (**Today**, **Add product**), reusing `LocalNotificationService.targetTabForPayload` routing with zero extra permissions.
- **Pure-Dart domain logic (`lib/features/widget/domain/widget_summary.dart`):** `WidgetSummaryBuilder` owns slot cutoff (`< 15:00` Morning, `>= 15:00` Night), step counts, first 3 step names from today's effective routine (respecting single-day overrides), `nightLabel`, skipped state (`isSkipped`: renders `"Skipped today"` with steps and **Done** hidden), done/streak text (`StreakCalculator`), `expiringSoonText` (non-finished items expiring within 30 days), blocked/empty-plan fallback (`"Add products in the app"`), and `markSlotDone`.
- **App -> Widget sync:** `widgetSyncProvider` writes a daily JSON snapshot (`dateKey`, `themeMode`, `streak`, `streakText`, `expiringSoonText`, plus both `am` and `pm` slot summaries) to `am_pm_widget_prefs` (`widget_snapshot`) over `MethodChannel('com.example.am_pm/widget')` whenever products, daily logs, config, overrides, theme, or pause state change, then immediately redraws all widget instances.
- **Widget body tap -> Today tab:** Fires `PendingIntent.getActivity` on `MainActivity` with `widget_payload` (`routine:morning` / `routine:night`), forwarded by `AmPmWidgetBridgePlugin` into `LocalNotificationService.dispatchPayload` so warm and cold starts reuse the exact same Today-tab navigation flow as routine notifications.
- **One-tap "Done" button (live & background):**
  - If `AmPmWidgetBridgePlugin.activeChannel` is attached to the live UI engine, `RoutineWidgetProvider` invokes `markSlotDone` on the live `MethodChannel`, running on the same serialized FIFO queue as notification actions in `AmPmApp` so `DailyLogNotifier` writes `am_pm_daily_logs` and pushes a fresh widget snapshot without rescheduling notifications.
  - If no live UI channel is attached, `RoutineWidgetProvider` uses `goAsync()` to spin up a temporary headless `FlutterEngine` running `@pragma('vm:entry-point') homeWidgetBackgroundEntryPoint()`. Before opening Hive, it checks `IsolateNameServer.lookupPortByName('am_pm_notification_action_sync')` and forwards to the live UI isolate if one is running (avoiding dual-Hive opens in the same process); otherwise it opens `am_pm_local_cache`, writes `am_pm_daily_logs`, returns the refreshed snapshot to Kotlin, flushes/closes Hive, and destroys the engine.
- **Time transitions:** `routine_widget_info.xml` sets `updatePeriodMillis="1800000"` (30 min, no exact alarms or new permissions). At 15:00, `RoutineWidgetProvider` switches directly from the snapshot's `am` entry to `pm`; after midnight (`dateKey != today`), it triggers `refreshWidget` to recompute today's plan from Hive. Widget preferences are excluded from offline backups.
