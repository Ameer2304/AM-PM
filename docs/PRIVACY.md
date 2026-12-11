# AM/PM Privacy & Data Handling

- **Version:** `1.20.1` (`1.20.1+31`)
- **Last updated:** 2026-12-12

## 1. Local-First Core & Optional Online Features (`1.20.1`)

AM/PM's core — shelf, routine planning, active conflict rules, daily checklist, history, reminders, alarms, widgets, backup/restore, skin diary, wishlist, and ingredient guide — runs **100% offline** with no user accounts, no sign-in, no cloud sync, no telemetry, and no ads.

All saved user data stays on your Android device inside the app's private storage. Android Auto Backup and device-to-device transfer are **disabled** (`android:allowBackup="false"`, and `android/app/src/main/res/xml/backup_rules.xml` plus `data_extraction_rules.xml` exclude every storage domain including `<device-transfer>`), so Google backup and cable/cloud device transfer never copy Hive files, shared preferences, widget preferences, keys, or photos. To move to a new phone, use **Settings -> Backup -> Export backup** and **Restore from backup** (JSON backups do not include image files):

- **Hive box (`am_pm_local_cache`):** Product shelf (including optional step notes, 0–10 min wait times, 1–5 ratings, Testing flag, lifecycle status, purchase price/date, active concentration, stored PAO months, weekday pinning, step-order locks, volume ml/g, empties counter, local photo paths, and body zone), custom ingredients to avoid list, personal ingredient guide notes, offline wishlist, custom routine templates, local-only skin diary (entries, zone tags, notes, and local photo paths), daily checklist history (including optional skip reason tags and daily skin check-in tags), routine frequency and retinol-buffering settings, retinol ramp-up state, travel mode dates, single-day overrides, irritation mode window, reminder settings (morning/night times, weekend times, quiet hours, follow-up nudges, sunscreen reapply, evening streak check-in, paused dates), theme mode and appearance options (AMOLED dark mode, accent palette), minimal mode preference, currency label preference, online features toggle (`am_pm_online_features`), Gemini assist toggle (`am_pm_gemini_enabled`) and first-use consent flag (`am_pm_gemini_consent_accepted`), optional Weather & UV preference/location/cache (`am_pm_weather_uv`), onboarding/demo flags, first-run tip flags, last backup timestamp, and any preserved corrupt startup payloads.
- **Durable on-device photos (`<filesDir>/photos/`):** Product and skin diary photos you pick are copied into the app's private files directory as `<= 1600 px` EXIF-stripped JPEGs (so they survive clearing app cache and never retain camera GPS/EXIF metadata), deleted when the product, diary entry, or photo is removed, and never included in JSON backups or sent over the network.
- **Encrypted local key store (`flutter_secure_storage`):** Your optional personal Google AI Studio Gemini API key is encrypted with Android Keystore (`RSA-OAEP` + `AES-GCM`) in app-private storage, never shipped in the app, never logged, never included in app JSON backups/share text/diagnostics, and excluded along with all app storage from Android Auto Backup and device-to-device transfer (`android:allowBackup="false"`, `backup_rules.xml`, and `data_extraction_rules.xml`).
- **Android `SharedPreferences` (`am_pm_widget_prefs`):** Cached daily routine summary (`Routine`, `Streak`, and `Expiring soon` home screen widgets) and background callback handle.
- **In-memory diagnostic logs (`AppLogger`):** Bounded 200-entry session ring buffer viewable/copyable under Settings -> About -> **Diagnostic logs**; never persisted off-device or uploaded.

## 2. Optional Online Product Lookup (`1.18.0`, `AMPM-019`)

AM/PM includes an optional **Find online** product lookup in the Add/Edit product form (`AMPM-019`):

- **What is sent:** **Only** the search text you type into the lookup box (trimmed, max 100 characters), plus standard HTTPS request headers (`User-Agent: AM-PM/1.20.1+31`, `Accept: application/json`, and your network IP address as required by TCP/HTTPS). **No** device ID, no shelf or routine data, no history logs, no skin diary photos, and no personal notes are ever sent.
- **To whom:** **Open Beauty Facts** (`https://world.openbeautyfacts.org/cgi/search.pl`), an open-data cosmetics catalog maintained by Open Food Facts (data licensed under the **Open Database License (ODbL) v1.0**).
- **When:** **Only** when you explicitly open **Find online** and tap **Search** (or press Enter). Nothing runs in the background, on app launch, or on a schedule.
- **How to turn it off:** Toggle **Settings -> Online features** OFF (default ON). When OFF, **Find online** and all Gemini buttons are hidden and zero network requests can be triggered. The toggle is stored locally (`am_pm_online_features`) and excluded from backups.
- **Transport & response safety:** Cleartext HTTP is disabled at both the Android manifest (`android:usesCleartextTraffic="false"`) and Dart HTTP client layers. Requests use HTTPS only with a 10 s timeout, no automatic retries, and a 1 MB response size cap. API responses are treated as untrusted: strings are stripped of control characters and length-capped, results are capped at 20, unknown fields and links are ignored/never opened, raw responses are discarded, and tapping a match only prefills the form (running the same offline INCI active parser) — nothing is saved until you review and tap **Save**.

## 3. Optional Gemini Assist (`1.19.0`, `AMPM-018`)

Starting in `1.19.0`, AM/PM includes optional, user-triggered **Gemini assist** powered by your own personal Google AI Studio API key (`gemini-3.5-flash-lite` over HTTPS at `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent`):

- **What is sent:**
  - **Explain ingredients:** **Only** the sanitized ingredient list (capped at the first 40 unique ingredients) that exists in the product form, plus the prompt schema.
  - **Scan label:** **Only** the single product-label photo you pick for that action, downscaled to `<= 1280 px` on the long side and freshly JPEG re-encoded (which strips all EXIF metadata such as GPS/camera tags).
  - **Test key (Settings):** A lightweight `GET` request to `/v1beta/models/gemini-3.5-flash-lite` with your API key in the `x-goog-api-key` header (never in URLs or query strings).
- **Never sent:** Skin or diary photos, routine logs, History, notes, prices, shelf contents, stored product photos, and device identifiers are **never** sent.
- **When it is sent:** **Only** when you have saved your own API key, **Online features** and **Gemini assist** are both ON, you have accepted the first-use consent dialog, and you explicitly tap a Gemini button (**Explain ingredients** or **Scan label**), inspect the exact preview of what will be sent (the ingredient text or the resized, EXIF-stripped JPEG), and tap **Send**. Tapping **Cancel** sends nothing. Nothing ever runs in the background.
- **Google Gemini API data-use terms (free tier / Unpaid Services):** According to Google's **Gemini API Additional Terms of Service** (`https://ai.google.dev/gemini-api/terms`, effective March 23, 2026), when using **Unpaid Services** (the free tier), Google uses submitted prompts, system instructions, uploaded images/files, and model responses to provide, improve, and develop Google products, services, and machine learning technologies, and human reviewers may read, annotate, and process that content (disconnected from your Google Account, API key, and Cloud project first). Google's terms explicitly advise: *"Do not submit sensitive, confidential, or personal information to the Unpaid Services."* (Users in the EEA, Switzerland, or the UK, and accounts with active Cloud Billing using Paid Services, fall under Google's Paid Services data-use terms, where Google does not use content to improve its products.)
- **Key storage & backup exclusion:** No API key is shipped in AM/PM. Keys you enter in **Settings -> Online features -> Gemini assist** are stored encrypted via `flutter_secure_storage` (Android Keystore) and are excluded from app JSON backups, share text, diagnostic logs, crash output, and Android Auto Backup / device transfer (`backup_rules.xml` & `data_extraction_rules.xml`). The `am_pm_gemini_enabled` and `am_pm_gemini_consent_accepted` Hive booleans are also excluded from backups.
- **Output handling & non-medical rule:** Every Gemini result is labelled **"AI-generated, may be wrong, not medical advice"**. Responses are validated against a strict JSON schema, control/bidi characters are stripped, strings are length-capped, and malformed outputs are discarded. Gemini never alters your routine, shelf, or settings automatically — extracted label ingredients go through the existing offline `IngredientDictionary` INCI parser and fill the Add/Edit form only after you review and tap **Use**; you still tap **Save**.
- **How to turn it off:** Remove your key, toggle **Gemini assist** OFF, or toggle **Online features** OFF in Settings. With no key or either switch OFF, all Gemini buttons are hidden and AM/PM behaves identically to `1.18.0`.

## 4. Optional Weather & UV Guidance (`1.20.0`, `AMPM-021`)

AM/PM includes optional, opt-in **Weather & UV guidance** in **Settings -> Online features**:

- **What is sent:** For forecast lookups (**Check weather & UV** / **Refresh**), **only** your saved city's area coordinates rounded to 2 decimal places (~1.1 km) are sent to `https://api.open-meteo.com/v1/forecast`. When choosing a city (**Find city**), **only** the city search text you type is sent to `https://geocoding-api.open-meteo.com/v1/search`. **No** GPS, no Android location permission, and no shelf/routine/log data are ever sent.
- **To whom:** **Open-Meteo** (`https://open-meteo.com/`, licensed under **CC BY 4.0**, free, no API key).
- **When:** Strictly user-triggered (**Find city**, **Check weather & UV**, **Refresh**). Nothing runs on launch or in the background.
- **Storage & off switch:** Stored locally in `am_pm_weather_uv` (excluded from backups); turning **Weather & UV guidance** or **Online features** OFF hides the Today card immediately.

## 5. Network Audit

- **Application code (`lib/`):** All network I/O is isolated in `lib/cores/network/http_json_client.dart` (using `dart:io` `HttpClient` over HTTPS only; no third-party networking library). `test/cores/network/network_guard_test.dart` scans `lib/` on every `flutter test` run and fails if any file outside `lib/cores/network/` imports `HttpClient` or `http_json_client.dart`, except `lib/features/track_product/data/product_lookup_repository.dart`, `lib/features/gemini/data/gemini_repository.dart`, and `lib/features/weather/data/weather_repository.dart`. Reminders, alarms, widgets, routine planning, backup/restore, Today, and History cannot make network calls.
- **Release APK permissions (`dist/AM-PM-1.20.1-arm64.apk` and `dist/AM-PM-1.20.1-x86_64.apk`):** Verified by `tool/release.ps1` (`aapt2 dump permissions`) — exact 6 permissions listed below, no `CAMERA`, location, or `ACCESS_NETWORK_STATE`, and `android:usesCleartextTraffic="false"`.

## 6. Android Permissions

Declared in `android/app/src/main/AndroidManifest.xml` (exact 6 permissions enforced on the signed `1.20.1+31` release APKs):

| Permission | Source | Why It Exists |
|---|---|---|
| `android.permission.INTERNET` | Main manifest | Used **only** for optional HTTPS product search via Open Beauty Facts when the user taps **Search** in **Find online**, optional user-confirmed HTTPS calls to Google Gemini API (`AMPM-018`) when the user provides their own API key and confirms a preview, and optional user-triggered HTTPS calls to Open-Meteo (`AMPM-021`) when tapping **Find city** or **Check weather & UV** / **Refresh** (all can be turned off in Settings -> **Online features**). |
| `android.permission.POST_NOTIFICATIONS` | Main manifest | Runtime permission on Android 13+ to display Morning/Night routine reminders, nudges, and product expiry reminders. Requested only when the user enables reminders, saves an expiry reminder, or restores a backup with reminders enabled. |
| `android.permission.RECEIVE_BOOT_COMPLETED` | Main manifest | Lets `ScheduledNotificationBootReceiver` restore pending local alarms after the phone reboots or the app updates. |
| `android.permission.USE_EXACT_ALARM` | Main manifest | Allows routine and expiry notifications to fire at the scheduled local time (falls back to inexact alarms if unavailable). |
| `android.permission.VIBRATE` | Merged by `flutter_local_notifications` | Enables notification vibration on scheduled reminders and the optional in-app step wait timer finish vibration on Today. |
| `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Merged by AndroidX `core` | Internal signature-level permission used by AndroidX to protect non-exported dynamic broadcast receivers. |

AM/PM `1.20.1` requests **no** storage, camera, microphone, location, calendar, contacts, or `ACCESS_NETWORK_STATE` permissions. Backup import, local product/diary photo selection, and **Scan label** image picking all use Android's system file picker (`file_picker`), which grants temporary read access only to the user-selected file. Adding a product expiry to Calendar uses Android's `ACTION_INSERT` (`CalendarContract`) intent, which requires zero calendar permissions.

## 7. Data Sources & Licenses

- **Open Beauty Facts** (`https://world.openbeautyfacts.org/`) — Product names, brands, and crowd-sourced INCI ingredient strings returned on demand by **Find online**. Data is made available under the **Open Database License (ODbL) v1.0**; also credited in-app in the lookup sheet (`Source: Open Beauty Facts`) and Settings -> **About**.
- **Google Gemini API** (`https://generativelanguage.googleapis.com/`, terms at `https://ai.google.dev/gemini-api/terms`) — Optional user-triggered ingredient explanations and product label scanning using the user's own Google AI Studio API key; disclosed in the first-use consent dialog, every send preview, every result sheet disclaimer, and Settings -> **About**.
- **Open-Meteo** (`https://open-meteo.com/`, **CC BY 4.0**) — Optional user-triggered city geocoding and UV index / humidity forecasts for Weather & UV guidance (`AMPM-021`); credited in Settings, Today's weather card, and Settings -> **About**.

## 8. Backup & Export Files

When you tap **Export backup** in Settings:

- AM/PM writes `am_pm_backup_YYYY-MM-DD.json` to the app's private cache directory (`Directory.systemTemp`) and hands it to the Android share sheet (`share_plus`).
- **Contents:** Export metadata (`app`, `schemaVersion`, `exportedAt`, `appVersion`), all shelf products (including optional notes, wait times, ratings, Testing flag, status, purchase price/date, concentration, PAO months, weekday pinning, step-order lock, volume ml/g, empties counter, local photo path strings, and body zone), daily checklist history (`am`, `pm`, `done`, and optional `skipReason` and `skinCheckIn` tags per date), reminder settings (including weekend times, quiet hours, follow-up nudges, sunscreen reapply, and evening streak check-in), pause dates, theme mode, weekly routine frequency and retinol-buffering settings, single-day overrides, optional irritation mode window, optional ingredients to avoid list, optional skin diary entries (metadata and local file path strings — image binary bytes are not embedded), optional wishlist items, optional custom routine templates, and optional personal ingredient guide notes. See [BACKUP_FORMAT.md](BACKUP_FORMAT.md) for the exact schema. (Device-local UI/session preferences — online features toggle, Weather & UV settings/cache, minimal mode, currency label, AMOLED/accent theme options, retinol ramp-up, travel mode, onboarding/demo/hint flags — stay local and are not exported.)
- **Unencrypted JSON:** Exported backups are **plain, unencrypted UTF-8 JSON**. Once shared, the file is stored or transmitted wherever you choose (local Downloads folder, cloud drive, messaging app, or email). Treat backup files accordingly and delete old copies you no longer want.

When you tap **Export history as CSV** (in Settings -> Backup or the History screen menu):

- AM/PM writes `am_pm_history_YYYY-MM-DD.csv` to the app's private cache directory (`Directory.systemTemp`) and opens the Android share sheet (`share_plus`).
- **Contents:** Calendar dates (`yyyy-MM-dd`) and daily completion status only (`date,morning,night,status` with `done`/`skipped`/`missing` and `done`/`partial`/`missed`/`paused`/`empty`). **No product names, notes, or personal data** are included.
- **Unencrypted CSV:** Exported CSV files are **plain, unencrypted UTF-8 text** and go wherever you choose to share or save them.

When you tap the **Share weekly plan** button in the Routine tab app bar:

- AM/PM passes plain text (`AM/PM weekly plan`, Monday–Sunday Morning/Night step names, night labels, and any routine warnings under `Notes`) directly to the Android share sheet (`share_plus`).
- **Contents:** Contains your own product names, layering order, and routine warnings; it does not include dates, streak counts, or history logs.
- **Destination:** The shared text is plain unencrypted text and goes wherever you choose to send it (messaging app, notes app, clipboard, etc.).

## 9. Deleting All Data

Because AM/PM `1.20.1` stores no personal data on any server, you can erase all app data at any time:

1. **Clear app data:** Android **Settings -> Apps -> AM/PM -> Storage -> Clear storage** (deletes Hive data, widget cache, and cached backup/export files), **or**
2. **Uninstall AM/PM:** Removes the app and all private app data from the device.
3. **Exported files & photos:** Delete any `am_pm_backup_*.json`, `am_pm_history_*.csv`, or local photo files you previously saved or shared outside the app.
