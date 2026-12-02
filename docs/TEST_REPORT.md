# AM/PM Test Report

- **Date:** 2026-12-02
- **Version:** `1.5.0+11` (from `pubspec.yaml`)
- **Automated suite:** Pure-Dart unit tests (`flutter test`) and static analysis (`flutter analyze`). No widget or integration test suite exists yet (`AMPM-012`).

## 1. Automated Checks (`2026-12-02`, `1.5.0+11`)

### Static Analysis (`flutter analyze`)

- **Command:** `flutter analyze`
- **Exit code:** `1`
- **Result:** `0 errors`, `0 warnings`, `1 info`
  - `info`: `lib/cores/cores.dart:3:1` — `'package:flutter/material.dart' is deprecated` recommending `package:material_ui/material_ui.dart` (known; tracked in `AMPM-036` / `AMPM-012`).

### Unit Tests (`flutter test`)

- **Command:** `flutter test`
- **Exit code:** `0`
- **Result:** `125 passed`, `0 failed`, `0 skipped` across 11 test files:

| Test File | Tests | Result | Scope |
|---|---:|---|---|
| `test/cores/utils/notification_service_test.dart` | 13 | Pass | Tap payload routing, `09:00` expiry fire-time calculation, `isReminderValid` boundaries (`7d`, `14d`, `30d`). |
| `test/cores/utils/safe_storage_test.dart` | 7 | Pass | Hive write failure propagation & state rollback across all notifiers, `am_pm_corrupt_<name>_<ts>` preservation & latest-1 pruning, `SkinCareProduct.generateId` range/uniqueness. |
| `test/features/backup/data/backup_service_test.dart` | 5 | Pass | Atomic restore rollback on mid-restore write failure (including deleting keys absent before restore) and clean success ordering. |
| `test/features/backup/domain/backup_codec_test.dart` | 14 | Pass | `schemaVersion: 1` encode/decode round-trip, malformed/wrong-app/newer-schema/bad-date rejections, legacy backups without `routineConfig`, invalid `routineConfig`, and `1..2147482999` / duplicate product ID rejections. |
| `test/features/daily_log/domain/history_calendar_test.dart` | 4 | Pass | Monday-first month grids, `Done`/`Partial`/`Missed`/`Paused`/`Empty` precedence, future days, monthly stats. |
| `test/features/daily_log/domain/streak_calculator_test.dart` | 21 | Pass | `dateKey`, `parseDateKey`, `current` streak, `longestStreak`, skipped/paused day bridging, unfinished today. |
| `test/features/reminders/domain/reminder_message_builder_test.dart` | 8 | Pass | Fixed IDs `2147483002..2147483015`, AM/PM message formatting, `nextInstanceOfWeekdayAndTime` with and without `notBeforeDate` pause floor. |
| `test/features/reminders/domain/routine_notification_actions_test.dart` | 16 | Pass | Action ID parsing, `1.4.1`/`1.5.0` payload slot parsing & Today routing, snooze IDs (`2147483100`/`2147483101`) non-collision & replacement, `parseWeeklyReminderId`, `+15 min` snooze fire time, `shouldScheduleSnooze` (paused/done/other-slot/empty), `DailyLogNotifier` snooze cancel on completion (and skip on write failure), `routineReminderActions` config. |
| `test/features/routine/domain/routine_config_test.dart` | 7 | Pass | `0..3` retinol/AHA limits, dynamic mask ceiling & auto-clamp, JSON parsing, `1.3.0` storage clamping. |
| `test/features/routine/domain/routine_engine_test.dart` | 13 | Pass | Layering order, sunscreen AM-only, strong-active PM-only & separation, even spreading, rotation, masks, warnings, and 80-combination config regression matrix. |
| `test/features/widget/domain/widget_summary_test.dart` | 17 | Pass | `15:00` slot cutoff, first 3 steps, blocked/empty fallback, snapshot JSON round-trip, one-tap `markSlotDone`. |
| **Total** | **125** | **Pass** | |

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
| **T1 — Notification Done (app in background)** | Schedule Morning reminder 2 min ahead, press Home, tap **Done** in notification shade; verify notification dismissed (`NOTIFS=0`), no app UI opened (`mCurrentFocus=NotificationShade`), 14 weekly alarms intact (next week `origWhen=2026-12-09 16:37:00.000`), and Today shows Morning `1/1` checked on reopen. | Pass (`emulator-5554`: `id=2147483006`, `actions=2`, `NOTIFS=0`, 14 alarms preserved, Today `Morning 1/1`) | `1.5.0+11` |
| **T2 — Notification Done (app killed)** | Press Home, kill process (`am kill com.example.am_pm`, verify `NO_PID`), let Night reminder fire (`id=2147483007`), tap **Done** in shade; verify `NOTIFS=0`, `mFocusedApp=NexusLauncherActivity`, weekly alarm preserved (`origWhen=2026-12-09 16:43:00.000`), and cold reopen shows `Night 1/1` and `Streak: 1 day`. | Pass (`emulator-5554`: `NO_PID` verified before fire, `NOTIFS=0`, `Night 1/1`, `Streak: 1 day`) | `1.5.0+11` |
| **T3 — Notification Snooze -> re-fire -> Done** | Tap **Snooze 15 min** on Morning reminder; verify `NOTIFS=0`, `Pending alarms per uid: u0a239:15`, snooze `requestCode=2147483100` at `origWhen=+15 min`; advance reminder time to re-fire same text (`Morning routine` / `Cleanser`) while snooze stays pending (`15`), tap **Done**, and verify `NOTIFS=0` and `u0a239:14` (snooze cancelled). | Pass (`emulator-5554`: `requestCode=2147483100` at `+15m`, advanced re-fire + Done cleared `15 -> 14`; real 15m wait left for phone check) | `1.5.0+11` |
| **T4 — Snooze cancelled when marked done on Today** | Tap **Snooze 15 min** (`u0a239:15`, `origWhen=17:02:36.000`), open Today and check off Morning step; verify `dumpsys alarm` shows `u0a239:14` and `Removal history` logs `Reason=alarm_cancelled` for the `+13m40s` snooze. | Pass (`emulator-5554`: `u0a239:15 -> 14`, `alarm_cancelled` logged at exact tap time) | `1.5.0+11` |
| **T5 — Upgrade path `1.4.1` -> `1.5.0`** | Clean install `1.4.1+10`, schedule Morning reminder, press Home, `adb install -r` `1.5.0+11` without launching; let `1.4.1` alarm fire (`actions=0`), tap notification body; verify `1.5.0` opens Today with data intact and reschedules all 14 weekly alarms with `1.5.0` actions. | Pass (`emulator-5554`: `1.4.1` notification fired with no actions, tap opened Today, `u0a240:14` rescheduled) | `1.5.0+11` |
| **Signed APK signature & in-place upgrade** | Build `--release --split-per-abi`, verify SHA-256 cert via `apksigner verify --print-certs`, install over prior release with `adb install -r` and confirm Hive data is preserved. | Pass (`apksigner` SHA-256 `0e8ae4cc...` & `versionName='1.5.0'` verified) | `1.5.0+11` |
| **Release signing fail-fast & debug without `key.properties`** | Temporarily rename `android/key.properties`, confirm `flutter build apk --release --split-per-abi` fails early pointing to `docs/RELEASE.md`, confirm `flutter build apk --debug` succeeds, then restore `android/key.properties`. | Pass (release failed early in 3s; debug succeeded) | `1.4.1+10` (tooling) |
| **Real-phone check: Samsung battery, lock screen & notification actions** | Install `dist/AM-PM-1.5.0-arm64.apk` on Samsung S26 Ultra, set battery to Unrestricted, test **Done** and **Snooze 15 min** (full 15-minute wait) from lock screen and shade with app backgrounded and swiped away, and observe overnight/reboot alarm delivery. | Pending | `1.5.0+11` |
| **Real-phone check: Widget & share sheet** | Place widget on real phone launcher, verify **Done** after idle/background eviction, verify widget sync after notification **Done** (background vs killed), and test **Export backup** -> share to device storage + **Restore from backup**. | Pending | `1.5.0+11` |
