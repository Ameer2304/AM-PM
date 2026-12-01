# AM/PM Backup Format (`schemaVersion: 1`)

AM/PM exports and restores all user data offline as a single UTF-8 JSON file (`am_pm_backup_YYYY-MM-DD.json`). No cloud sync, accounts, or network permissions are used.

Codec implementation: `lib/features/backup/domain/backup_codec.dart` (pure Dart, zero Flutter imports). It reuses the existing model `toJson()` / `fromJson()` methods.

## 1. File Structure

```json
{
  "app": "am_pm",
  "schemaVersion": 1,
  "exportedAt": "2026-11-28T20:30:15.000",
  "appVersion": "1.1.0+3",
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
        "expiryReminder": "1 week before"
      }
    ],
    "dailyLogs": {
      "2026-11-28": {
        "am": [101],
        "pm": [101],
        "done": true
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
    "themeMode": "dark"
  }
}
```

### Top-Level Fields

| Field | Type | Required | Description |
|---|---|---|---|
| `app` | `String` | Yes | Must be `"am_pm"`. |
| `schemaVersion` | `int` | Yes | Format version. Supported value: `1`. |
| `exportedAt` | `String` | Yes | ISO-8601 timestamp when the backup was generated. |
| `appVersion` | `String` | Yes | Constant (`backupAppVersion`) in `backup_codec.dart`, updated at each release (not read from `pubspec.yaml`; e.g. `"1.1.0+3"`). |
| `data` | `Object` | Yes | Container for all five persisted data sections. |

### `data` Sections

1. **`products`** (`Array<Object>`): Every product on the shelf serialized via `SkinCareProduct.toJson()`:
   - `id` (`int`, required): Positive 31-bit product ID used for persistence and expiry notification IDs. Not yet enforced by the importer; tracked on the board.
   - `name` (`String`, required, non-empty).
   - `type` (`String`, required): One of `cleanser`, `toner`, `serum`, `treatment`, `moisturizer`, `sunscreen`, `mask`.
   - `useTime` (`String`, required): One of `am`, `pm`, `both`.
   - `actives` (`Array<String>`, required): Zero or more of `retinol`, `niacinamide`, `alphaArbutin`, `centella`, `aha`.
   - `openedDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryDate` (`int?`, optional): Unix epoch milliseconds.
   - `expiryReminder` (`String?`, optional): `"1 week before"`, `"2 weeks before"`, or `"1 month before"` (also accepts enum names on read; cleared when `expiryDate` is null).
2. **`dailyLogs`** (`Object<String, Object>`): Map keyed by valid calendar date `"yyyy-MM-dd"`. Each value comes from `DailyLogRecord.toJson()`:
   - `am` (`Array<int>`, required): Checked morning product IDs.
   - `pm` (`Array<int>`, required): Checked night product IDs.
   - `done` (`bool`, required): Whether all scheduled sections for that day were completed.
3. **`reminderSettings`** (`Object`): Serialized from `ReminderSettings.toJson()` (with `pausedDates` placed in its own top-level `data.pausedDates` section):
   - `morningEnabled` (`bool`, required), `morningTime` (`{"hour": 0..23, "minute": 0..59}`, required).
   - `nightEnabled` (`bool`, required), `nightTime` (`{"hour": 0..23, "minute": 0..59}`, required).
   - `pausedUntil` (`String?`, optional): Local resume date `"yyyy-MM-dd"` when paused.
4. **`pausedDates`** (`Array<String>`): Sorted list of `"yyyy-MM-dd"` dates covered by reminder pauses so streaks remain protected.
5. **`themeMode`** (`String`): One of `"system"`, `"light"`, or `"dark"`.

### Excluded Data

UI-only flags and local metadata are intentionally excluded:
- `am_pm_hint_today_dismissed`
- `am_pm_hint_shelf_dismissed`
- `am_pm_last_backup_at`

## 2. Validation & Failure Cases

`BackupCodec.decode(String)` validates the entire file in memory before anything is written to Hive and never throws. Any failure leaves existing app data untouched.

| `BackupDecodeFailureType` | Trigger | User-Facing Message |
|---|---|---|
| `notJson` | Empty string, non-UTF-8 bytes, truncated/malformed JSON, or non-object JSON root (`[]`, `"text"`, `123`). | `The file is damaged` |
| `wrongApp` | Valid JSON object, but `"app"` is missing or not `"am_pm"` (e.g. a JSON file from another app). | `This file is not an AM/PM backup` |
| `unsupportedSchemaVersion` | `"schemaVersion"` is missing, not an integer, or `< 1`. | `The file is damaged` |
| `newerSchemaVersion` | `"schemaVersion"` is an integer `> 1` (e.g. `2`). | `This backup was made by a newer version` |
| `invalidSection` | Invalid `exportedAt`/`appVersion`, missing `data`, missing or wrongly typed `products`/`dailyLogs`/`reminderSettings`/`pausedDates`/`themeMode`, invalid calendar date keys (e.g. `2026-02-30`), or out-of-range reminder times. | `The file is damaged` |
| `invalidProduct` | Any product entry is not an object, has a non-int `id`, empty `name`, unknown enum value (`type`, `useTime`, `actives`, `expiryReminder`), or non-int date timestamp. | `The file is damaged` |

## 3. Restore Ordering

When the user confirms **Replace**:
1. Cancel expiry notifications of all **current** products by their IDs.
2. Write every restored Hive key (`am_pm_theme_mode`, `am_pm_reminder_settings`, `am_pm_daily_logs`, and `am_pm_products_list` **last**).
3. Invalidate all Riverpod state providers (`themeModeProvider`, `reminderSettingsProvider`, `dailyLogProvider`, `skinCareProductProvider`, `routinePlanProvider`) so every tab and the theme update immediately without restarting.
4. Reschedule expiry notifications for the restored products and reschedule all weekday routine reminders.
