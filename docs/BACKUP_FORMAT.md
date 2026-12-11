# AM/PM Backup Format (`schemaVersion: 1`)

- **Version:** `1.20.1` (`1.20.1+31`) — **schema unchanged (`schemaVersion: 1`)**
- **Last updated:** 2026-12-12

AM/PM exports and restores all user data offline as a single UTF-8 JSON file (`am_pm_backup_YYYY-MM-DD.json`). Backup export and restore remain 100% offline in `1.20.1` (no cloud sync, accounts, or network calls; `schemaVersion: 1` is unchanged). Your Gemini API key, Gemini/Weather preferences, and photo image files are excluded from backups.

Codec implementation: `lib/features/backup/domain/backup_codec.dart` (pure Dart, zero Flutter imports). It reuses the existing model `toJson()` / `fromJson()` methods.

## 1. File Structure

```json
{
  "app": "am_pm",
  "schemaVersion": 1,
  "exportedAt": "2026-12-12T09:00:00.000",
  "appVersion": "1.20.1+31",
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
        "concentration": "0.5%",
        "paoMonths": 12,
        "pinnedWeekdays": [1, 3, 5],
        "stepOrderLock": 1,
        "volumeMl": 100,
        "emptyCount": 2,
        "photoPath": "/data/user/0/com.example.am_pm/files/photos/photo_1790812800000_0.jpg",
        "zone": "face"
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
      "weekendTimesEnabled": true,
      "weekendMorningTime": { "hour": 9, "minute": 0 },
      "weekendNightTime": { "hour": 22, "minute": 0 },
      "quietHoursEnabled": true,
      "quietHoursStart": { "hour": 23, "minute": 0 },
      "quietHoursEnd": { "hour": 7, "minute": 0 },
      "followUpEnabled": true,
      "sunscreenReapplyEnabled": true,
      "sunscreenReapplyTime": { "hour": 13, "minute": 0 },
      "streakReminderEnabled": true,
      "streakReminderTime": { "hour": 22, "minute": 0 },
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
    "avoidList": ["fragrance", "essential oil"],
    "skinDiary": [
      {
        "id": "diary_1",
        "date": 1796688000000,
        "zones": ["Full face", "Cheeks"],
        "note": "Calm after rest night"
      }
    ],
    "wishlist": [
      {
        "id": "wish_1",
        "name": "Azelaic Serum",
        "type": "serum",
        "useTime": "both",
        "actives": ["azelaicAcid"]
      }
    ],
    "routineTemplates": [
      {
        "id": "tpl_1",
        "name": "Winter gentle",
        "description": "1 retinol night per week",
        "config": {
          "retinolNights": 1,
          "ahaNights": 0,
          "maskNights": 2,
          "bufferRetinol": true
        }
      }
    ],
    "ingredientNotes": {
      "retinol": "Start slow and moisturize first"
    }
  }
}
```

### Top-Level Fields

| Field | Type | Required | Description |
|---|---|---|---|
| `app` | `String` | Yes | Must be `"am_pm"`. |
| `schemaVersion` | `int` | Yes | Format version. Supported value: `1`. |
| `exportedAt` | `String` | Yes | ISO-8601 timestamp when the backup was generated. |
| `appVersion` | `String` | Yes | Shared constant `kAppVersion` (`lib/cores/constants/app_version.dart`, aliased as `backupAppVersion` in `backup_codec.dart`), verified against `pubspec.yaml` by tests and `tool/release.ps1` (e.g. `"1.20.1+31"`). |
| `data` | `Object` | Yes | Container for persisted data sections (`products`, `dailyLogs`, `reminderSettings`, `pausedDates`, `themeMode`, and optional `routineConfig`, `dayOverrides`, `irritationMode`, `avoidList`, `skinDiary`, `wishlist`, `routineTemplates`, and `ingredientNotes`). |

### `data` Sections

1. **`products`** (`Array<Object>`): Every product on the shelf serialized via `SkinCareProduct.toJson()`:
   - `id` (`int`, required): Unique integer in `1..2147482999` (`2147483000` and above are reserved for weekday routine reminders) used for persistence and expiry notification IDs. Enforced by `BackupCodec.decode` (non-integer, `<= 0`, `> 2147482999`, or duplicate IDs reject the whole import).
   - `name` (`String`, required, non-empty).
   - `type` (`String`, required): One of `cleanser`, `toner`, `serum`, `treatment`, `moisturizer`, `sunscreen`, `mask`.
   - `useTime` (`String`, required): One of `am`, `pm`, `both`.
   - `actives` (`Array<String>`, required): Zero or more of `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`, `azelaicAcid`, `vitaminC`, `bha`, `benzoylPeroxide`, `tranexamicAcid`.
   - `openedDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryReminder` (`String?`, optional): `"1 week before"`, `"2 weeks before"`, or `"1 month before"` (also accepts enum names on read; cleared when `expiryDate` is null).
   - `note` (`String?`, optional — `1.12.0+`): Short per-product usage reminder (`<= 80` characters after trimming; omitted when null/empty). Non-string or length `> 80` rejects the import with `invalidProduct`.
   - `rating` (`int?`, optional — `1.13.0+`): Integer product rating in `1..5` (omitted when null). Non-integer or out-of-range rejects with `invalidProduct`.
   - `waitMinutes` (`int`, optional — `1.14.0+`): Whole-minute wait timer in `0..10` (`0` = none, omitted when `0`). Non-integer or out-of-range rejects with `invalidProduct`.
   - `testing` (`bool`, optional — `1.14.0+`): Display-only product testing flag (default `false`, omitted when `false`). Non-boolean rejects with `invalidProduct`.
   - `status` (`String`, optional — `1.15.0+`): Display-only lifecycle status (`"Active"`, `"Finished"`, `"Paused"`; default `"Active"`, omitted when `"Active"`). Unknown/non-string rejects with `invalidProduct`.
   - `priceCents` (`int`, optional — `1.15.0+`): Non-negative integer price in whole cents (omitted when null). Negative/non-integer rejects with `invalidProduct`.
   - `purchasedOn` (`String`, optional — `1.15.0+`): Strict ISO calendar `"yyyy-MM-dd"` (omitted when null). Invalid/non-string rejects with `invalidProduct`.
   - `concentration` (`String`, optional — `1.16.0+`): Display-only active concentration label (`<= 20` characters after trimming; omitted when null/empty). Non-string or `> 20` chars rejects with `invalidProduct`.
   - `paoMonths` (`int`, optional — `1.17.0+`, `AMPM-008`): Stored Period After Opening in whole months (`1..60`; omitted when null). Non-integer or outside `1..60` rejects with `invalidProduct`.
   - `pinnedWeekdays` (`Array<int>`, optional — `1.17.0+`, `AMPM-052`): ISO weekdays `1..7` pinning the product to specific days (omitted when empty). Non-list or any entry outside `1..7` rejects with `invalidProduct`.
   - `stepOrderLock` (`int`, optional — `1.17.0+`, `AMPM-052`): 1-based step position lock (`1..20`; omitted when null). Non-integer or outside `1..20` rejects with `invalidProduct`.
   - `volumeMl` (`int`, optional — `1.17.0+`, `AMPM-067`): Product volume in ml/g (`1..2000`; omitted when null) for carry-on liquid checks. Non-integer or outside `1..2000` rejects with `invalidProduct`.
   - `emptyCount` (`int`, optional — `1.17.0+`, `AMPM-017`): Empties repurchase counter (`0..999`; omitted when `0`). Non-integer or outside `0..999` rejects with `invalidProduct`.
   - `photoPath` (`String`, optional — `1.17.0+`, `AMPM-017`; durable app storage in `1.20.1+`): Local on-device file path string pointing to the app's durable `<filesDir>/photos/` folder (non-empty after trim; omitted when null). **Photo image files are not embedded in JSON backups** — restoring onto another phone keeps the path metadata and shows a neutral `"Photo not available"` placeholder where the local file does not exist. Empty/whitespace or non-string rejects with `invalidProduct`.
   - `zone` (`String`, optional — `1.17.0+`, `AMPM-082`): Target application zone (`"face"`, `"neckChest"`, `"back"`, `"lips"`; default `"face"`, omitted when `"face"`). Unknown/non-string rejects with `invalidProduct`.
   - Backwards compatibility: older `schemaVersion: 1` backups missing any optional field above import cleanly with its default (`null`, `0`, `false`, `"Active"`, `[]`, or `"face"`).
2. **`dailyLogs`** (`Object<String, Object>`): Map keyed by valid calendar date `"yyyy-MM-dd"`. Each value comes from `DailyLogRecord.toJson()`:
   - `am` (`Array<int>`, required): Checked morning product IDs.
   - `pm` (`Array<int>`, required): Checked night product IDs.
   - `done` (`bool`, required): Whether all scheduled sections for that day were completed.
   - `skipReason` (`String?`, optional — `1.13.0+`): Skip reason tag from `kSkipReasons` (`"Tired"`, `"Irritated skin"`, `"Travelling"`, `"Out of product"`, `"Forgot"`, `"Other"`), omitted when null. Invalid/non-string rejects with `invalidSection`.
   - `skinCheckIn` (`Array<String>`, optional — `1.14.0+`): Daily skin check-in tags from `kSkinCheckInTags` (`"Calm"`, `"Oily"`, `"Dry"`, `"Irritated"`, `"Breakout"`, `"Dull"`), omitted when empty. Wrong type or unknown tag rejects with `invalidSection`.
3. **`reminderSettings`** (`Object`): Serialized from `ReminderSettings.toJson()` (with `pausedDates` placed in its own top-level `data.pausedDates` section):
   - Required: `morningEnabled` (`bool`), `morningTime` (`{"hour": 0..23, "minute": 0..59}`), `nightEnabled` (`bool`), `nightTime` (`{"hour": 0..23, "minute": 0..59}`).
   - Optional (`1.17.0+`, omitted when default/null; validated if present):
     - `pausedUntil` (`String?`, `"yyyy-MM-dd"`).
     - `followUpEnabled` (`bool`, `AMPM-045`).
     - `weekendTimesEnabled` (`bool`), `weekendMorningTime` (`ReminderTime`), `weekendNightTime` (`ReminderTime`) (`AMPM-046`).
     - `quietHoursEnabled` (`bool`), `quietHoursStart` (`ReminderTime`), `quietHoursEnd` (`ReminderTime`) (`AMPM-046`).
     - `sunscreenReapplyEnabled` (`bool`), `sunscreenReapplyTime` (`ReminderTime`) (`AMPM-047`).
     - `streakReminderEnabled` (`bool`), `streakReminderTime` (`ReminderTime`) (`AMPM-048`).
4. **`pausedDates`** (`Array<String>`): Sorted list of `"yyyy-MM-dd"` dates covered by reminder pauses so streaks remain protected.
5. **`themeMode`** (`String`): One of `"system"`, `"light"`, or `"dark"`.
6. **`routineConfig`** (`Object`, optional — `1.3.0+`, `bufferRetinol` added in `1.11.0`):
   - `retinolNights` (`int`, `0..3`), `ahaNights` (`int`, `0..3`), `maskNights` (`int`, `0..(7 - retinolNights - ahaNights)`), optional `bufferRetinol` (`bool`, default `false`).
   - Experience level (`Beginner` / `Intermediate` / `Advanced` / `Custom`) is derived from `retinolNights`, `ahaNights`, and `maskNights` and is not stored.
   - Older backups omitting `routineConfig` default to `2, 1, 1, bufferRetinol: false`. Present invalid values reject with `invalidSection`.
7. **`dayOverrides`** (`Object<String, Object>`, optional — `1.6.0+`):
   - Map keyed by valid calendar date `"yyyy-MM-dd"`. Each entry contains optional `"morning"` (`"skip_active"` | `"skip_slot"`) and/or `"night"` (`"skip_active"` | `"skip_slot"` | `"swap_rest"` | `"swap_retinol"` | `"swap_aha"` | `"swap_mask"`). Empty entries, unknown keys, or swaps on `morning` reject with `invalidSection`.
8. **`irritationMode`** (`Object`, optional — `1.7.0+`, omitted when null):
   - `startDate` (`"yyyy-MM-dd"`), `endDate` (`"yyyy-MM-dd"`, inclusive length `1..30`), `severity` (`"mild"` | `"moderate"` | `"strong"`), `gentleRestart` (`bool`), optional `endedEarly` (`bool`). Modes already expired (`isExpiredOn(now)`) are cleared on apply.
9. **`avoidList`** (`Array<String>`, optional — `1.15.0+`, omitted when empty):
   - Up to `20` unique (case-insensitive) non-empty strings, each `<= 40` chars after trimming. Invalid entries reject with `invalidSection`.
10. **`skinDiary`** (`Array<Object>`, optional — `1.17.0+`, omitted when empty):
    - Array of up to `200` (`SkinDiaryEntry.maxEntries`) `SkinDiaryEntry` objects (`id`: non-empty string, `date`: epoch ms int, optional `photoPath`: local path string, optional `zones`: subset of `kSkinDiaryZones`, optional `note`: `<= 300` chars). Note: backup stores local file path metadata only; photo binary files are not embedded. Invalid list/entry or length `> 200` rejects with `invalidSection`.
11. **`wishlist`** (`Array<Object>`, optional — `1.17.0+`, omitted when empty):
    - Array of up to `50` (`WishlistItem.maxItems`) `WishlistItem` objects (`id`: non-empty string, `name`: non-empty string, `type`: `ProductType.name`, `useTime`: `UseTime.name`, `actives`: `ActiveIngredient.name[]`, optional `ingredientsText`). Invalid list/entry or length `> 50` rejects with `invalidSection`.
12. **`routineTemplates`** (`Array<Object>`, optional — `1.17.0+`, omitted when empty):
    - Array of up to `20` (`RoutineTemplate.maxCustomTemplates`) user-saved custom `RoutineTemplate` objects (built-in presets are excluded on export): `id` (non-empty string), `name` (non-empty string), `description` (string), `config` (valid `RoutineConfig`). Invalid list/entry or length `> 20` rejects with `invalidSection`.
13. **`ingredientNotes`** (`Object<String, String>`, optional — `1.17.0+`, omitted when empty):
    - Map of ingredient guide entry key -> user personal note string. Non-map or non-string key/value rejects with `invalidSection`.

### Excluded Data

Device-local UI/session flags, encrypted credentials, local metadata, binary photo files, and widget cache preferences are intentionally excluded (`schemaVersion: 1` has no generic `settings` object):
- **Product and skin diary photo image files** (`<filesDir>/photos/*.jpg` — backups store path strings only, never image bytes; missing photos on another device render a neutral `"Photo not available"` placeholder)
- **Gemini API key** (`flutter_secure_storage` / Android Keystore — also excluded from Android Auto Backup & device-to-device transfer via `android:allowBackup="false"`, `backup_rules.xml`, and `data_extraction_rules.xml`)
- `am_pm_gemini_enabled` (Settings -> **Gemini assist** toggle; defaults to `true` on fresh install)
- `am_pm_gemini_consent_accepted` (First-use Gemini consent flag; defaults to `false` on fresh install)
- `am_pm_weather_uv` (Settings -> **Weather & UV guidance** opt-in flag, saved city, and cached forecast)
- `am_pm_online_features` (Settings -> **Online features** toggle; defaults to `true` on fresh install)
- `am_pm_minimal_mode` (Today minimal-layout toggle; defaults to `false` on fresh install)
- `am_pm_currency_label` (Shelf price currency label; defaults to `"RM"` on fresh install)
- `am_pm_theme_options` (AMOLED dark mode & accent palette; defaults to `amoledDark: false`, `accent: rose`)
- `am_pm_retinol_ramp_up` (Device-local retinol ramp-up progress)
- `am_pm_travel_mode` (Device-local trip date range)
- `am_pm_onboarding_completed`, `am_pm_demo_mode_active`
- `am_pm_hint_today_dismissed`, `am_pm_hint_shelf_dismissed`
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
| `invalidSection` | Invalid `exportedAt`/`appVersion`, missing `data`, missing or wrongly typed `products`/`dailyLogs`/`reminderSettings`/`pausedDates`/`themeMode`, invalid calendar date keys (e.g. `2026-02-30`), invalid `dailyLogs[].skipReason` or `skinCheckIn`, invalid `reminderSettings` flags/times (including optional weekend/quiet-hours/nudge/sunscreen/streak fields), invalid `routineConfig`, invalid `dayOverrides`, invalid `irritationMode`, invalid `avoidList`, invalid or over-cap `skinDiary` (`> 200`), `wishlist` (`> 50`), or `routineTemplates` (`> 20`), or invalid `ingredientNotes`. | `The file is damaged` |
| `invalidProduct` | Any product entry is not an object, has a missing/non-int `id`, `id <= 0`, `id > 2147482999`, duplicate `id`, empty `name`, unknown enum value (`type`, `useTime`, `actives`, `expiryReminder`, `status`, `zone`), non-int date timestamp, or any present optional field out of bounds / wrongly typed (`note` `> 80`, `rating` outside `1..5`, `waitMinutes` outside `0..10`, non-bool `testing`, `priceCents < 0`, invalid `purchasedOn`, `concentration` `> 20`, `paoMonths` outside `1..60`, `pinnedWeekdays` outside `1..7`, `stepOrderLock` outside `1..20`, `volumeMl` outside `1..2000`, `emptyCount` outside `0..999`, empty/non-string `photoPath`). | `The file is damaged` |

## 3. Restore Ordering

When the user confirms **Replace** (`BackupService.applyBackup`, 12 Hive keys in `BackupService.restoredStorageKeys`):
1. Snapshot the current raw values of all 12 touched Hive keys (`am_pm_theme_mode`, `am_pm_routine_config`, `am_pm_reminder_settings` including `pausedDates`, `am_pm_daily_logs`, `am_pm_day_overrides`, `am_pm_irritation_mode`, `am_pm_avoid_list`, `am_pm_skin_diary`, `am_pm_wishlist`, `am_pm_routine_templates`, `am_pm_ingredient_notes`, and `am_pm_products_list`).
2. Write every restored Hive key (`am_pm_products_list` **last**; expired/absent `irritationMode` and empty/absent `avoidList`, `skinDiary`, `wishlist`, `routineTemplates`, `ingredientNotes` delete their respective Hive keys). If any write throws, restore the snapshot (best-effort, per key, deleting keys that were originally absent), invalidate all 13 Riverpod providers to reload original state, leave notifications and widget untouched, and show `"Restore failed. Your existing data was kept."`.
3. Only after all writes succeed: cancel expiry notifications of the previous products, invalidate all Riverpod state providers (`themeModeProvider`, `routineConfigProvider`, `reminderSettingsProvider`, `dailyLogProvider`, `dayOverridesProvider`, `irritationModeProvider`, `avoidListProvider`, `skinDiaryProvider`, `wishlistProvider`, `routineTemplatesProvider`, `ingredientNotesProvider`, `skinCareProductProvider`, `routinePlanProvider`), reschedule expiry and weekday/nudge/mode routine reminders, refresh the home screen widgets, and request notification permission if any restored reminders are enabled.
