# Architecture

AM/PM is a single-module, offline-only Flutter application structured by feature under `lib/features/` with shared infrastructure under `lib/cores/` and root app wiring under `lib/app/`.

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
│   ├── shared/
│   │   ├── buttons.dart                                            # Reusable primary and bordered Button widget
│   │   ├── calendar_dropdown.dart                                  # Date picker field wrapper for opened/expiry/purchase dates
│   │   ├── dropdown_widget.dart                                    # Reusable DropdownWidget selector
│   │   ├── hint_tip_card.dart                                      # Dismissible first-run hint banner widget
│   │   ├── scaffold_widget.dart                                    # BaseScaffold wrapper handling SafeArea, scroll, and padding
│   │   ├── shared.dart                                             # Shared widgets barrel export
│   │   ├── text_field_widget.dart                                  # Styled OutlineInputBorder TextFieldWidget
│   │   └── text_widget.dart                                        # Typography TextWidget wrapper respecting system text scaling
│   └── utils/
│       ├── extensions.dart                                         # DateTime, BuildContext, and String formatting helpers
│       ├── logger.dart                                             # AppLogger bounded 200-entry diagnostic ring buffer and log export
│       ├── notification_service.dart                               # LocalNotificationService (tz setup, routine/expiry channels, exact alarms, tap payloads)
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
    │   ├── domain/
    │   │   ├── actives_overview.dart                               # Pure-Dart shelf actives count, duplicates, and weekly exposure summary
    │   │   ├── avoid_list.dart                                     # AvoidListRules validation and substring matching
    │   │   ├── ingredient_dictionary.dart                          # Offline INCI/alias IngredientDictionary with confidence scoring
    │   │   ├── ingredient_guide.dart                               # Bundled IngredientGuide entries and search helper
    │   │   ├── pao_date.dart                                       # Pure PAO month choices and addMonthsClamped leap/month-end math
    │   │   ├── product_catalog.dart                                # Bundled 46-item offline ProductCatalog for form autocomplete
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
    │           │   └── add_product_bm.dart                           # Add/Edit Product bottom sheet (catalog autocomplete, INCI paste, PAO, pinning)
    │           └── views/
    │               ├── avoid_list_view.dart                        # AvoidListView managing Settings > Ingredients to avoid
    │               ├── ingredient_guide_view.dart                  # IngredientGuideView searchable offline guide with personal notes
    │               ├── track_product_view.dart                     # Shelf tab UI (search, sort, status filters, gaps, actives overview, Empty... sheet)
    │               └── wishlist_checker_view.dart                  # WishlistCheckerView ('What if I buy this?' checker & wishlist management)
    └── widget/
        ├── widget.dart                                             # Widget module barrel export
        ├── data/
        │   └── home_widget_service.dart                            # HomeWidgetService MethodChannel bridge, background Done entrypoint, Android settings/calendar intents
        └── domain/
            └── widget_summary.dart                                 # Pure-Dart WidgetSummaryBuilder (15:00 cutoff, top 3 steps, streak, expiring soon, markSlotDone)

test/                                                               # Mirrored Dart unit and 2.0× widget overflow test suites (51 test files)
├── cores/                                                          # Shared core utility tests (logger, notifications, safe storage)
└── features/                                                       # Feature unit & widget tests (about, backup, daily_log, onboarding, reminders, routine, track_product, widget)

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
| `navNotifier` | `NotifierProvider<NavBarNotifier, int>` | reads `Setup.notificationService` on build | Active bottom-nav tab index (`0` Today, `1` Routine, `2` Shelf). |
| `skinCareProductProvider` | `StateNotifierProvider<ProductNotifier, List<SkinCareProduct>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Product shelf CRUD, Hive persistence, and expiry notification scheduling. |
| `currencyLabelProvider` | `StateNotifierProvider<CurrencyLabelNotifier, String>` | reads `sessionManagerProvider` | Persists the free-form currency label (`am_pm_currency_label`, default `RM`, max 10 chars, excluded from backups). |
| `avoidListProvider` | `StateNotifierProvider<AvoidListNotifier, List<String>>` | reads `sessionManagerProvider` | Persists user-defined ingredients to avoid (`am_pm_avoid_list`, up to 20 entries, max 40 chars each, included in backups). |
| `ingredientNotesProvider` | `StateNotifierProvider<IngredientNotesNotifier, Map<String, String>>` | reads `sessionManagerProvider` | Persists local personal notes per Ingredient guide entry (`am_pm_ingredient_notes`, max 200 chars each, excluded from backups). |
| `routineConfigProvider` | `StateNotifierProvider<RoutineConfigNotifier, RoutineConfig>` | reads `sessionManagerProvider` | Persists weekly retinol (`0..3`), AHA (`0..3`), mask (`0..(7 - retinol - AHA)`), and optional `bufferRetinol` (`am_pm_routine_config`); derives experience level via `experienceLevelFor`. |
| `minimalModeProvider` | `StateNotifierProvider<MinimalModeNotifier, bool>` | reads `sessionManagerProvider` | Persists the Today Minimal mode switch (`am_pm_minimal_mode`, default `false`, excluded from backups, reset to `false` by Reset to defaults). |
| `routinePlanProvider` | `Provider<RoutinePlan>` | watches `skinCareProductProvider`, `routineConfigProvider` | Recomputes the 7-day `RoutinePlan` via `RoutinePlanner.generate` (wrapping `RoutineEngine.generate` + `applyRetinolBuffer`) whenever the shelf or routine config changes (and when invalidated at midnight). |
| `dayOverridesProvider` | `StateNotifierProvider<DayOverridesNotifier, Map<String, DaySlotOverrides>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Persists per-date, per-slot single-day overrides (`am_pm_day_overrides`), prunes entries older than 60 days on load, drops pre-existing strong swaps when Irritation Mode starts, and cancels pending snoozes, override one-shots, and day-0 irritation one-shots on today's skip or undo. |
| `irritationModeProvider` | `StateNotifierProvider<IrritationModeNotifier, IrritationMode?>` | reads `sessionManagerProvider` | Persists `IrritationMode` (`am_pm_irritation_mode`), auto-clears expired windows on load/midnight refresh, and supports persist-before-mutate `start` / `endEarly`. |
| `dailyLogProvider` | `StateNotifierProvider<DailyLogNotifier, Map<String, DailyLogRecord>>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Stores daily checked product IDs and completion flags keyed by `"yyyy-MM-dd"`; cancels pending snooze, override one-shot, and day-0 irritation one-shot alarms when today's slot completes. |
| `routineReminderServiceProvider` | `Provider<RoutineReminderService>` | reads `notificationServiceProvider` | Serializes canceling and scheduling the 14 weekday routine alarms, today-only override one-shots, and bounded irritation-mode / gentle-restart one-shots. |
| `reminderSettingsProvider` | `StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>` | reads `sessionManagerProvider`, `notificationServiceProvider` | Morning/Night enable flags, times, and pause windows (`pausedUntil`, `pausedDates`). |
| `reminderSchedulerProvider` | `Provider<void>` | watches `reminderSettingsProvider`, `skinCareProductProvider`, `routineConfigProvider`, `routinePlanProvider`, `dayOverridesProvider`, `irritationModeProvider`; reads `routineReminderServiceProvider`, `dailyLogProvider` | Side-effect provider watched in `AmPmApp.build` that calls `RoutineReminderService.reschedule(...)` with active Irritation Mode, today's override, effective routine, and slot-done flags. |
| `lastBackupProvider` | `StateNotifierProvider<LastBackupNotifier, DateTime?>` | reads `sessionManagerProvider` | Stores and displays the timestamp of the last successful backup share (`am_pm_last_backup_at`). |
| `backupServiceProvider` | `Provider<BackupService>` | receives `Ref` | Exports JSON backups and UTF-8 CSV history (`HistoryCsvFormatter`) to cache + share sheet; picks, validates, and atomically restores backups (snapshot + rollback on write failure) before refreshing alarms and the widget. |
| `homeWidgetServiceProvider` | `Provider<HomeWidgetService>` | `HomeWidgetService.instance` | Bridges Flutter and Android's `RoutineWidgetProvider` / `AmPmWidgetBridgePlugin` over `MethodChannel('com.example.am_pm/widget')`, including opening Android's notification channel settings (`am_pm_reminders`) with create-if-missing safety and API 24–25 fallback. |
| `widgetSyncProvider` | `Provider<void>` | watches `skinCareProductProvider`, `routineConfigProvider`, `routinePlanProvider`, `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, `themeModeProvider`; reads `homeWidgetServiceProvider` | Side-effect provider watched in `AmPmApp.build` that pushes an updated daily JSON snapshot to Android `SharedPreferences` and refreshes the widget. |

UI bindings:
- `AmPmApp` watches `themeModeProvider`, `reminderSchedulerProvider`, and `widgetSyncProvider`, and reads `dayOverridesProvider` and `irritationModeProvider` when handling live widget/notification actions.
- `NavBarView` watches `navNotifier`.
- `DailyLogView` watches `skinCareProductProvider`, `routinePlanProvider`, `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, `minimalModeProvider`, and listens to `navNotifier`.
- `HistoryView` (pushed from Today's header) watches `dailyLogProvider`, `reminderSettingsProvider`, `dayOverridesProvider`, `irritationModeProvider`, and `routinePlanProvider` (for today's step totals in the day sheet), rendering monthly views and monthly skip counts in-memory via `HistoryCalendarBuilder` and `StreakCalculator`.
- `RoutineView` watches `skinCareProductProvider`, `routinePlanProvider`, `routineConfigProvider`, `dayOverridesProvider`, and `irritationModeProvider`, formats `routinePlanProvider` via `formatWeeklyPlan` for the app bar share action, and computes read-only date previews via `previewRoutineFor`.
- `TrackProductView` watches `skinCareProductProvider`, `currencyLabelProvider`, and `routinePlanProvider` (for the collapsible `Actives overview` card via `activesOverview`).
- `RemindersView` (Settings) watches `reminderSettingsProvider`, `routineConfigProvider`, `routinePlanProvider`, `minimalModeProvider`, `currencyLabelProvider`, `avoidListProvider`, `irritationModeProvider`, `themeModeProvider`, and `lastBackupProvider`, and pushes `AboutView`, `AvoidListView`, and `IngredientGuideView`.

## 3. Local Storage (Hive)

All persisted data lives in a single Hive box named **`am_pm_local_cache`** (opened in `Setup.run()` and accessed through `SessionManager`). Every key is prefixed with `am_pm_`:

| Hive Key | Dart Type Stored | Owner | JSON / Value Shape |
|---|---|---|---|
| `am_pm_products_list` | `String` (JSON array) | `ProductNotifier` | `[{"id": 123456, "name": "Gentle Cleanser", "type": "cleanser", "useTime": "both", "actives": ["niacinamide"], "openedDate": 1764288000000, "expiryDate": 1795824000000, "expiryReminder": "1 week before", "note": "wait 2 min", "rating": 5, "waitMinutes": 2, "testing": true, "status": "Paused", "priceCents": 4990, "purchasedOn": "2026-12-01"}]` (`openedDate`, `expiryDate`, `expiryReminder`, `note`, `rating`, `priceCents`, `purchasedOn` omitted when null; `waitMinutes` omitted when `0`; `testing` omitted when `false`; `status` omitted when `"Active"`) |
| `am_pm_daily_logs` | `String` (JSON object) | `DailyLogNotifier` | `{"2026-11-28": {"am": [1, 4, 5, 6], "pm": [1, 3, 4, 5], "done": true, "skipReason": "Tired", "skinCheckIn": ["Calm", "Dry"]}}` (`skipReason` omitted when null; `skinCheckIn` omitted when empty) |
| `am_pm_reminder_settings` | `String` (JSON object) | `ReminderSettingsNotifier` | `{"morningEnabled": true, "morningTime": {"hour": 7, "minute": 30}, "nightEnabled": true, "nightTime": {"hour": 21, "minute": 30}, "pausedUntil": "2026-11-29", "pausedDates": ["2026-11-28"]}` (`pausedUntil` and `pausedDates` omitted when empty/null) |
| `am_pm_routine_config` | `String` (JSON object) | `RoutineConfigNotifier` | `{"retinolNights": 2, "ahaNights": 1, "maskNights": 1, "bufferRetinol": false}` (`bufferRetinol` missing -> `false`; stored `1.3.0` values above engine limits are clamped on load; corrupt/missing falls back to defaults without overwriting until changed) |
| `am_pm_day_overrides` | `String` (JSON object) | `DayOverridesNotifier` | `{"2026-12-02": {"morning": "skip_slot", "night": "swap_retinol"}}` (pruned after 60 days on load; corrupt payload preserved under `am_pm_corrupt_day_overrides_<ts>`) |
| `am_pm_irritation_mode` | `String` (JSON object) | `IrritationModeNotifier` | `{"startDate": "2026-12-03", "endDate": "2026-12-09", "severity": "moderate", "gentleRestart": true}` (expired modes cleared on load; corrupt payload preserved under `am_pm_corrupt_irritation_mode_<ts>`) |
| `am_pm_avoid_list` | `String` (JSON array) | `AvoidListNotifier` | `["fragrance", "essential oil"]` (deleted when empty; max 20 entries × 40 chars; corrupt payload preserved under `am_pm_corrupt_avoid_list_<ts>`) |
| `am_pm_theme_mode` | `String` | `ThemeModeNotifier` | `"system"`, `"light"`, or `"dark"` (legacy `bool` values are also tolerated on read) |
| `am_pm_minimal_mode` | `bool` | `MinimalModeNotifier` | `true` for Today minimal layout (current slot + big Done button); UI-only, excluded from backups, corrupt non-bool preserved under `am_pm_corrupt_minimal_mode_<ts>` |
| `am_pm_currency_label` | `String` | `CurrencyLabelNotifier` | Free-form currency label for Shelf prices (default `"RM"`, max 10 chars); UI-only, excluded from backups, corrupt payload preserved under `am_pm_corrupt_currency_label_<ts>` |
| `am_pm_ingredient_notes` | `String` (JSON object) | `IngredientNotesNotifier` | `{"retinol": "Start slow"}` (deleted when empty; max 200 chars per entry; local-only, corrupt payload preserved under `am_pm_corrupt_ingredient_notes_<ts>`) |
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
- `actives` (`Set<ActiveIngredient>`): `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`.
- `openedDate` (`DateTime?`), `expiryDate` (`DateTime?`): stored as Unix epoch milliseconds. The Add/Edit sheet offers UI-only PAO quick-fill chips (`3M`–`36M` via `addMonthsClamped` in `pao_date.dart`) that populate `expiryDate` without adding a PAO field to `SkinCareProduct` (the chosen chip is not remembered when reopening the sheet).
- `expiryReminder` (`ExpiryReminder?`): `oneWeekBefore` (`"1 week before"`), `twoWeeksBefore` (`"2 weeks before"`), `oneMonthBefore` (`"1 month before"`). Automatically cleared whenever `expiryDate == null`.
- `note` (`String?`): optional short usage reminder (`<= 80` characters, trimmed, empty stored as `null` and omitted in JSON), displayed as a small secondary line under the product name on Routine and Today step rows without affecting step order, counts, widget text, or reminder text.
- `rating` (`int?`): optional `1..5` integer rating (`null` = unrated, omitted in JSON; out-of-range/non-int reads as `null` locally, rejected on backup decode), shown as `<N>/5` on the Shelf card and edited in `AddProductBottomSheet` without changing routine order, widget text, or reminder text.
- `waitMinutes` (`int`): optional whole-minute wait timer `0..10` (`0` = none, omitted in JSON; out-of-range/non-int reads as `0` locally, rejected on backup decode). Drives the in-app `StepTimerController` (`lib/features/daily_log/domain/step_timer.dart`) on Today (one active timer at a time, `mm:ss` countdown, Cancel, one-shot finish vibration via `AmPmWidgetBridgePlugin.vibrateOnce` using existing `VIBRATE` permission, stops when app closes) without changing routine order, widget text, or reminder text.
- `testing` (`bool`): optional display-only flag (`false` default, omitted in JSON; non-bool reads as `false` locally, rejected on backup decode), toggled via `"Trying this product"` in `AddProductBottomSheet` and shown as a `"Testing"` chip on the Shelf card without changing routine order, widget text, or reminder text.
- `status` (`ProductStatus`): optional display-only lifecycle status (`active`, `finished`, `paused`; default `active`, omitted in JSON; unknown reads as `active` locally, rejected on backup decode), used for Shelf filter chips and non-Active status tags without changing routine order, widget text, or reminder text.
- `priceCents` (`int?`), `purchasedOn` (`DateTime?`): optional purchase price in whole cents (`>= 0`) and local date-only purchase date (`yyyy-MM-dd`), omitted when null and displayed secondary on Shelf cards using `currencyLabelProvider`.
- `concentration` (`String?`): optional display-only active concentration label (`<= 20` chars, trimmed, omitted when empty), shown secondary on Shelf cards without changing routine order, warnings, widget text, or reminders.

### `DailyLogRecord` (`lib/features/daily_log/domain/daily_log_record.dart`)
- `amCheckedIds` (`Set<int>`): product IDs checked off in the morning.
- `pmCheckedIds` (`Set<int>`): product IDs checked off at night.
- `done` (`bool`): `true` when at least one section has scheduled steps and every non-empty section has all of its planned product IDs checked (`DailyLogRecord.computeDone`).
- `skipReason` (`String?`): optional fixed tag from `kSkipReasons` (`Tired`, `Irritated skin`, `Travelling`, `Out of product`, `Forgot`, `Other`), omitted when null; unknown local values read as `Other`; only valid while a slot is skipped and cleared when the skip is undone.
- `skinCheckIn` (`Set<String>`): optional multi-select tags from `kSkinCheckInTags` (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`), omitted when empty; unknown local tags ignored on read; hidden in Minimal mode on Today and shown as `"Skin check-in: <tags>"` in History day detail without affecting streaks, completion counts, widget text, or reminders.

### `ReminderSettings` & `ReminderTime` (`lib/features/reminders/domain/reminder_settings.dart`)
- `morningEnabled` (`bool`, default `false`), `morningTime` (`ReminderTime`, default `07:30`).
- `nightEnabled` (`bool`, default `false`), `nightTime` (`ReminderTime`, default `21:30`).
- `pausedUntil` (`DateTime?`): first local midnight when reminders resume (`yyyy-MM-dd` in JSON).
- `pausedDates` (`Set<String>`): `"yyyy-MM-dd"` keys covered by pauses; passed as `skippedDates` to `StreakCalculator.current` and `StreakCalculator.longestStreak` (and marked as `Paused` in `HistoryCalendarBuilder`) so paused days neither increment nor break a streak.

### `RoutineConfig` & `RoutinePlanner` (`lib/features/routine/domain/routine_models.dart`, `routine_planner.dart`)
- Single source of truth for frequency limits and presets shared by Settings UI, `RoutineEngine`, and `BackupCodec`: `retinolNightsPerWeek` (`0..3`, default `2`), `ahaNightsPerWeek` (`0..3`, default `1`), `maskNightsPerWeek` (`0..(7 - retinol - AHA)`, default `1`), and optional `bufferRetinol` (`bool`, default `false`).
- `kExperienceLevelPresets` defines app-convention presets (`Beginner` `1/1/1`, `Intermediate` `2/1/1`, `Advanced` `3/2/1`); `experienceLevelFor(RoutineConfig)` derives the active level (or `ExperienceLevel.custom`) without storing a new field.
- Raising retinol or AHA clamps `maskNightsPerWeek` down to the remaining rest nights. Serialized with keys `retinolNights`, `ahaNights`, `maskNights`, `bufferRetinol`.
- `RoutinePlanner` wraps all production calls to `RoutineEngine.generate` and `RoutineEngine.buildPmSteps`, applying `applyRetinolBuffer` in one place (`RoutineStep.note = 'buffer'`, `RoutineStep.detailLabel` -> `"Moisturizer (buffer)"`) so Routine, Today, swaps, date preview, widget, reminders, and weekly share text always share the exact same order without editing `RoutineEngine`. **Rule:** Never call `RoutineEngine.generate` or `RoutineEngine.buildPmSteps` directly anywhere in `lib/` outside `lib/features/routine/domain/routine_planner.dart` (and `routine_engine.dart` itself); always go through `RoutinePlanner`. This rule is enforced automatically by `test/features/routine/domain/routine_planner_guard_test.dart`.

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

## 8. Home Screen Widget & Data Bridge

Android's `AppWidgetProvider` (`android/app/src/main/kotlin/com/example/am_pm/RoutineWidgetProvider.kt`) cannot read Hive directly, so AM/PM uses a lightweight native **`AppWidgetProvider` + `AmPmWidgetBridgePlugin` + `SharedPreferences`** bridge (local path plugin `packages/am_pm_widget_bridge`, zero pub.dev dependencies, zero new Android permissions):

- **Shared Android plugin (`packages/am_pm_widget_bridge`):** `AmPmWidgetBridgePlugin` is registered via `GeneratedPluginRegistrant` on every `FlutterEngine` (UI, widget headless, and notification headless), exposing `MethodChannel('com.example.am_pm/widget')` everywhere so both live app updates and killed-app notification **Done** actions save `widget_snapshot` to `am_pm_widget_prefs` and broadcast `ACTION_APPWIDGET_UPDATE` directly to `RoutineWidgetProvider`. `AmPmWidgetBridgePlugin` keeps `activeChannel` attached across Activity configuration changes.
- **Pure-Dart domain logic (`lib/features/widget/domain/widget_summary.dart`):** `WidgetSummaryBuilder` owns slot cutoff (`< 15:00` Morning, `>= 15:00` Night), step counts, first 3 step names from today's effective routine (respecting single-day overrides), `nightLabel` (`"<nightLabel> · <N> steps"` for Night), skipped state (`isSkipped`: renders `"Skipped today"` with steps and the **Done** button hidden), done/streak text (`StreakCalculator`), blocked/empty-plan fallback (`"Add products in the app"`), and `markSlotDone`.
- **App -> Widget sync:** `widgetSyncProvider` writes a daily JSON snapshot (`dateKey`, `themeMode`, `streak`, `streakText`, plus both `am` and `pm` slot summaries) to `am_pm_widget_prefs` (`widget_snapshot`) over `MethodChannel('com.example.am_pm/widget')` whenever products, daily logs, config, overrides, theme, or pause state change, then immediately redraws all widget instances.
- **Widget body tap -> Today tab:** Fires `PendingIntent.getActivity` on `MainActivity` with `widget_payload` (`routine:morning` / `routine:night`), forwarded by `AmPmWidgetBridgePlugin` into `LocalNotificationService.dispatchPayload` so warm and cold starts reuse the exact same Today-tab navigation flow as routine notifications.
- **One-tap "Done" button (live & background):**
  - If `AmPmWidgetBridgePlugin.activeChannel` is attached to the live UI engine, `RoutineWidgetProvider` invokes `markSlotDone` on the live `MethodChannel`, running on the same serialized FIFO queue as notification actions in `AmPmApp` so `DailyLogNotifier` writes `am_pm_daily_logs` and pushes a fresh widget snapshot without rescheduling notifications.
  - If no live UI channel is attached, `RoutineWidgetProvider` uses `goAsync()` to spin up a temporary headless `FlutterEngine` running `@pragma('vm:entry-point') homeWidgetBackgroundEntryPoint()`. Before opening Hive, it checks `IsolateNameServer.lookupPortByName('am_pm_notification_action_sync')` and forwards to the live UI isolate if one is running (avoiding dual-Hive opens in the same process); otherwise it opens `am_pm_local_cache`, writes `am_pm_daily_logs`, returns the refreshed snapshot to Kotlin, flushes/closes Hive, and destroys the engine.
- **Time transitions:** `routine_widget_info.xml` sets `updatePeriodMillis="1800000"` (30 min, no exact alarms or new permissions). At 15:00, `RoutineWidgetProvider` switches directly from the snapshot's `am` entry to `pm`; after midnight (`dateKey != today`), it triggers `refreshWidget` to recompute today's plan from Hive. Widget preferences are excluded from offline backups.
