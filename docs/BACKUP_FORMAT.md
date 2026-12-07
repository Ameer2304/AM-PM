# AM/PM Backup Format (`schemaVersion: 1`)

AM/PM exports and restores all user data offline as a single UTF-8 JSON file (`am_pm_backup_YYYY-MM-DD.json`). No cloud sync, accounts, or network permissions are used.

Codec implementation: `lib/features/backup/domain/backup_codec.dart` (pure Dart, zero Flutter imports). It reuses the existing model `toJson()` / `fromJson()` methods.

## 1. File Structure

```json
{
  "app": "am_pm",
  "schemaVersion": 1,
  "exportedAt": "2026-12-07T00:25:00.000",
  "appVersion": "1.16.0+25",
  "data": {
    "products": [
      {
        "id": 101,
        "name": "Gentle Cleanser",
        "type": "cleanser",
        "useTime": "both",
        "actives": ["centella"],
        "openedDate": 1790812800000,
        "expiryDate": 1806537600000,
        "expiryReminder": "1 week before",
        "note": "wait 2 min",
        "rating": 5,
        "waitMinutes": 2,
        "testing": true,
        "status": "Paused",
        "priceCents": 4990,
        "purchasedOn": "2026-12-01",
        "concentration": "0.5%"
      }
    ],
    "dailyLogs": {
      "2026-11-28": {
        "am": [101],
        "pm": [101],
        "done": true,
        "skinCheckIn": ["Calm", "Dry"]
      },
      "2026-11-29": {
        "am": [],
        "pm": [101],
        "done": true,
        "skipReason": "Tired"
      }
    },
    "reminderSettings": {
      "morningEnabled": true,
      "morningTime": { "hour": 7, "minute": 30 },
      "nightEnabled": false,
      "nightTime": { "hour": 21, "minute": 30 },
      "pausedUntil": "2026-12-02"
    },
    "pausedDates": ["2026-11-29", "2026-11-30", "2026-12-01"],
    "themeMode": "dark",
    "routineConfig": {
      "retinolNights": 2,
      "ahaNights": 1,
      "maskNights": 1,
      "bufferRetinol": false
    },
    "dayOverrides": {
      "2026-12-02": {
        "night": "swap_retinol"
      }
    },
    "irritationMode": {
      "startDate": "2026-12-03",
      "endDate": "2026-12-09",
      "severity": "moderate",
      "gentleRestart": true
    },
    "avoidList": ["fragrance", "essential oil"]
  }
}
```

### Top-Level Fields

| Field | Type | Required | Description |
|---|---|---|---|
| `app` | `String` | Yes | Must be `"am_pm"`. |
| `schemaVersion` | `int` | Yes | Format version. Supported value: `1`. |
| `exportedAt` | `String` | Yes | ISO-8601 timestamp when the backup was generated. |
| `appVersion` | `String` | Yes | Shared constant `kAppVersion` (`lib/cores/constants/app_version.dart`, aliased as `backupAppVersion` in `backup_codec.dart`), verified against `pubspec.yaml` by tests and `tool/release.ps1` (e.g. `"1.16.0+25"`). |
| `data` | `Object` | Yes | Container for persisted data sections (`products`, `dailyLogs`, `reminderSettings`, `pausedDates`, `themeMode`, and optional `routineConfig`, `dayOverrides`, `irritationMode`, and `avoidList`). |

### `data` Sections

1. **`products`** (`Array<Object>`): Every product on the shelf serialized via `SkinCareProduct.toJson()`:
   - `id` (`int`, required): Unique integer in `1..2147482999` (`2147483000` and above are reserved for weekday routine reminders) used for persistence and expiry notification IDs. Enforced by `BackupCodec.decode` (non-integer, `<= 0`, `> 2147482999`, or duplicate IDs reject the whole import).
   - `name` (`String`, required, non-empty).
   - `type` (`String`, required): One of `cleanser`, `toner`, `serum`, `treatment`, `moisturizer`, `sunscreen`, `mask`.
   - `useTime` (`String`, required): One of `am`, `pm`, `both`.
   - `actives` (`Array<String>`, required): Zero or more of `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`.
   - `openedDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryReminder` (`String?`, optional): `"1 week before"`, `"2 weeks before"`, or `"1 month before"` (also accepts enum names on read; cleared when `expiryDate` is null).
   - `note` (`String?`, optional — added in `1.12.0`, still `schemaVersion: 1`): Short per-product usage reminder (`<= 80` characters after trimming; omitted when null/empty). Backwards compatibility: older `schemaVersion: 1` backups without `"note"` import with no note (`null`). If present, `"note"` must be a JSON string of at most `80` characters; any non-string value (including `null`, number, boolean, or array) or string longer than `80` characters rejects the entire import with `invalidProduct`.
   - `rating` (`int?`, optional — added in `1.13.0`, still `schemaVersion: 1`): Optional integer product rating in `1..5` (omitted when null). Backwards compatibility: older `schemaVersion: 1` backups without `"rating"` import unrated (`null`). If present, `"rating"` must be a JSON integer in `1..5`; any non-integer value (including `null`, float, string, or boolean) or out-of-range integer (`< 1` or `> 5`) rejects the entire import with `invalidProduct`.
   - `waitMinutes` (`int`, optional — added in `1.14.0`, still `schemaVersion: 1`): Optional whole-minute wait timer in `0..10` (`0` = none, omitted when `0`). Backwards compatibility: older `schemaVersion: 1` backups without `"waitMinutes"` import as `0`. If present, `"waitMinutes"` must be a JSON integer in `0..10`; any non-integer value (including `null`, float, string, or boolean) or out-of-range integer (`< 0` or `> 10`) rejects the entire import with `invalidProduct`.
   - `testing` (`bool`, optional — added in `1.14.0`, still `schemaVersion: 1`): Optional display-only product testing flag (default `false`, omitted when `false`). Backwards compatibility: older `schemaVersion: 1` backups without `"testing"` import as `false`. If present, `"testing"` must be a JSON boolean; any non-boolean value (including `null`, string, or number) rejects the entire import with `invalidProduct`.
   - `status` (`String`, optional — added in `1.15.0`, still `schemaVersion: 1`): Optional display-only lifecycle status (`"Active"`, `"Finished"`, `"Paused"`; default `"Active"`, omitted when `"Active"`). Backwards compatibility: older `schemaVersion: 1` backups without `"status"` import as `"Active"`. If present, `"status"` must be one of the 3 valid strings; any other value rejects the entire import with `invalidProduct`.
   - `priceCents` (`int`, optional — added in `1.15.0`, still `schemaVersion: 1`): Optional non-negative integer price in whole cents (omitted when null). Backwards compatibility: older `schemaVersion: 1` backups without `"priceCents"` import as `null`. If present, `"priceCents"` must be a JSON integer `>= 0`; any non-integer or negative value rejects the entire import with `invalidProduct`.
   - `purchasedOn` (`String`, optional — added in `1.15.0`, still `schemaVersion: 1`): Optional local purchase date as strict ISO `"yyyy-MM-dd"` (omitted when null). Backwards compatibility: older `schemaVersion: 1` backups without `"purchasedOn"` import as `null`. If present, `"purchasedOn"` must be a valid calendar `"yyyy-MM-dd"` string; any invalid string or non-string rejects the entire import with `invalidProduct`.
   - `concentration` (`String`, optional — added in `1.16.0`, still `schemaVersion: 1`): Optional display-only active concentration label (`<= 20` characters after trimming; omitted when null/empty). Backwards compatibility: older `schemaVersion: 1` backups without `"concentration"` import as `null`. If present, `"concentration"` must be a JSON string of at most `20` characters; any non-string or over-length string rejects the entire import with `invalidProduct`.
2. **`dailyLogs`** (`Object<String, Object>`): Map keyed by valid calendar date `"yyyy-MM-dd"`. Each value comes from `DailyLogRecord.toJson()`:
   - `am` (`Array<int>`, required): Checked morning product IDs.
   - `pm` (`Array<int>`, required): Checked night product IDs.
   - `done` (`bool`, required): Whether all scheduled sections for that day were completed.
   - `skipReason` (`String?`, optional — added in `1.13.0`, still `schemaVersion: 1`): Optional skip reason tag from the fixed set `kSkipReasons` (`"Tired"`, `"Irritated skin"`, `"Travelling"`, `"Out of product"`, `"Forgot"`, `"Other"`), omitted when null. Backwards compatibility: older `schemaVersion: 1` backups without `"skipReason"` import cleanly as none (`null`). If present, `"skipReason"` must be a string in `kSkipReasons`; any non-string or unknown value rejects the entire import with `invalidSection`.
   - `skinCheckIn` (`Array<String>`, optional — added in `1.14.0`, still `schemaVersion: 1`): Optional daily skin check-in tags from the fixed set `kSkinCheckInTags` (`"Calm"`, `"Oily"`, `"Dry"`, `"Irritated"`, `"Breakout"`, `"Dull"`), omitted when empty. Backwards compatibility: older `schemaVersion: 1` backups without `"skinCheckIn"` import cleanly as none (`[]`). If present, `"skinCheckIn"` must be a JSON array where every element is a string in `kSkinCheckInTags`; any wrong type or unknown tag rejects the entire import with `invalidSection`.
3. **`reminderSettings`** (`Object`): Serialized from `ReminderSettings.toJson()` (with `pausedDates` placed in its own top-level `data.pausedDates` section):
   - `morningEnabled` (`bool`, required), `morningTime` (`{"hour": 0..23, "minute": 0..59}`, required).
   - `nightEnabled` (`bool`, required), `nightTime` (`{"hour": 0..23, "minute": 0..59}`, required).
   - `pausedUntil` (`String?`, optional): Local resume date `"yyyy-MM-dd"` when paused.
4. **`pausedDates`** (`Array<String>`): Sorted list of `"yyyy-MM-dd"` dates covered by reminder pauses so streaks remain protected.
5. **`themeMode`** (`String`): One of `"system"`, `"light"`, or `"dark"`.
6. **`routineConfig`** (`Object`, optional — added in `1.3.0`, `bufferRetinol` added in `1.11.0`, still `schemaVersion: 1`):
   - `retinolNights` (`int`, required when section present): `0..3` (`RoutineConfig.maxRetinolNights`).
   - `ahaNights` (`int`, required when section present): `0..3` (`RoutineConfig.maxAhaNights`).
   - `maskNights` (`int`, required when section present): `0..7` and at most `7 - retinolNights - ahaNights` (`RoutineConfig.maxMaskNightsFor`).
   - `bufferRetinol` (`bool`, optional, default `false` — added in `1.11.0`): Whether Moisturizer moves directly before Retinol on retinol nights. If present, it must be a JSON boolean; any other type (including `null`, string, or number) rejects the entire import with `invalidSection`.
   - Experience level (`Beginner` / `Intermediate` / `Advanced` / `Custom`) is derived from `retinolNights`, `ahaNights`, and `maskNights` and is not stored in backups.
   - Backwards compatibility: older `schemaVersion: 1` backups without `routineConfig` import cleanly with defaults (`2`, `1`, `1`, `bufferRetinol: false`); `1.3.0`–`1.10.0` backups with `routineConfig` but without `bufferRetinol` import cleanly with `bufferRetinol: false`. If `routineConfig` is present but invalid (wrong type, missing count field, non-boolean `bufferRetinol`, retinol/AHA outside `0..3`, or `maskNights > 7 - retinolNights - ahaNights`), the entire import is rejected with `invalidSection`.
7. **`dayOverrides`** (`Object<String, Object>`, optional — added in `1.6.0`, still `schemaVersion: 1`):
   - Map keyed by valid calendar date `"yyyy-MM-dd"`. Each value is an object with optional `"morning"` and/or `"night"` string fields (at least one slot must be present; unknown keys are rejected):
     - `"morning"` accepts `"skip_active"` or `"skip_slot"` (swaps are disallowed on `morning`).
     - `"night"` accepts `"skip_active"`, `"skip_slot"`, `"swap_rest"`, `"swap_retinol"`, `"swap_aha"`, or `"swap_mask"`.
   - Backwards compatibility: older `schemaVersion: 1` backups without `dayOverrides` import cleanly with empty overrides (`{}`). If `dayOverrides` is present but invalid (wrong type, invalid date key, empty date entry, unknown key/wire value, or a swap on `morning`), the entire import is rejected with `invalidSection`.
8. **`irritationMode`** (`Object`, optional — added in `1.7.0`, omitted when null, still `schemaVersion: 1`):
   - `startDate` (`String`, required): valid calendar date `"yyyy-MM-dd"`.
   - `endDate` (`String`, required): valid calendar date `"yyyy-MM-dd"`, `>= startDate`, inclusive duration `1..30` days.
   - `severity` (`String`, required): `"mild"`, `"moderate"`, or `"strong"`.
   - `gentleRestart` (`bool`, required): whether the 7-day gentle restart follows `endDate`.
   - `endedEarly` (`bool`, optional): omitted when `false`; `true` when ended early.
   - Backwards compatibility & expiry: older `schemaVersion: 1` backups without `irritationMode` import with `null`. Present invalid payloads (wrong type, unknown keys, length outside `1..30`, bad dates/severity) reject the import with `invalidSection`. Modes already expired (`isExpiredOn(now)`) are ignored/cleared on apply.
9. **`avoidList`** (`Array<String>`, optional — added in `1.15.0`, omitted when empty, still `schemaVersion: 1`):
   - User-defined list of up to `20` unique (case-insensitive) non-empty strings, each at most `40` characters after trimming.
   - Backwards compatibility: older `schemaVersion: 1` backups without `avoidList` import cleanly as empty (`[]`). If present and invalid (non-list, non-string element, empty/whitespace entry, length `> 40`, case-insensitive duplicate, or `> 20` entries), the entire import is rejected with `invalidSection`.

### Excluded Data

UI-only flags, local metadata, and widget cache preferences are intentionally excluded (`schemaVersion: 1` has no generic `settings` object):
- `am_pm_minimal_mode` (Today minimal-layout toggle; defaults to `false` on fresh install)
- `am_pm_currency_label` (Shelf price currency label; defaults to `"RM"` on fresh install)
- `am_pm_ingredient_notes` (Personal notes on the offline Ingredient guide; local-only)
- `am_pm_hint_today_dismissed`
- `am_pm_hint_shelf_dismissed`
- `am_pm_last_backup_at`
- `am_pm_widget_prefs` (Android `SharedPreferences`)

## 2. Validation & Failure Cases

`BackupCodec.decode(String)` validates the entire file in memory before anything is written to Hive and never throws. Any failure leaves existing app data untouched.

| `BackupDecodeFailureType` | Trigger | User-Facing Message |
|---|---|---|
| `notJson` | Empty string, non-UTF-8 bytes, truncated/malformed JSON, or non-object JSON root (`[]`, `"text"`, `123`). | `The file is damaged` |
| `wrongApp` | Valid JSON object, but `"app"` is missing or not `"am_pm"` (e.g. a JSON file from another app). | `This file is not an AM/PM backup` |
| `unsupportedSchemaVersion` | `"schemaVersion"` is missing, not an integer, or `< 1`. | `The file is damaged` |
| `newerSchemaVersion` | `"schemaVersion"` is an integer `> 1` (e.g. `2`). | `This backup was made by a newer version` |
| `invalidSection` | Invalid `exportedAt`/`appVersion`, missing `data`, missing or wrongly typed `products`/`dailyLogs`/`reminderSettings`/`pausedDates`/`themeMode`, invalid calendar date keys (e.g. `2026-02-30`), invalid `dailyLogs[].skipReason` (present value not a string in `kSkipReasons`), invalid `dailyLogs[].skinCheckIn` (present value not an array of strings in `kSkinCheckInTags`), out-of-range reminder times, invalid `routineConfig` (`retinolNights`/`ahaNights` outside `0..3`, `maskNights` outside `0..(7 - retinolNights - ahaNights)`, or present non-boolean `bufferRetinol`), invalid `dayOverrides` (bad date key, unknown wire value, empty entry, or swap on `morning`), invalid `irritationMode` (unknown key, bad date range, length outside `1..30`, or unknown severity), or invalid `avoidList` (non-list, non-string/empty/`> 40`-char entry, case-insensitive duplicate, or `> 20` entries). | `The file is damaged` |
| `invalidProduct` | Any product entry is not an object, has a missing/non-int `id`, `id <= 0`, `id > 2147482999`, duplicate `id`, empty `name`, unknown enum value (`type`, `useTime`, `actives`, `expiryReminder`, `status`), non-int date timestamp, a present `note` that is not a string or exceeds `80` characters, a present `rating` that is not an integer in `1..5`, a present `waitMinutes` that is not an integer in `0..10`, a present `testing` that is not a boolean, a present `priceCents` that is not an integer `>= 0`, or a present `purchasedOn` that is not a valid `"yyyy-MM-dd"` calendar date string, or a present `concentration` that is not a string or exceeds `20` characters. | `The file is damaged` |

## 3. Restore Ordering

When the user confirms **Replace**:
1. Snapshot the current raw values of all touched Hive keys (`am_pm_theme_mode`, `am_pm_routine_config`, `am_pm_reminder_settings` including `pausedDates`, `am_pm_daily_logs`, `am_pm_day_overrides`, `am_pm_irritation_mode`, `am_pm_avoid_list`, and `am_pm_products_list`).
2. Write every restored Hive key (`am_pm_products_list` **last**; expired or absent `irritationMode` deletes `am_pm_irritation_mode`; empty or absent `avoidList` deletes `am_pm_avoid_list`). If any write throws, write the snapshot back (best-effort, per key, deleting keys that were originally absent), invalidate all Riverpod providers to reload original state, leave notifications and widget untouched, and show `"Restore failed. Your existing data was kept."`.
3. Only after all writes succeed: cancel expiry notifications of the previous products, invalidate all Riverpod state providers (`themeModeProvider`, `routineConfigProvider`, `reminderSettingsProvider`, `dailyLogProvider`, `dayOverridesProvider`, `irritationModeProvider`, `avoidListProvider`, `skinCareProductProvider`, `routinePlanProvider`), reschedule expiry and weekday/mode routine reminders, refresh the home screen widget, and request notification permission if any restored reminders are enabled.
