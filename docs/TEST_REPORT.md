# AM/PM Test Report

- **Date:** 2026-12-02
- **Version:** `1.4.1+10` (from `pubspec.yaml`)
- **Automated suite:** Pure-Dart unit tests (`flutter test`) and static analysis (`flutter analyze`). No widget or integration test suite exists yet (`AMPM-012`).

## 1. Automated Checks (`2026-12-02`, `1.4.1+10`)

### Static Analysis (`flutter analyze`)

- **Command:** `flutter analyze`
- **Exit code:** `1`
- **Result:** `0 errors`, `0 warnings`, `1 info`
  - `info`: `lib/cores/cores.dart:3:1` — `'package:flutter/material.dart' is deprecated` recommending `package:material_ui/material_ui.dart` (known; tracked in `AMPM-036` / `AMPM-012`).

### Unit Tests (`flutter test`)

- **Command:** `flutter test`
- **Exit code:** `0`
- **Result:** `109 passed`, `0 failed`, `0 skipped` across 10 test files:

| Test File | Tests | Result | Scope |
|---|---:|---|---|
| `test/cores/utils/notification_service_test.dart` | 13 | Pass | Tap payload routing, `09:00` expiry fire-time calculation, `isReminderValid` boundaries (`7d`, `14d`, `30d`). |
| `test/cores/utils/safe_storage_test.dart` | 7 | Pass | Hive write failure propagation & state rollback across all notifiers, `am_pm_corrupt_<name>_<ts>` preservation & latest-1 pruning, `SkinCareProduct.generateId` range/uniqueness. |
| `test/features/backup/data/backup_service_test.dart` | 5 | Pass | Atomic restore rollback on mid-restore write failure (including deleting keys absent before restore) and clean success ordering. |
| `test/features/backup/domain/backup_codec_test.dart` | 14 | Pass | `schemaVersion: 1` encode/decode round-trip, malformed/wrong-app/newer-schema/bad-date rejections, legacy backups without `routineConfig`, invalid `routineConfig`, and `1..2147482999` / duplicate product ID rejections. |
| `test/features/daily_log/domain/history_calendar_test.dart` | 4 | Pass | Monday-first month grids, `Done`/`Partial`/`Missed`/`Paused`/`Empty` precedence, future days, monthly stats. |
| `test/features/daily_log/domain/streak_calculator_test.dart` | 21 | Pass | `dateKey`, `parseDateKey`, `current` streak, `longestStreak`, skipped/paused day bridging, unfinished today. |
| `test/features/reminders/domain/reminder_message_builder_test.dart` | 8 | Pass | Fixed IDs `2147483002..2147483015`, AM/PM message formatting, `nextInstanceOfWeekdayAndTime` with and without `notBeforeDate` pause floor. |
| `test/features/routine/domain/routine_config_test.dart` | 7 | Pass | `0..3` retinol/AHA limits, dynamic mask ceiling & auto-clamp, JSON parsing, `1.3.0` storage clamping. |
| `test/features/routine/domain/routine_engine_test.dart` | 13 | Pass | Layering order, sunscreen AM-only, strong-active PM-only & separation, even spreading, rotation, masks, warnings, and 80-combination config regression matrix. |
| `test/features/widget/domain/widget_summary_test.dart` | 17 | Pass | `15:00` slot cutoff, first 3 steps, blocked/empty fallback, snapshot JSON round-trip, one-tap `markSlotDone`. |
| **Total** | **109** | **Pass** | |

## 2. Repeatable Manual & Emulator Verification Checklist

`Last Result` entries below reflect only what is recorded in repository history (`CHANGELOG.md`, `RELEASE.md`, `DEVELOPMENT.md`, `docs/reports/`); unrecorded checks are marked `not recorded` and real-phone checks are marked `Pending`.

| Check | How | Last Result | Version |
|---|---|---|---|
| **Notification permission prompts** | Fresh install -> enable Morning/Night in Settings, save product with expiry reminder, and restore a backup with reminders enabled; verify Android `POST_NOTIFICATIONS` prompt appears once when ungranted and warning shows when denied. | not recorded | — |
| **Pause & reboot routine alarms** | Enable reminders -> Pause 1 day -> inspect `adb shell dumpsys alarm` for delayed weekly alarms on/after `pausedUntil` -> reboot device -> verify `ScheduledNotificationBootReceiver` restores alarms. | not recorded | — |
| **Expiry `09:00` alarm** | Add product expiring in 8 days with `1 week before` -> inspect `adb shell dumpsys alarm` for `09:00` local fire time and verify tap opens Shelf tab. | not recorded | — |
| **Widget Done with app killed** | Place **AM/PM Routine** widget -> return Home -> `adb shell am kill com.example.am_pm` -> tap **Done** on widget -> confirm widget shows `<Slot> · Done` + streak and Today reflects checked steps on reopen. | not recorded | — |
| **Backup export & restore round-trip** | Settings -> Export backup -> save JSON -> modify/clear app data -> Restore from backup -> confirm counts dialog -> Replace -> confirm shelf, logs, routine config, reminders, and theme match. | not recorded | — |
| **Invalid backup rejection** | Settings -> Restore from backup -> pick truncated JSON, non-AM/PM JSON, or invalid product ID JSON -> confirm error snackbar and zero changes to existing data. | not recorded | — |
| **History statuses & day sheet** | Restore multi-week log with done, partial, missed, and paused days -> open History from Today -> verify shape+color glyphs, streaks, disabled future days, and read-only day detail bottom sheet. | not recorded | — |
| **Light & dark mode** | Switch Settings theme (`System` / `Light` / `Dark`) and toggle Android night mode (`adb shell cmd uimode night yes/no`) -> verify Today, History, Routine, Shelf, Settings, and Home widget legibility. | Pass (emulator screenshots refreshed) | `1.4.1+10` |
| **Signed APK signature & in-place upgrade** | Build `--release --split-per-abi`, verify SHA-256 cert via `apksigner verify --print-certs`, install over prior release with `adb install -r` and confirm Hive data is preserved. | Pass (`apksigner` SHA-256 verified against [RELEASE.md](RELEASE.md)) | `1.4.1+10` |
| **Release signing fail-fast & debug without `key.properties`** | Temporarily rename `android/key.properties`, confirm `flutter build apk --release --split-per-abi` fails early pointing to `docs/RELEASE.md`, confirm `flutter build apk --debug` succeeds, then restore `android/key.properties`. | Pass (release failed early in 3s; debug succeeded) | `1.4.1+10` (unreleased tooling) |
| **Real-phone check: Samsung battery & alarm delivery** | Install `dist/AM-PM-1.4.1-arm64.apk` on target arm64 phone, set battery to Unrestricted, and observe real-time Morning/Night and expiry delivery overnight and across reboot. | Pending | `1.4.1+10` |
| **Real-phone check: Widget & share sheet** | Place widget on real phone launcher, verify **Done** after idle/background eviction, and test **Export backup** -> share to device storage + **Restore from backup**. | Pending | `1.4.1+10` |
