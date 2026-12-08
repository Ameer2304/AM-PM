# AM/PM Data Dictionary

- **Version:** `1.16.0` (`1.16.0+25`)
- **Last updated:** 2026-12-07
- **Backup schema companion:** [BACKUP_FORMAT.md](BACKUP_FORMAT.md) (`schemaVersion: 1`)

All app persistence is local to the Android device. Flutter state lives in one Hive box (`am_pm_local_cache` via `lib/cores/utils/session_manager.dart`), and the Android home screen widget caches its latest render snapshot in Android `SharedPreferences` (`am_pm_widget_prefs`).

## 1. Hive Keys (`am_pm_local_cache`)

| Key | Stored Type | In Backup? | Readers | Writers |
|---|---|---|---|---|
| `am_pm_products_list` | `String` (JSON array) | Yes (`data.products`) | `ProductNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ProductNotifier`, `BackupService` |
| `am_pm_daily_logs` | `String` (JSON object) | Yes (`data.dailyLogs`) | `DailyLogNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `DailyLogNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` |
| `am_pm_reminder_settings` | `String` (JSON object) | Yes (`data.reminderSettings` + `data.pausedDates`) | `ReminderSettingsNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ReminderSettingsNotifier`, `BackupService` |
| `am_pm_routine_config` | `String` (JSON object) | Yes (optional `data.routineConfig`) | `RoutineConfigNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `RoutineConfigNotifier`, `BackupService` |
| `am_pm_day_overrides` | `String` (JSON object) | Yes (optional `data.dayOverrides`) | `DayOverridesNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `DayOverridesNotifier`, `BackupService` |
| `am_pm_irritation_mode` | `String` (JSON object) | Yes (optional `data.irritationMode`) | `IrritationModeNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `IrritationModeNotifier`, `BackupService` |
| `am_pm_avoid_list` | `String` (JSON array) | Yes (optional `data.avoidList`) | `AvoidListNotifier`, `BackupService`, `AddProductBottomSheet`, `AvoidListView` | `AvoidListNotifier`, `BackupService` |
| `am_pm_theme_mode` | `String` (legacy `bool` tolerated on read) | Yes (`data.themeMode`) | `ThemeModeNotifier`, `BackupService`, `homeWidgetBackgroundEntryPoint`, `onDidReceiveBackgroundNotificationResponse` | `ThemeModeNotifier`, `BackupService` |
| `am_pm_minimal_mode` | `bool` | No (UI-only preference) | `MinimalModeNotifier`, `DailyLogView`, `RemindersView` | `MinimalModeNotifier` |
| `am_pm_currency_label` | `String` | No (UI-only preference) | `CurrencyLabelNotifier`, `TrackProductView`, `AddProductBottomSheet`, `RemindersView` | `CurrencyLabelNotifier` |
| `am_pm_ingredient_notes` | `String` (JSON object) | No (local-only notes) | `IngredientNotesNotifier`, `IngredientGuideView` | `IngredientNotesNotifier` |
| `am_pm_retinol_ramp_up` | `String` (JSON object) | No (local-only progress) | `RetinolRampUpNotifier`, `RemindersView` | `RetinolRampUpNotifier` |
| `am_pm_onboarding_completed` | `bool` | No | `OnboardingWizardView` | `OnboardingWizardView` |
| `am_pm_demo_mode_active` | `bool` | No | `RemindersView` | `OnboardingWizardView` |
| `am_pm_wishlist` | `String` (JSON array) | No (local-only wishlist) | `WishlistNotifier`, `WishlistCheckerView` | `WishlistNotifier` |
| `am_pm_travel_mode` | `String` (JSON object) | No (local-only trip range) | `TravelModeNotifier`, `DailyLogView`, `TravelModeView` | `TravelModeNotifier` |
| `am_pm_routine_templates` | `String` (JSON array) | No (local-only templates) | `RoutineTemplatesNotifier`, `RoutineTemplatesView` | `RoutineTemplatesNotifier` |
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
| `note` | `String` | No (omitted if null/empty) | `null` | Optional short usage reminder (`1.12.0+`), e.g. `"wait 2 min"`. Trimmed; empty becomes `null`. Max `80` characters (`SkinCareProduct.maxNoteLength`), enforced in UI, model (`fromJson`), and `BackupCodec.decode` (non-string or length `> 80` fails decode). |
| `rating` | `int` | No (omitted if null) | `null` | Optional integer rating `1..5` (`1.13.0+`, `SkinCareProduct.minRating..maxRating`). Missing or out-of-range/non-int reads as `null` locally; in `BackupCodec.decode`, a present non-int or out-of-range value fails decode (`invalidProduct`). |
| `waitMinutes` | `int` | No (omitted if `0`) | `0` | Optional whole-minute wait timer `0..10` (`1.14.0+`, `SkinCareProduct.minWaitMinutes..maxWaitMinutes`). `0` = none; existing `note` is never parsed. Missing or out-of-range/non-int reads as `0` locally; in `BackupCodec.decode`, a present non-int or out-of-range value fails decode (`invalidProduct`). |
| `testing` | `bool` | No (omitted if `false`) | `false` | Optional display-only flag (`1.14.0+`, `"Trying this product"` -> Shelf `"Testing"` chip). Missing or non-bool reads as `false` locally; in `BackupCodec.decode`, a present non-bool value fails decode (`invalidProduct`). |
| `status` | `String` | No (omitted if `"Active"`) | `"Active"` | Optional display-only lifecycle status (`1.15.0+`): `"Active"`, `"Finished"`, or `"Paused"`. Missing or unknown values read as `"Active"` locally; in `BackupCodec.decode`, a present unknown/non-string value fails decode (`invalidProduct`). |
| `priceCents` | `int` | No (omitted if null) | `null` | Optional purchase price in whole cents (`1.15.0+`, `>= 0`). Missing, negative, or non-int reads as `null` locally; in `BackupCodec.decode`, a present negative or non-int value fails decode (`invalidProduct`). |
| `purchasedOn` | `String` | No (omitted if null) | `null` | Optional purchase date as strict calendar `"yyyy-MM-dd"` (`1.15.0+`). Invalid/non-string reads as `null` locally; in `BackupCodec.decode`, a present invalid string or non-string fails decode (`invalidProduct`). |
| `concentration` | `String` | No (omitted if null/empty) | `null` | Optional display-only active concentration label (`1.16.0+`, max `20` chars after trim). Missing, empty, non-string, or `> 20` chars reads as `null` locally; in `BackupCodec.decode`, a present non-string or `> 20`-char string fails decode (`invalidProduct`). |
| `paoMonths` | `int` | No (omitted if null) | `null` | Optional Period After Opening in months (`1..60`, `AMPM-008`). Used by `effectiveExpiryDate` when `expiryDate` is unset. Lenient on local read; validated in `BackupCodec.decode`. |
| `pinnedWeekdays` | `Array<int>` | No (omitted if empty) | `[]` | Optional ISO weekdays `1..7` pinning the product to specific days (`AMPM-052`). Safety rules in `RoutinePlanner` still apply. Validated in `BackupCodec.decode`. |
| `stepOrderLock` | `int` | No (omitted if null) | `null` | Optional 1-based step position lock (`1..20`, `AMPM-052`). Sunscreens remain last in AM. Validated in `BackupCodec.decode`. |
| `volumeMl` | `int` | No (omitted if null) | `null` | Optional product volume in ml/g (`1..2000`, `AMPM-067`) for carry-on liquid checks. Lenient on local read; validated in `BackupCodec.decode`. |

### `am_pm_daily_logs` (`Map<String, DailyLogRecord>`)

JSON object keyed by local calendar date `"yyyy-MM-dd"` (`lib/features/daily_log/domain/daily_log_record.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `<dateKey>` | `String` (object key) | Yes | — | Strict valid calendar date `"yyyy-MM-dd"` (enforced by `StreakCalculator.parseDateKey` and `BackupCodec.decode`). |
| `am` | `Array<int>` | Yes | `[]` | Sorted list of checked morning product IDs. |
| `pm` | `Array<int>` | Yes | `[]` | Sorted list of checked night product IDs. |
| `done` | `bool` | Yes | `false` | `true` iff at least one section has steps and every non-empty section has all planned product IDs checked. |
| `skipReason` | `String` | No (omitted if null) | `null` | Optional skip reason tag (`1.13.0+`) from fixed set `kSkipReasons`: `"Tired"`, `"Irritated skin"`, `"Travelling"`, `"Out of product"`, `"Forgot"`, `"Other"`. Only valid on a skipped slot; clearing the skip clears it. Unknown/non-string values on local read fall back to `"Other"`; in `BackupCodec.decode`, any present value outside `kSkipReasons` rejects the entire import (`invalidSection`). |
| `skinCheckIn` | `Array<String>` | No (omitted if empty) | `[]` | Optional multi-select daily skin check-in tags (`1.14.0+`) from fixed set `kSkinCheckInTags`: `"Calm"`, `"Oily"`, `"Dry"`, `"Irritated"`, `"Breakout"`, `"Dull"`. Missing = none; unknown/non-string entries ignored on local read; canonical order preserved on encode. In `BackupCodec.decode`, wrong type or any tag outside `kSkinCheckInTags` rejects the entire import (`invalidSection`). |

### `am_pm_reminder_settings` (`ReminderSettings`)

JSON object (`lib/features/reminders/domain/reminder_settings.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `morningEnabled` | `bool` | Yes | `false` | `true` or `false`. |
| `morningTime` | `Object` (`{hour, minute}`) | Yes | `{"hour": 7, "minute": 30}` | `hour`: `0..23`, `minute`: `0..59`. |
| `nightEnabled` | `bool` | Yes | `false` | `true` or `false`. |
| `nightTime` | `Object` (`{hour, minute}`) | Yes | `{"hour": 21, "minute": 30}` | `hour`: `0..23`, `minute`: `0..59`. |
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
- On Hive load, `1.3.0` values within `0..7` that exceed `1.3.1` limits are clamped instead of discarded, and missing `bufferRetinol` defaults to `false`. Out-of-range or malformed payloads (including non-boolean `bufferRetinol`) trigger corrupt-value preservation and fall back to defaults (`2, 1, 1, bufferRetinol: false`).
- In `schemaVersion: 1` backups, `data.routineConfig` is optional for backwards compatibility (defaults to `2, 1, 1, bufferRetinol: false` when omitted; older backups without `bufferRetinol` import with `bufferRetinol: false`; rejects the whole import if present and invalid).

### `am_pm_day_overrides` (`Map<String, DaySlotOverrides>`)

JSON object keyed by local calendar date `"yyyy-MM-dd"` (`lib/features/routine/domain/day_override.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `<dateKey>` | `String` (object key) | Yes | — | Strict valid calendar date `"yyyy-MM-dd"`. Entries older than `60` days (`dayOverrideRetentionDays`) are pruned on load. |
| `morning` | `String` | No (omitted if null) | `null` | Allowed wire values: `"skip_active"`, `"skip_slot"`. Swaps are disallowed on `morning`. |
| `night` | `String` | No (omitted if null) | `null` | Allowed wire values: `"skip_active"`, `"skip_slot"`, `"swap_rest"`, `"swap_retinol"`, `"swap_aha"`, `"swap_mask"`. |

- Each date entry must include at least one of `morning` or `night`; empty date entries are omitted on encode and rejected by `BackupCodec.decode`.
- In `schemaVersion: 1` backups, `data.dayOverrides` is optional for backwards compatibility (defaults to empty `{}` when omitted; rejects the whole import with `invalidSection` if present and invalid).

### `am_pm_irritation_mode` (`IrritationMode`)

JSON object (`lib/features/routine/domain/irritation_mode.dart`):

| Field | Type | Required | Default on Read | Validation / Limits |
|---|---|---|---|---|
| `startDate` | `String` | Yes | — | Strict local calendar date `"yyyy-MM-dd"`. |
| `endDate` | `String` | Yes | — | Strict local calendar date `"yyyy-MM-dd"`, `>= startDate`, inclusive length `1..30` days (`minDurationDays..maxDurationDays`). |
| `severity` | `String` | Yes | — | Enum wire value: `"mild"` (suggests 3d), `"moderate"` (suggests 7d), `"strong"` (suggests 14d). |
| `gentleRestart` | `bool` | Yes | — | Enables the 7-day restart window (`endDate + 1 .. endDate + 7`, max 1 Retinol + 1 AHA). |
| `endedEarly` | `bool` | No (omitted if false) | `false` | When `true`, mode is inactive and cleared past expiration / on load. |

- Unknown JSON keys or invalid values fail strict decode (`preserveCorruptValue` on Hive load; `invalidSection` on backup import). Modes strictly past `effectiveEndDate` (or `endedEarly == true`) are cleared automatically on load and ignored on backup restore.
- In `schemaVersion: 1` backups, `data.irritationMode` is optional (`null` when omitted).

### `am_pm_avoid_list` (`List<String>`)

JSON array of user-defined ingredient strings (`lib/features/track_product/domain/avoid_list.dart`, `avoid_list_notifier.dart`):

- Max `20` entries (`maxAvoidListEntries`), each non-empty after trim and at most `40` characters (`maxAvoidEntryLength`), with case-insensitive deduplication.
- Deleted when empty; corrupt payloads preserved under `am_pm_corrupt_avoid_list_<ts>`.
- Informational substring matching only against product `name` and `note` in `AddProductBottomSheet`; never blocks saving or alters routines.
- In `schemaVersion: 1` backups, `data.avoidList` is optional (`[]` when omitted; rejects the whole import with `invalidSection` if present and invalid).

### Simple Scalar Hive Keys

| Key | Type | Default | Allowed Values / Notes |
|---|---|---|---|
| `am_pm_theme_mode` | `String` | `"system"` | `"system"`, `"light"`, `"dark"`. Legacy `bool` (`true` -> `"dark"`, `false` -> `"light"`) tolerated on read. |
| `am_pm_minimal_mode` | `bool` | `false` | `true` enables Today minimal layout (current slot + big Done button). Excluded from backups (UI-only preference); corrupt non-bool preserved under `am_pm_corrupt_minimal_mode_<ts>` and reads `false`; reset to `false` by **Reset to defaults**. |
| `am_pm_hint_today_dismissed` | `bool` | `false` | `true` once dismissed. |
| `am_pm_currency_label` | `String` | `"RM"` | Free-form currency label shown next to optional product prices (max `10` chars after trim; empty resets to `"RM"`). Excluded from backups (UI-only preference); corrupt payloads preserved under `am_pm_corrupt_currency_label_<ts>`. |
| `am_pm_hint_shelf_dismissed` | `bool` | `false` | `true` once dismissed. |
| `am_pm_last_backup_at` | `String` | `null` | ISO-8601 timestamp string; written only when share sheet reports `ShareResultStatus.success`. |

## 3. Corrupt-Value Backup Keys

When startup decoding fails for a persisted key, `SessionManager.preserveCorruptValue` copies the raw value before falling back to empty/default state so later user edits never silently overwrite it:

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
| `minimal_mode` | `am_pm_minimal_mode` | `MinimalModeNotifier._loadInitial` |
| `currency_label` | `am_pm_currency_label` | `CurrencyLabelNotifier._loadInitial` |
| `avoid_list` | `am_pm_avoid_list` | `AvoidListNotifier._loadInitial` |
| `ingredient_notes` | `am_pm_ingredient_notes` | `IngredientNotesNotifier._loadInitial` |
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

Reserved band: `2147483000..2147483647` is reserved for system/routine reminders, snoozes, today-only override one-shots, and irritation-mode/restart one-shots (`<= 34` pending alarms max for UI-started modes up to 14d + 7d restart; `<= 48` max for 30d backup-restored modes + 7d restart); product IDs are strictly capped at `2147482999`. Morning and Night routine notifications reuse the `routine:morning` / `routine:night` payloads across `1.4.1`–`1.7.0`; notification actions use action IDs `routine_done` and `routine_snooze`.

## 5. Android Widget Cache (`SharedPreferences`: `am_pm_widget_prefs`)

Owned by `RoutineWidgetProvider.kt` and `AmPmWidgetBridgePlugin.kt` (local Android plugin `packages/am_pm_widget_bridge`, registered via `GeneratedPluginRegistrant` on every Flutter engine—UI, widget headless, and notification headless) and written by `HomeWidgetService` (`MethodChannel('com.example.am_pm/widget')` and background channel `com.example.am_pm/widget_background`). Excluded from offline backups.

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
| `streakText` | `String` | Yes | `"Streak: N day(s)"` (also read by `StreakWidgetProvider`). |
| `expiringSoonText` | `String` | Yes | Compact summary of non-finished products expiring within 30 days, or `"No products expiring soon"` (read by `ExpiringSoonWidgetProvider`). |
| `emptyMessage` | `String` | No (omitted if null) | `"Add products in the app"` when `isBlocked == true`. |

## 6. Backup Consistency Summary

Exact backup envelope, validation failures, and atomic 7-key restore ordering (`themeMode` -> `routineConfig` -> `reminderSettings` -> `dailyLogs` -> `dayOverrides` -> `irritationMode` -> `products` last, with snapshot rollback on failure) are specified in [BACKUP_FORMAT.md](BACKUP_FORMAT.md). Both documents share identical field names, `1..2147482999` product ID rules, optional `note` (`<= 80` chars), `rating` (`1..5`), `waitMinutes` (`0..10`), and `testing` (`bool`) on products, optional `skipReason` (`kSkipReasons`) and `skinCheckIn` (`kSkinCheckInTags`) on daily logs, `RoutineConfig` limits (`0..3` retinol/AHA, `0..(7 - retinol - AHA)` mask, optional boolean `bufferRetinol`), optional `routineConfig`/`dayOverrides`/`irritationMode` handling, UI-only exclusion of `am_pm_minimal_mode`, and clearing of expired `irritationMode` on apply.
