# AM/PM Privacy & Data Handling

- **Version:** `1.18.0` (`1.18.0+28`)
- **Last updated:** 2026-12-10

## 1. Local-First Core & Optional Online Features (`1.18.0`)

AM/PM's core — shelf, routine planning, active conflict rules, daily checklist, history, reminders, alarms, widgets, backup/restore, skin diary, wishlist, and ingredient guide — runs **100% offline** with no user accounts, no sign-in, no cloud sync, no telemetry, and no ads.

All saved user data stays on your Android device inside the app's private storage:

- **Hive box (`am_pm_local_cache`):** Product shelf (including optional step notes, 0–10 min wait times, 1–5 ratings, Testing flag, lifecycle status, purchase price/date, active concentration, stored PAO months, weekday pinning, step-order locks, volume ml/g, empties counter, local photo paths, and body zone), custom ingredients to avoid list, personal ingredient guide notes, offline wishlist, custom routine templates, local-only skin diary (entries, zone tags, notes, and local photo paths), daily checklist history (including optional skip reason tags and daily skin check-in tags), routine frequency and retinol-buffering settings, retinol ramp-up state, travel mode dates, single-day overrides, irritation mode window, reminder settings (morning/night times, weekend times, quiet hours, follow-up nudges, sunscreen reapply, evening streak check-in, paused dates), theme mode and appearance options (AMOLED dark mode, accent palette), minimal mode preference, currency label preference, online features toggle (`am_pm_online_features`), onboarding/demo flags, first-run tip flags, last backup timestamp, and any preserved corrupt startup payloads.
- **Android `SharedPreferences` (`am_pm_widget_prefs`):** Cached daily routine summary (`Routine`, `Streak`, and `Expiring soon` home screen widgets) and background callback handle.
- **In-memory diagnostic logs (`AppLogger`):** Bounded 200-entry session ring buffer viewable/copyable under Settings -> About -> **Diagnostic logs**; never persisted off-device or uploaded.

## 2. Optional Online Product Lookup (Privacy-Significant Change in `1.18.0`)

Starting in `1.18.0`, AM/PM includes an optional **Find online** product lookup in the Add/Edit product form (`AMPM-019`):

- **What is sent:** **Only** the search text you type into the lookup box (trimmed, max 100 characters), plus standard HTTPS request headers (`User-Agent: AM-PM/1.18.0+28`, `Accept: application/json`, and your network IP address as required by TCP/HTTPS). **No** device ID, no shelf or routine data, no history logs, no skin diary photos, and no personal notes are ever sent.
- **To whom:** **Open Beauty Facts** (`https://world.openbeautyfacts.org/cgi/search.pl`), an open-data cosmetics catalog maintained by Open Food Facts (data licensed under the **Open Database License (ODbL) v1.0**).
- **When:** **Only** when you explicitly open **Find online** and tap **Search** (or press Enter). Nothing runs in the background, on app launch, or on a schedule.
- **How to turn it off:** Toggle **Settings -> Online features** OFF (default ON). When OFF, the **Find online** button is hidden and zero network requests can be triggered. The toggle is stored locally (`am_pm_online_features`) and excluded from backups.
- **Transport & response safety:** Cleartext HTTP is disabled at both the Android manifest (`android:usesCleartextTraffic="false"`) and Dart HTTP client layers. Requests use HTTPS only with a 10 s timeout, no automatic retries, and a 1 MB response size cap. API responses are treated as untrusted: strings are stripped of control characters and length-capped, results are capped at 20, unknown fields and links are ignored/never opened, raw responses are discarded, and tapping a match only prefills the form (running the same offline INCI active parser) — nothing is saved until you review and tap **Save**.

Future optional internet features (`AMPM-018` Gemini-assisted features, `AMPM-020` cloud sync/accounts) remain queued in [BOARD.md](../BOARD.md) and will update this document before shipping; skin diary photos and routine logs will never be sent to external AI services.

## 3. Network Audit

- **Application code (`lib/`):** All network I/O is isolated in `lib/cores/network/http_json_client.dart` (using `dart:io` `HttpClient` over HTTPS only; no third-party networking library). `test/cores/network/network_guard_test.dart` scans `lib/` on every `flutter test` run and fails if any file outside `lib/cores/network/` imports `HttpClient` or `http_json_client.dart`, except `lib/features/track_product/data/product_lookup_repository.dart`. Reminders, alarms, widgets, routine planning, backup/restore, Today, and History cannot make network calls.
- **Release APK permissions (`dist/AM-PM-1.18.0-arm64.apk` and `dist/AM-PM-1.18.0-x86_64.apk`):** Verified by `tool/release.ps1` (`aapt2 dump permissions`) — exact 6 permissions listed below, no `ACCESS_NETWORK_STATE`, and `android:usesCleartextTraffic="false"`.

## 4. Android Permissions

Declared in `android/app/src/main/AndroidManifest.xml` (exact 6 permissions enforced on the signed `1.18.0+28` release APKs):

| Permission | Source | Why It Exists |
|---|---|---|
| `android.permission.INTERNET` | Main manifest | Used **only** for optional HTTPS product search via Open Beauty Facts when the user taps **Search** in **Find online** (can be turned off in Settings -> **Online features**). |
| `android.permission.POST_NOTIFICATIONS` | Main manifest | Runtime permission on Android 13+ to display Morning/Night routine reminders, nudges, and product expiry reminders. Requested only when the user enables reminders, saves an expiry reminder, or restores a backup with reminders enabled. |
| `android.permission.RECEIVE_BOOT_COMPLETED` | Main manifest | Lets `ScheduledNotificationBootReceiver` restore pending local alarms after the phone reboots or the app updates. |
| `android.permission.USE_EXACT_ALARM` | Main manifest | Allows routine and expiry notifications to fire at the scheduled local time (falls back to inexact alarms if unavailable). |
| `android.permission.VIBRATE` | Merged by `flutter_local_notifications` | Enables notification vibration on scheduled reminders and the optional in-app step wait timer finish vibration on Today. |
| `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Merged by AndroidX `core` | Internal signature-level permission used by AndroidX to protect non-exported dynamic broadcast receivers. |

AM/PM `1.18.0` requests **no** storage, camera, microphone, location, calendar, contacts, or `ACCESS_NETWORK_STATE` permissions. Backup import and local photo selection use Android's system file picker (`file_picker`), which grants temporary read access only to the user-selected file. Adding a product expiry to Calendar uses Android's `ACTION_INSERT` (`CalendarContract`) intent, which requires zero calendar permissions.

## 5. Data Sources & Licenses

- **Open Beauty Facts** (`https://world.openbeautyfacts.org/`) — Product names, brands, and crowd-sourced INCI ingredient strings returned on demand by **Find online**. Data is made available under the **Open Database License (ODbL) v1.0**; also credited in-app in the lookup sheet (`Source: Open Beauty Facts`) and Settings -> **About**.

## 6. Backup & Export Files

When you tap **Export backup** in Settings:

- AM/PM writes `am_pm_backup_YYYY-MM-DD.json` to the app's private cache directory (`Directory.systemTemp`) and hands it to the Android share sheet (`share_plus`).
- **Contents:** Export metadata (`app`, `schemaVersion`, `exportedAt`, `appVersion`), all shelf products (including optional notes, wait times, ratings, Testing flag, status, purchase price/date, concentration, PAO months, weekday pinning, step-order lock, volume ml/g, empties counter, local photo path strings, and body zone), daily checklist history (`am`, `pm`, `done`, and optional `skipReason` and `skinCheckIn` tags per date), reminder settings (including weekend times, quiet hours, follow-up nudges, sunscreen reapply, and evening streak check-in), pause dates, theme mode, weekly routine frequency and retinol-buffering settings, single-day overrides, optional irritation mode window, optional ingredients to avoid list, optional skin diary entries (metadata and local file path strings — image binary bytes are not embedded), optional wishlist items, optional custom routine templates, and optional personal ingredient guide notes. See [BACKUP_FORMAT.md](BACKUP_FORMAT.md) for the exact schema. (Device-local UI/session preferences — online features toggle, minimal mode, currency label, AMOLED/accent theme options, retinol ramp-up, travel mode, onboarding/demo/hint flags — stay local and are not exported.)
- **Unencrypted JSON:** Exported backups are **plain, unencrypted UTF-8 JSON**. Once shared, the file is stored or transmitted wherever you choose (local Downloads folder, cloud drive, messaging app, or email). Treat backup files accordingly and delete old copies you no longer want.

When you tap **Export history as CSV** (in Settings -> Backup or the History screen menu):

- AM/PM writes `am_pm_history_YYYY-MM-DD.csv` to the app's private cache directory (`Directory.systemTemp`) and opens the Android share sheet (`share_plus`).
- **Contents:** Calendar dates (`yyyy-MM-dd`) and daily completion status only (`date,morning,night,status` with `done`/`skipped`/`missing` and `done`/`partial`/`missed`/`paused`/`empty`). **No product names, notes, or personal data** are included.
- **Unencrypted CSV:** Exported CSV files are **plain, unencrypted UTF-8 text** and go wherever you choose to share or save them.

When you tap the **Share weekly plan** button in the Routine tab app bar:

- AM/PM passes plain text (`AM/PM weekly plan`, Monday–Sunday Morning/Night step names, night labels, and any routine warnings under `Notes`) directly to the Android share sheet (`share_plus`).
- **Contents:** Contains your own product names, layering order, and routine warnings; it does not include dates, streak counts, or history logs.
- **Destination:** The shared text is plain unencrypted text and goes wherever you choose to send it (messaging app, notes app, clipboard, etc.).

## 7. Deleting All Data

Because AM/PM `1.18.0` stores no personal data on any server, you can erase all app data at any time:

1. **Clear app data:** Android **Settings -> Apps -> AM/PM -> Storage -> Clear storage** (deletes Hive data, widget cache, and cached backup/export files), **or**
2. **Uninstall AM/PM:** Removes the app and all private app data from the device.
3. **Exported files & photos:** Delete any `am_pm_backup_*.json`, `am_pm_history_*.csv`, or local photo files you previously saved or shared outside the app.
