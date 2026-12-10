# AM/PM Privacy & Data Handling

- **Version:** `1.17.1` (`1.17.1+27`)
- **Last updated:** 2026-12-10

## 1. Local-Only Storage (Shipped `1.17.1` Baseline)

All data created in AM/PM `1.17.1` stays on your Android device inside the app's private storage:

- **Hive box (`am_pm_local_cache`):** Product shelf (including optional step notes, 0–10 min wait times, 1–5 ratings, Testing flag, lifecycle status, purchase price/date, active concentration, stored PAO months, weekday pinning, step-order locks, volume ml/g, empties counter, local photo paths, and body zone), custom ingredients to avoid list, personal ingredient guide notes, offline wishlist, custom routine templates, local-only skin diary (entries, zone tags, notes, and local photo paths), daily checklist history (including optional skip reason tags and daily skin check-in tags), routine frequency and retinol-buffering settings, retinol ramp-up state, travel mode dates, single-day overrides, irritation mode window, reminder settings (morning/night times, weekend times, quiet hours, follow-up nudges, sunscreen reapply, evening streak check-in, paused dates), theme mode and appearance options (AMOLED dark mode, accent palette), minimal mode preference, currency label preference, onboarding/demo flags, first-run tip flags, last backup timestamp, and any preserved corrupt startup payloads.
- **Android `SharedPreferences` (`am_pm_widget_prefs`):** Cached daily routine summary (`Routine`, `Streak`, and `Expiring soon` home screen widgets) and background callback handle.
- **In-memory diagnostic logs (`AppLogger`):** Bounded 200-entry session ring buffer viewable/copyable under Settings -> About -> **Diagnostic logs**; never persisted off-device or uploaded.

As of `1.17.1`, AM/PM has no user accounts, no sign-in, no cloud sync, no telemetry, and no ads. Optional internet-connected features (`AMPM-018` Gemini-assisted features, `AMPM-019` online product lookup, `AMPM-020` cloud sync/accounts) are queued in [BOARD.md](../BOARD.md) and will update this document before shipping; skin diary photos and routine logs will never be sent to external AI services.

## 2. Network Audit

- **Application code (`lib/`):** Audited across `lib/` for HTTP clients, sockets, and URL network requests — **zero network calls exist** in `1.17.1`.
- **Release APK permissions (`dist/AM-PM-1.17.1-arm64.apk` and `dist/AM-PM-1.17.1-x86_64.apk`):** Verified with `aapt2 dump permissions` and `badging` — **no `INTERNET` and no `ACCESS_NETWORK_STATE` permission** exist in the release build.
- **Debug/Profile builds only:** `android/app/src/debug/AndroidManifest.xml` and `android/app/src/profile/AndroidManifest.xml` include `android.permission.INTERNET` as required by Flutter's development toolchain (hot reload and DevTools). These manifests are excluded from release builds.

## 3. Android Permissions

Declared in `android/app/src/main/AndroidManifest.xml` (exact 5 permissions in the signed `1.17.1+27` release APK):

| Permission | Source | Why It Exists |
|---|---|---|
| `android.permission.POST_NOTIFICATIONS` | Main manifest | Runtime permission on Android 13+ to display Morning/Night routine reminders, nudges, and product expiry reminders. Requested only when the user enables reminders, saves an expiry reminder, or restores a backup with reminders enabled. |
| `android.permission.RECEIVE_BOOT_COMPLETED` | Main manifest | Lets `ScheduledNotificationBootReceiver` restore pending local alarms after the phone reboots or the app updates. |
| `android.permission.USE_EXACT_ALARM` | Main manifest | Allows routine and expiry notifications to fire at the scheduled local time (falls back to inexact alarms if unavailable). |
| `android.permission.VIBRATE` | Merged by `flutter_local_notifications` | Enables notification vibration on scheduled reminders and the optional in-app step wait timer finish vibration on Today. |
| `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Merged by AndroidX `core` | Internal signature-level permission used by AndroidX to protect non-exported dynamic broadcast receivers. |

AM/PM `1.17.1` requests **no** storage, camera, microphone, location, calendar, contacts, or network permissions. Backup import and local photo selection use Android's system file picker (`file_picker`), which grants temporary read access only to the user-selected file. Adding a product expiry to Calendar uses Android's `ACTION_INSERT` (`CalendarContract`) intent, which requires zero calendar permissions.

## 4. Backup & Export Files

When you tap **Export backup** in Settings:

- AM/PM writes `am_pm_backup_YYYY-MM-DD.json` to the app's private cache directory (`Directory.systemTemp`) and hands it to the Android share sheet (`share_plus`).
- **Contents:** Export metadata (`app`, `schemaVersion`, `exportedAt`, `appVersion`), all shelf products (including optional notes, wait times, ratings, Testing flag, status, purchase price/date, concentration, PAO months, weekday pinning, step-order lock, volume ml/g, empties counter, local photo path strings, and body zone), daily checklist history (`am`, `pm`, `done`, and optional `skipReason` and `skinCheckIn` tags per date), reminder settings (including weekend times, quiet hours, follow-up nudges, sunscreen reapply, and evening streak check-in), pause dates, theme mode, weekly routine frequency and retinol-buffering settings, single-day overrides, optional irritation mode window, optional ingredients to avoid list, optional skin diary entries (metadata and local file path strings — image binary bytes are not embedded), optional wishlist items, optional custom routine templates, and optional personal ingredient guide notes. See [BACKUP_FORMAT.md](BACKUP_FORMAT.md) for the exact schema. (Device-local UI/session preferences — minimal mode, currency label, AMOLED/accent theme options, retinol ramp-up, travel mode, onboarding/demo/hint flags — stay local and are not exported.)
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

Because AM/PM `1.17.1` stores nothing off-device, you can erase all app data at any time:

1. **Clear app data:** Android **Settings -> Apps -> AM/PM -> Storage -> Clear storage** (deletes Hive data, widget cache, and cached backup/export files), **or**
2. **Uninstall AM/PM:** Removes the app and all private app data from the device.
3. **Exported files & photos:** Delete any `am_pm_backup_*.json`, `am_pm_history_*.csv`, or local photo files you previously saved or shared outside the app.
