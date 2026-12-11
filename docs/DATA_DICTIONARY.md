# AM/PM Data Dictionary

- **Version:** `1.20.1` (`1.20.1+31`)
- **Last updated:** 2026-12-12
- **Backup schema companion:** [BACKUP_FORMAT.md](BACKUP_FORMAT.md) (`schemaVersion: 1`)

All app persistence in `1.20.1` is local to the Android device with Android Auto Backup and device-to-device transfer disabled (`android:allowBackup="false"`, all domains excluded in `backup_rules.xml` and `data_extraction_rules.xml`). Flutter state lives in one Hive box (`am_pm_local_cache` via `lib/cores/utils/session_manager.dart`), product and skin diary photos are copied as `<= 1600 px` EXIF-stripped JPEGs into the app's durable `<filesDir>/photos/` folder (`PhotoStorageService`), the optional personal Gemini API key lives in encrypted local storage (`flutter_secure_storage`, Android Keystore), and the Android home screen widgets (`Routine`, `Streak`, `Expiring soon`) cache their latest render snapshot in Android `SharedPreferences` (`am_pm_widget_prefs`). Optional online product lookup (`AMPM-019`), Gemini assist (`AMPM-018`), and Weather & UV guidance (`AMPM-021`) never persist raw API responses.

## 1. Hive Keys (`am_pm_local_cache`)

| Key | Stored Type | In Backup? | Readers | Writers |
|---|---|---|---|---|
| `am_pm_products_list` | `String` (JSON array) | Yes (`data.products`) | `ProductNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ProductNotifier`, `BackupService` |
| `am_pm_daily_logs` | `String` (JSON object) | Yes (`data.dailyLogs`) | `DailyLogNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `DailyLogNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` |
| `am_pm_reminder_settings` | `String` (JSON object) | Yes (`data.reminderSettings` + `data.pausedDates`) | `ReminderSettingsNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ReminderSettingsNotifier`, `BackupService` |
| `am_pm_routine_config` | `String` (JSON object) | Yes (optional `data.routineConfig`) | `RoutineConfigNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `RoutineConfigNotifier`, `BackupService` |
| `am_pm_day_overrides` | `String` (JSON object) | Yes (optional `data.dayOverrides`) | `DayOverridesNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `DayOverridesNotifier`, `BackupService` |
| `am_pm_irritation_mode` | `String` (JSON object) | Yes (optional `data.irritationMode`) | `IrritationModeNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `IrritationModeNotifier`, `BackupService` |
| `am_pm_avoid_list` | `String` (JSON array) | Yes (optional `data.avoidList`) | `AvoidListNotifier`, `BackupService`, `AddProductBottomSheet`, `AvoidListView`, `WishlistCheckerView` | `AvoidListNotifier`, `BackupService` |
| `am_pm_skin_diary` | `String` (JSON array) | Yes (optional `data.skinDiary`) | `SkinDiaryNotifier`, `BackupService`, `SkinDiaryView` | `SkinDiaryNotifier`, `BackupService` |
| `am_pm_wishlist` | `String` (JSON array) | Yes (optional `data.wishlist`) | `WishlistNotifier`, `BackupService`, `WishlistCheckerView`, `TrackProductView` | `WishlistNotifier`, `BackupService` |
| `am_pm_routine_templates` | `String` (JSON array) | Yes (optional `data.routineTemplates`, custom only) | `RoutineTemplatesNotifier`, `BackupService`, `RoutineTemplatesView` | `RoutineTemplatesNotifier`, `BackupService` |
| `am_pm_ingredient_notes` | `String` (JSON object) | Yes (optional `data.ingredientNotes`) | `IngredientNotesNotifier`, `BackupService`, `IngredientGuideView` | `IngredientNotesNotifier`, `BackupService` |
| `am_pm_theme_mode` | `String` (legacy `bool` tolerated on read) | Yes (`data.themeMode`) | `ThemeModeNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ThemeModeNotifier`, `BackupService` |
| `am_pm_theme_options` | `String` (JSON object) | No (UI-only preference) | `ThemeOptionsNotifier`, `AmPmApp`, `RemindersView` | `ThemeOptionsNotifier` |
| `am_pm_minimal_mode` | `bool` | No (UI-only preference) | `MinimalModeNotifier`, `DailyLogView`, `RemindersView` | `MinimalModeNotifier` |
| `am_pm_online_features` | `bool` | No (UI-only preference; missing = `true`; corrupt preserved under `am_pm_corrupt_online_features_<ts>`) | `OnlineFeaturesNotifier`, `RemindersView`, `AddProductBottomSheet` | `OnlineFeaturesNotifier` |
| `am_pm_gemini_enabled` | `bool` | No (UI-only preference; missing = `true`; corrupt preserved under `am_pm_corrupt_gemini_enabled_<ts>`) | `GeminiSettingsNotifier`, `GeminiSettingsSection`, `AddProductBottomSheet` | `GeminiSettingsNotifier` |
| `am_pm_gemini_consent_accepted` | `bool` | No (device-local consent flag; missing = `false`; corrupt preserved under `am_pm_corrupt_gemini_consent_<ts>`) | `GeminiSettingsNotifier`, `AddProductBottomSheet` | `GeminiSettingsNotifier` |
| `am_pm_weather_uv` | `String` (JSON object) | No (device-local opt-in flag, rounded ~1.1 km city location, and last weather snapshot) | `WeatherNotifier`, `WeatherSettingsSection`, `TodayWeatherCard` | `WeatherNotifier` |
| `am_pm_currency_label` | `String` | No (UI-only preference) | `CurrencyLabelNotifier`, `TrackProductView`, `AddProductBottomSheet`, `RemindersView` | `CurrencyLabelNotifier` |
| `am_pm_retinol_ramp_up` | `String` (JSON object) | No (device-local progress) | `RetinolRampUpNotifier`, `RemindersView` | `RetinolRampUpNotifier` |
| `am_pm_travel_mode` | `String` (JSON object) | No (device-local trip range) | `TravelModeNotifier`, `DailyLogView`, `TravelModeView` | `TravelModeNotifier` |
| `am_pm_onboarding_completed` | `bool` | No | `OnboardingWizardView` | `OnboardingWizardView` |
| `am_pm_demo_mode_active` | `bool` | No | `RemindersView` (backup guard) | `OnboardingWizardView` |
| `am_pm_hint_today_dismissed` | `bool` | No | `DailyLogView` | `DailyLogView` |
| `am_pm_hint_shelf_dismissed` | `bool` | No | `TrackProductView` | `TrackProductView` |
| `am_pm_last_backup_at` | `String` (ISO-8601) | No | `LastBackupNotifier` | `LastBackupNotifier` |
| `am_pm_corrupt_<name>_<timestamp>` | `String` (raw preserved payload) | No | Manual inspection only | `SessionManager.preserveCorruptValue` |

## 2. Hive JSON Shapes & Validation Limits

### `am_pm_products_list` (`SkinCareProduct`)

JSON array of product objects (`lib/features/track_product/domain/models/skincare_product.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `id` | `int` | Yes | Generated via `SkinCareProduct.generateId` on migration | Unique integer in `1..2147482999`. Values `>= 2147483000` are reserved for routine notifications. Enforced strictly by `BackupCodec.decode` and on product creation/load migration. |
| `name` | `String` | Yes | `""` | Non-empty after trim in UI and `BackupCodec.decode`. |
| `type` | `String` | Yes | `"serum"` | Enum: `cleanser`, `toner`, `serum`, `treatment`, `moisturizer`, `sunscreen`, `mask`. |
| `useTime` | `String` | Yes | `"both"` | Enum: `am`, `pm`, `both`. |
| `actives` | `Array<String>` | Yes | `[]` | Subset of: `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`, `azelaicAcid`, `vitaminC`, `bha`, `benzoylPeroxide`, `tranexamicAcid`. |
| `openedDate` | `int` | No (omitted if null) | `null` | Unix epoch milliseconds. |
| `expiryDate` | `int` | No (omitted if null) | `null` | Unix epoch milliseconds. |
| `expiryReminder` | `String` | No (omitted if null) | `null` | `"1 week before"`, `"2 weeks before"`, or `"1 month before"` (enum names also accepted on read). Forced to `null` whenever `expiryDate == null`. |
| `note` | `String` | No (omitted if null/empty) | `null` | Optional short usage reminder (`1.12.0+`), max `80` characters (`SkinCareProduct.maxNoteLength`). Trimmed; empty becomes `null`. Strict in `BackupCodec.decode`. |
| `rating` | `int` | No (omitted if null) | `null` | Optional integer rating `1..5` (`1.13.0+`). Lenient locally (`null`); strict in `BackupCodec.decode`. |
| `waitMinutes` | `int` | No (omitted if `0`) | `0` | Optional whole-minute wait timer `0..10` (`1.14.0+`). `0` = none. Lenient locally (`0`); strict in `BackupCodec.decode`. |
| `testing` | `bool` | No (omitted if `false`) | `false` | Optional display-only flag (`1.14.0+`). Lenient locally (`false`); strict in `BackupCodec.decode`. |
| `status` | `String` | No (omitted if `"Active"`) | `"Active"` | Optional display-only lifecycle status (`1.15.0+`): `"Active"`, `"Finished"`, or `"Paused"`. Lenient locally (`"Active"`); strict in `BackupCodec.decode`. |
| `priceCents` | `int` | No (omitted if null) | `null` | Optional purchase price in whole cents (`1.15.0+`, `>= 0`). Lenient locally (`null`); strict in `BackupCodec.decode`. |
| `purchasedOn` | `String` | No (omitted if null) | `null` | Optional purchase date as strict calendar `"yyyy-MM-dd"` (`1.15.0+`). Lenient locally (`null`); strict in `BackupCodec.decode`. |
| `concentration` | `String` | No (omitted if null/empty) | `null` | Optional display-only active concentration label (`1.16.0+`, max `20` chars after trim). Lenient locally (`null`); strict in `BackupCodec.decode`. |
| `paoMonths` | `int` | No (omitted if null) | `null` | Optional Period After Opening in months (`1..60`, `AMPM-008`). Used by `effectiveExpiryDate` when `expiryDate` is unset. Lenient locally; strict in `BackupCodec.decode`. |
| `pinnedWeekdays` | `Array<int>` | No (omitted if empty) | `[]` | Optional ISO weekdays `1..7` pinning the product to specific days (`AMPM-052`). Safety rules in `RoutinePlanner` still apply. Strict in `BackupCodec.decode`. |
| `stepOrderLock` | `int` | No (omitted if null) | `null` | Optional 1-based step position lock (`1..20`, `AMPM-052`). Sunscreens remain last in AM. Strict in `BackupCodec.decode`. |
| `volumeMl` | `int` | No (omitted if null) | `null` | Optional product volume in ml/g (`1..2000`, `AMPM-067`) for carry-on liquid checks. Lenient locally; strict in `BackupCodec.decode`. |
| `emptyCount` | `int` | No (omitted if `0`) | `0` | Optional empties repurchase counter (`0..999`, `AMPM-017`). Lenient locally (`0`); strict in `BackupCodec.decode`. |
| `photoPath` | `String` | No (omitted if null/empty) | `null` | Optional local on-device photo file path (`AMPM-017`; durable `<filesDir>/photos/*.jpg` in `1.20.1+`). Trimmed; empty becomes `null`. Strict non-empty string if present in `BackupCodec.decode`. |
| `zone` | `String` | No (omitted if `"face"`) | `"face"` | Target application zone (`AMPM-082`): `"face"`, `"neckChest"`, `"back"`, `"lips"`. Lenient locally (`"face"`); strict in `BackupCodec.decode`. |

### `am_pm_daily_logs` (`Map<String, DailyLogRecord>`)

JSON object keyed by local calendar date `"yyyy-MM-dd"` (`lib/features/daily_log/domain/daily_log_record.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `<dateKey>` | `String` (object key) | Yes | — | Strict valid calendar date `"yyyy-MM-dd"` (enforced by `StreakCalculator.parseDateKey` and `BackupCodec.decode`). |
| `am` | `Array<int>` | Yes | `[]` | Sorted list of checked morning product IDs. |
| `pm` | `Array<int>` | Yes | `[]` | Sorted list of checked night product IDs. |
| `done` | `bool` | Yes | `false` | `true` iff at least one section has steps and every non-empty section has all planned product IDs checked. |
| `skipReason` | `String` | No (omitted if null) | `null` | Optional skip reason tag (`1.13.0+`) from `kSkipReasons`: `"Tired"`, `"Irritated skin"`, `"Travelling"`, `"Out of product"`, `"Forgot"`, `"Other"`. Unknown local values fall back to `"Other"`; strict in `BackupCodec.decode`. |
| `skinCheckIn` | `Array<String>` | No (omitted if empty) | `[]` | Optional multi-select daily skin check-in tags (`1.14.0+`) from `kSkinCheckInTags`: `"Calm"`, `"Oily"`, `"Dry"`, `"Irritated"`, `"Breakout"`, `"Dull"`. Unknown local tags ignored; strict in `BackupCodec.decode`. |

### `am_pm_reminder_settings` (`ReminderSettings`)

JSON object (`lib/features/reminders/domain/reminder_settings.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `morningEnabled` | `bool` | Yes | `false` | `true` or `false`. |
| `morningTime` | `Object` (`{hour, minute}`) | Yes | `{"hour": 7, "minute": 30}` | `hour`: `0..23`, `minute`: `0..59`. |
| `nightEnabled` | `bool` | Yes | `false` | `true` or `false`. |
| `nightTime` | `Object` (`{hour, minute}`) | Yes | `{"hour": 21, "minute": 30}` | `hour`: `0..23`, `minute`: `0..59`. |
| `weekendTimesEnabled` | `bool` | No (omitted at default) | `false` | Optional separate Saturday/Sunday times (`AMPM-046`). |
| `weekendMorningTime` | `Object` (`{hour, minute}`) | No | `{"hour": 9, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `weekendNightTime` | `Object` (`{hour, minute}`) | No | `{"hour": 22, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `quietHoursEnabled` | `bool` | No (omitted at default) | `false` | Defers reminders inside `[quietHoursStart, quietHoursEnd)` to `quietHoursEnd` and suppresses follow-up nudges (`AMPM-046`). |
| `quietHoursStart` | `Object` (`{hour, minute}`) | No | `{"hour": 23, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `quietHoursEnd` | `Object` (`{hour, minute}`) | No | `{"hour": 7, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `followUpEnabled` | `bool` | No (omitted at default) | `false` | Optional 30-min follow-up nudge (`AMPM-045`). |
| `sunscreenReapplyEnabled` | `bool` | No (omitted at default) | `false` | Optional midday sunscreen reapply prompt (`AMPM-047`). |
| `sunscreenReapplyTime` | `Object` (`{hour, minute}`) | No | `{"hour": 13, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `streakReminderEnabled` | `bool` | No (omitted at default) | `false` | Optional evening streak check-in prompt (`AMPM-048`). |
| `streakReminderTime` | `Object` (`{hour, minute}`) | No | `{"hour": 22, "minute": 0}` | `hour`: `0..23`, `minute`: `0..59`. |
| `pausedUntil` | `String` | No (omitted if null) | `null` | Local resume date `"yyyy-MM-dd"`. Auto-cleared once `today >= pausedUntil`. |
| `pausedDates` | `Array<String>` | No (omitted if empty) | `[]` | Sorted unique `"yyyy-MM-dd"` dates covered by pauses. Stored inside `am_pm_reminder_settings` in Hive; exported as top-level `data.pausedDates` in backup JSON. |

### `am_pm_routine_config` (`RoutineConfig`)

JSON object (`lib/features/routine/domain/routine_models.dart`):

| Field | Type | Required | Default | Validation / Limits |
|---|---|---|---|---|
| `retinolNights` | `int` | Yes | `2` | `0..3` (`RoutineConfig.maxRetinolNights`). |
| `ahaNights` | `int` | Yes | `1` | `0..3` (`RoutineConfig.maxAhaNights`). |
| `maskNights` | `int` | Yes | `1` | `0..(7 - retinolNights - ahaNights)` (`RoutineConfig.maxMaskNightsFor`). |
| `bufferRetinol` | `bool` | No (missing -> `false`) | `false` | Optional boolean (`1.11.0+`). If present, must be a `bool`; any other value fails strict decode. |

- Experience level (`Beginner` `1/1/1`, `Intermediate` `2/1/1`, `Advanced` `3/2/1`, `Custom`) is derived via `experienceLevelFor(RoutineConfig)` and is not stored in Hive or backups.
- On Hive load, `1.3.0` values within `0..7` that exceed `1.3.1` limits are clamped instead of discarded, and missing `bufferRetinol` defaults to `false`. Out-of-range or malformed payloads trigger corrupt-value preservation and fall back to defaults (`2, 1, 1, bufferRetinol: false`).

### `am_pm_day_overrides` (`Map<String, DaySlotOverrides>`)

JSON object keyed by local calendar date `"yyyy-MM-dd"` (`lib/features/routine/domain/day_override.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `<dateKey>` | `String` (object key) | Yes | — | Strict valid calendar date `"yyyy-MM-dd"`. Entries older than `60` days (`dayOverrideRetentionDays`) are pruned on load. |
| `morning` | `String` | No (omitted if null) | `null` | Allowed wire values: `"skip_active"`, `"skip_slot"`. Swaps are disallowed on `morning`. |
| `night` | `String` | No (omitted if null) | `null` | Allowed wire values: `"skip_active"`, `"skip_slot"`, `"swap_rest"`, `"swap_retinol"`, `"swap_aha"`, `"swap_mask"`. |

- Each date entry must include at least one of `morning` or `night`; empty date entries are omitted on encode and rejected by `BackupCodec.decode`.

### `am_pm_irritation_mode` (`IrritationMode`)

JSON object (`lib/features/routine/domain/irritation_mode.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `startDate` | `String` | Yes | — | Strict local calendar date `"yyyy-MM-dd"`. |
| `endDate` | `String` | Yes | — | Strict local calendar date `"yyyy-MM-dd"`, `>= startDate`, inclusive length `1..30` days (`minDurationDays..maxDurationDays`). |
| `severity` | `String` | Yes | — | Enum wire value: `"mild"` (suggests 3d), `"moderate"` (suggests 7d), `"strong"` (suggests 14d). |
| `gentleRestart` | `bool` | Yes | — | Enables the 7-day restart window (`endDate + 1 .. endDate + 7`, max 1 Retinol + 1 AHA). |
| `endedEarly` | `bool` | No (omitted if false) | `false` | When `true`, mode is inactive and cleared past expiration / on load. |

### `am_pm_avoid_list` (`List<String>`)

JSON array of user-defined ingredient strings (`lib/features/track_product/domain/avoid_list.dart`, `avoid_list_notifier.dart`):

- Max `20` entries (`maxAvoidListEntries`), each non-empty after trim and at most `40` characters (`maxAvoidEntryLength`), with case-insensitive deduplication.
- Deleted when empty; corrupt payloads preserved under `am_pm_corrupt_avoid_list_<ts>`.
- Informational substring matching only against product `name` and `note` in `AddProductBottomSheet` and `WishlistCheckerView`; never blocks saving or alters routines.

### `am_pm_skin_diary` (`List<SkinDiaryEntry>`)

JSON array of local-only skin diary entries (`lib/features/daily_log/domain/skin_diary_entry.dart`, `AMPM-013`):

- Max `200` entries (`SkinDiaryEntry.maxEntries`).
- Fields: `id` (non-empty `String`), `date` (`int` epoch ms normalized to local midnight), optional `photoPath` (local path `String`), optional `zones` (subset of `kSkinDiaryZones`: `Full face`, `Forehead`, `Cheeks`, `Chin`, `Nose`, `Neck & chest`), optional `note` (`String`, clamped to `300` chars).
- Included in `schemaVersion: 1` backups (`data.skinDiary`, metadata & local path strings only); deleted when empty.

### `am_pm_wishlist` (`List<WishlistItem>`)

JSON array of offline wishlist items (`lib/features/track_product/domain/purchase_checker.dart`, `AMPM-057`):

- Max `50` items (`WishlistItem.maxItems`).
- Fields: `id` (non-empty `String`), `name` (non-empty `String`), `type` (`ProductType.name`), `useTime` (`UseTime.name`), `actives` (sorted `ActiveIngredient.name[]`), optional `ingredientsText` (`String`).
- Included in `schemaVersion: 1` backups (`data.wishlist`); deleted when empty.

### `am_pm_routine_templates` (`List<RoutineTemplate>`)

JSON array of user-saved custom routine schedule templates (`lib/features/routine/domain/routine_template.dart`, `AMPM-016`):

- Max `20` custom templates (`RoutineTemplate.maxCustomTemplates`), name `<= 40` chars (`maxNameLength`). Three built-in presets (`Minimal 3-step`, `Barrier repair`, `Scar & tone focused`) are defined in code and never stored.
- Fields: `id` (non-empty `String`), `name` (non-empty `String`), `description` (`String`), `config` (`RoutineConfig` JSON).
- Included in `schemaVersion: 1` backups (`data.routineTemplates`, custom templates only); deleted when empty.

### `am_pm_ingredient_notes` (`Map<String, String>`)

JSON object mapping ingredient guide entry ID -> personal note (`lib/features/track_product/domain/ingredient_guide.dart`, `AMPM-041`):

- Each note trimmed and clamped to `200` chars (`IngredientGuideRules.maxNoteLength`).
- Included in `schemaVersion: 1` backups (`data.ingredientNotes`); deleted when empty.

### Device-Local JSON Objects (Excluded from Backups)

- **`am_pm_theme_options` (`ThemeOptions`):** `{"amoledDark": bool, "accent": "rose"|"sage"|"slate"|"amber"|"plum"}` (`lib/cores/constants/theme.dart`, `AMPM-072`).
- **`am_pm_retinol_ramp_up` (`RetinolRampUp`):** `{"startDate": "yyyy-MM-dd", "currentNights": 1..3}` (`lib/features/routine/domain/retinol_ramp_up.dart`, `AMPM-007`).
- **`am_pm_travel_mode` (`TravelMode`):** `{"startDate": "yyyy-MM-dd", "endDate": "yyyy-MM-dd", "checkCarryOnVolume": bool}` (`lib/features/routine/domain/travel_mode.dart`, `AMPM-067`).

### Simple Scalar Hive Keys

| Key | Type | Default | Allowed Values / Notes |
|---|---|---|---|
| `am_pm_theme_mode` | `String` | `"system"` | `"system"`, `"light"`, `"dark"`. Legacy `bool` (`true` -> `"dark"`, `false` -> `"light"`) tolerated on read. |
| `am_pm_minimal_mode` | `bool` | `false` | `true` enables Today minimal layout (current slot + big Done button). Excluded from backups (UI-only preference); reset to `false` by **Reset to defaults**. |
| `am_pm_currency_label` | `String` | `"RM"` | Free-form currency label shown next to optional product prices (max `10` chars after trim; empty resets to `"RM"`). Excluded from backups (UI-only preference). |
| `am_pm_onboarding_completed` | `bool` | `false` | `true` once onboarding wizard is completed or skipped. |
| `am_pm_demo_mode_active` | `bool` | `false` | `true` while sample demo shelf is active; triggers backup confirmation guard in Settings. |
| `am_pm_hint_today_dismissed` | `bool` | `false` | `true` once dismissed. |
| `am_pm_hint_shelf_dismissed` | `bool` | `false` | `true` once dismissed. |
| `am_pm_last_backup_at` | `String` | `null` | ISO-8601 timestamp string; written only when share sheet reports `ShareResultStatus.success`. |

## 3. Corrupt-Value Backup Keys

When startup decoding fails for a persisted key (including non-`bool` values read via `SessionManager.getBool`), `SessionManager.preserveCorruptValue` copies the raw value before falling back to empty/default state so later user edits never silently overwrite it:

- **Key pattern:** `am_pm_corrupt_<name>_<timestamp>` where `<timestamp>` is `DateTime.now().millisecondsSinceEpoch`.
- **Retention:** Latest 1 copy per `<name>` (older `am_pm_corrupt_<name>_*` keys are deleted when a newer copy is written).
- **Defined `<name>` values:**

| `<name>` | Source Hive Key | Caller |
|---|---|---|
| `products` | `am_pm_products_list` | `ProductNotifier._initializeState` |
| `daily_logs` | `am_pm_daily_logs` | `DailyLogNotifier._readFromStorage` |
| `reminder_settings` | `am_pm_reminder_settings` | `ReminderSettingsNotifier._load` |
| `routine_config` | `am_pm_routine_config` | `RoutineConfigNotifier._loadInitial` |
| `day_overrides` | `am_pm_day_overrides` | `DayOverridesNotifier._load` |
| `irritation_mode` | `am_pm_irritation_mode` | `IrritationModeNotifier._load` |
| `theme_mode` | `am_pm_theme_mode` | `ThemeModeNotifier._loadInitialThemeMode` |
| `theme_options` | `am_pm_theme_options` | `ThemeOptionsNotifier._loadInitial` |
| `minimal_mode` | `am_pm_minimal_mode` | `MinimalModeNotifier._loadInitial` |
| `currency_label` | `am_pm_currency_label` | `CurrencyLabelNotifier._loadInitial` |
| `avoid_list` | `am_pm_avoid_list` | `AvoidListNotifier._loadInitial` |
| `ingredient_notes` | `am_pm_ingredient_notes` | `IngredientNotesNotifier._loadInitial` |
| `skin_diary` | `am_pm_skin_diary` | `SkinDiaryNotifier._load` |
| `retinol_ramp_up` | `am_pm_retinol_ramp_up` | `RetinolRampUpNotifier._load` |
| `wishlist` | `am_pm_wishlist` | `WishlistNotifier._load` |
| `travel_mode` | `am_pm_travel_mode` | `TravelModeNotifier._load` |
| `routine_templates` | `am_pm_routine_templates` | `RoutineTemplatesNotifier._load` |

## 4. Notification IDs & Channels

AM/PM uses two disjoint notification ID ranges and never calls `cancelAllNotifications()`:

| Feature | Android Channel ID | Channel Name | ID Range | Payload(s) | Owner |
|---|---|---|---|---|---|
| Product expiry reminders | `am_pm_expiry_reminder_channel` | `AM/PM Expiry Reminders` | `1..2147482999` (`product.id`) | `product:expiry` | `ProductNotifier` |
| Weekly routine reminders | `am_pm_reminders` | `Routine reminders` | `2147483002..2147483015` (`2147483000 + weekday*2 + slot`, `weekday` `1..7`, `slot` `0`=AM / `1`=PM) | `routine:morning`, `routine:night` | `RoutineReminderService` |
| One-shot routine snoozes | `am_pm_reminders` | `Routine reminders` | `2147483100` (Morning), `2147483101` (Night) | `routine:morning`, `routine:night` | `routine_notification_action_handler` / `DailyLogNotifier` / `RoutineReminderService` |
| Today-only override one-shots | `am_pm_reminders` | `Routine reminders` | `2147483102` (Morning), `2147483103` (Night) | `routine:morning`, `routine:night` | `RoutineReminderService` / `DailyLogNotifier` / `DayOverridesNotifier` / `routine_notification_action_handler` / `HomeWidgetService` |
| 30-min follow-up nudge one-shots (`AMPM-045`) | `am_pm_reminders` | `Routine reminders` | `2147483104` (Morning), `2147483105` (Night) | `routine:morning`, `routine:night` | `RoutineReminderService` / `DailyLogNotifier` / `routine_notification_action_handler` |
| Midday sunscreen reapply (`AMPM-047`) | `am_pm_reminders` | `Routine reminders` | `2147483110` | `routine:morning` | `RoutineReminderService` |
| Evening streak check-in (`AMPM-048`) | `am_pm_reminders` | `Routine reminders` | `2147483111` | `routine:night` | `RoutineReminderService` / `DailyLogNotifier` |
| Irritation mode & gentle restart one-shots | `am_pm_reminders` | `Routine reminders` | `2147483200..2147483273` (`2147483200 + dayIndex*2 + slot`, `dayIndex` `0..36`) | `routine:morning`, `routine:night` | `RoutineReminderService` / `DailyLogNotifier` / `routine_notification_action_handler` / `HomeWidgetService` |

Reserved band: `2147483000..2147483647` is reserved for system/routine reminders, snoozes, overrides, nudges, and irritation-mode/restart one-shots; product IDs are strictly capped at `2147482999`. Notification actions use action IDs `routine_done` and `routine_snooze`.

## 5. Android Widget Cache (`SharedPreferences`: `am_pm_widget_prefs`)

Owned by `RoutineWidgetProvider.kt`, `StreakWidgetProvider.kt`, `ExpiringSoonWidgetProvider.kt`, and `AmPmWidgetBridgePlugin.kt` (local Android plugin `packages/am_pm_widget_bridge`, registered via `GeneratedPluginRegistrant` on every Flutter engine—UI, widget headless, and notification headless) and written by `HomeWidgetService` (`MethodChannel('com.example.am_pm/widget')` and background channel `com.example.am_pm/widget_background`). Excluded from offline backups.

| Preference Key | Type | Purpose |
|---|---|---|
| `widget_callback_handle` | `Long` | Flutter AOT callback handle for `homeWidgetBackgroundEntryPoint` used when tapping **Done** while the app process is closed. |
| `widget_snapshot` | `String` (JSON object) | Precomputed daily AM & PM render snapshot (`WidgetDaySnapshot.toJson()`). |

### `widget_snapshot` JSON Shape

| Field | Type | Required | Notes |
|---|---|---|---|
| `dateKey` | `String` | Yes | Local date `"yyyy-MM-dd"`. If `dateKey != today`, `RoutineWidgetProvider.onUpdate` triggers `refreshWidget`. |
| `themeMode` | `String` | Yes | `"system"`, `"light"`, or `"dark"`. |
| `streak` | `int` | Yes | Current streak count. |
| `streakText` | `String` | Yes | `"Streak: N day(s)"` (also read by `StreakWidgetProvider`). |
| `expiringSoonText` | `String` | Yes | Compact summary of non-finished products expiring within 30 days, or `"No products expiring soon"` (read by `ExpiringSoonWidgetProvider`). |
| `am`, `pm` | `Object` (`WidgetSlotSummary`) | Yes | Slot objects selected by local hour (`< 15:00` -> `am`, `>= 15:00` -> `pm`). |

Each `am` / `pm` `WidgetSlotSummary` object contains:

| Field | Type | Required | Notes |
|---|---|---|---|
| `slot` | `String` | Yes | `"morning"` or `"night"`. |
| `slotName` | `String` | Yes | `"Morning"` or `"Night"`. |
| `stepCount` | `int` | Yes | Total steps in slot. |
| `stepCountText` | `String` | Yes | `"N step(s)"`. |
| `stepNames` | `Array<String>` | Yes | Up to 3 product names in routine order. |
| `isDone` | `bool` | Yes | `true` if all planned steps in the slot are checked. |
| `isBlocked` | `bool` | Yes | `true` when the slot has no steps. |
| `isSkipped` | `bool` | Yes | `true` when the user skipped the slot for today; widget shows `"Skipped today"` and hides steps and the **Done** button. |
| `nightLabel` | `String` | No (omitted if null) | Night label (`"Recovery night"`, `"Retinol night"`, `"AHA night"`, `"Mask night"`, `"Rest night"`) for `pm` when not skipped or blocked. |
| `streak` | `int` | Yes | Current streak count. |
| `streakText` | `String` | Yes | `"Streak: N day(s)"`. |
| `emptyMessage` | `String` | No (omitted if null) | `"Add products in the app"` when `isBlocked == true`. |

## 6. Backup Consistency Summary

Exact backup envelope, validation failures, and atomic 12-key restore ordering (`themeMode` -> `routineConfig` -> `reminderSettings` -> `dailyLogs` -> `dayOverrides` -> `irritationMode` -> `avoidList` -> `skinDiary` -> `wishlist` -> `routineTemplates` -> `ingredientNotes` -> `products` last, with snapshot rollback on failure) are specified in [BACKUP_FORMAT.md](BACKUP_FORMAT.md). Both documents share identical field names, `1..2147482999` product ID rules, all optional product/log/reminder fields, `RoutineConfig` limits, optional section handling, device-local exclusion rules, and clearing of expired `irritationMode` on apply.
