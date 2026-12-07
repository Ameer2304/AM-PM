# AM/PM Privacy & Data Handling

- **Version:** `1.16.0` (`1.16.0+25`)
- **Last updated:** 2026-12-07

## 1. Local-Only Storage

All data created in AM/PM stays on your Android device inside the app's private storage:

- **Hive box (`am_pm_local_cache`):** Product shelf (including optional step notes, 0–10 min wait times, 1–5 ratings, Testing flag, lifecycle status, purchase price, purchase date, and active concentration), custom ingredients to avoid list, personal ingredient guide notes, currency label preference, daily checklist history (including optional skip reason tags and daily skin check-in tags), routine frequency and retinol-buffering settings, minimal mode preference, single-day overrides, irritation mode window, reminder settings, paused dates, theme preference, first-run tip flags, last backup timestamp, and any preserved corrupt startup payloads.
- **Android `SharedPreferences` (`am_pm_widget_prefs`):** Cached daily routine summary and callback handle for the home screen widget.

AM/PM has no user accounts, no sign-in, no cloud sync, no telemetry, and no ads.

## 2. Network Audit

- **Application code (`lib/`):** Audited with regex search across `lib/` for HTTP clients, sockets, and URL network requests — **zero network calls exist**.
- **Release APK permissions (`dist/AM-PM-1.14.0-arm64.apk`):** Verified with `aapt2 dump permissions` and `badging` — **no `INTERNET` and no `ACCESS_NETWORK_STATE` permission** exist in the release build.
- **Debug/Profile builds only:** `android/app/src/debug/AndroidManifest.xml` and `android/app/src/profile/AndroidManifest.xml` include `android.permission.INTERNET` as required by Flutter's development toolchain (hot reload and DevTools). These manifests are excluded from release builds.

## 3. Android Permissions

Declared in `android/app/src/main/AndroidManifest.xml`:

| Permission | Source | Why It Exists |
|---|---|---|
| `android.permission.POST_NOTIFICATIONS` | Main manifest | Runtime permission on Android 13+ to display Morning/Night routine reminders and product expiry reminders. Requested only when the user enables reminders, saves an expiry reminder, or restores a backup with reminders enabled. |
| `android.permission.RECEIVE_BOOT_COMPLETED` | Main manifest | Lets `ScheduledNotificationBootReceiver` restore pending local alarms after the phone reboots or the app updates. |
| `android.permission.USE_EXACT_ALARM` | Main manifest | Allows routine and expiry notifications to fire at the scheduled local time (falls back to inexact alarms if unavailable). |
| `android.permission.VIBRATE` | Merged by `flutter_local_notifications` | Enables notification vibration on scheduled reminders and the optional in-app step wait timer finish vibration on Today. |
| `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Merged by AndroidX `core` | Internal signature-level permission used by AndroidX to protect non-exported dynamic broadcast receivers. |

AM/PM requests **no** storage, camera, microphone, location, contacts, or network permissions. Backup import uses Android's system file picker (`file_picker`), which grants temporary read access only to the single file the user selects.

## 4. Backup & Export Files

When you tap **Export backup** in Settings:

- AM/PM writes `am_pm_backup_YYYY-MM-DD.json` to the app's private cache directory (`Directory.systemTemp`) and hands it to the Android share sheet (`share_plus`).
- **Contents:** Export metadata (`app`, `schemaVersion`, `exportedAt`, `appVersion`), all shelf products (names, types, actives, opened/expiry dates, expiry reminders, optional notes, 0–10 min wait times, 1–5 ratings, Testing flag, lifecycle status, purchase price, purchase date, and active concentration), daily checklist history (`am`, `pm`, `done`, and optional `skipReason` and `skinCheckIn` tags per date), reminder times and enabled flags, pause dates, theme preference, weekly routine frequency and retinol-buffering settings, single-day overrides, optional irritation mode window, and optional ingredients to avoid list. See [BACKUP_FORMAT.md](BACKUP_FORMAT.md) for the exact schema. (UI-only preferences including minimal mode and currency label stay local and are not exported.)
- **Unencrypted JSON:** Exported backups are **plain, unencrypted UTF-8 JSON**. Once shared, the file is stored or transmitted wherever you choose (local Downloads folder, cloud drive, messaging app, or email). Treat backup files accordingly and delete old copies you no longer want.

When you tap **Export history as CSV** (in Settings -> Backup or the History screen menu):

- AM/PM writes `am_pm_history_YYYY-MM-DD.csv` to the app's private cache directory (`Directory.systemTemp`) and opens the Android share sheet (`share_plus`).
- **Contents:** Calendar dates (`yyyy-MM-dd`) and daily completion status only (`date,morning,night,status` with `done`/`skipped`/`missing` and `done`/`partial`/`missed`/`paused`/`empty`). **No product names, notes, or personal data** are included.
- **Unencrypted CSV:** Exported CSV files are **plain, unencrypted UTF-8 text** and go wherever you choose to share or save them.

When you tap the **Share weekly plan** button in the Routine tab app bar:

- AM/PM passes plain text (`AM/PM weekly plan`, Monday–Sunday Morning/Night step names, night labels, and any routine warnings under `Notes`) directly to the Android share sheet (`share_plus`).
- **Contents:** Contains your own product names, layering order, and routine warnings; it does not include dates, streak counts, or history logs.
- **Destination:** The shared text is plain unencrypted text and goes wherever you choose to send it (messaging app, notes app, clipboard, etc.).

## 5. Deleting All Data

Because AM/PM stores nothing off-device, you can erase all app data at any time:

1. **Clear app data:** Android **Settings -> Apps -> AM/PM -> Storage -> Clear storage** (deletes Hive data, widget cache, and cached backup/export files), **or**
2. **Uninstall AM/PM:** Removes the app and all private app data from the device.
3. **Exported files:** Delete any `am_pm_backup_*.json` or `am_pm_history_*.csv` files you previously saved or shared outside the app.
