# AM/PM Test Report

- **Date:** 2026-12-03
- **Version:** `1.7.0+15` (from `pubspec.yaml`, commit `e7710f8`)
- **Automated suite:** Pure-Dart unit tests (`flutter test`) and static analysis (`flutter analyze`). No widget or integration test suite exists yet (`AMPM-012`).

## 1. Automated Checks (`2026-12-03`, `1.7.0+15`)

### Static Analysis (`flutter analyze`)

- **Command:** `flutter analyze`
- **Exit code:** `1`
- **Result:** `0 errors`, `0 warnings`, `1 info`
  - `info`: `lib/cores/cores.dart:3:1` — `'package:flutter/material.dart' is deprecated` recommending `package:material_ui/material_ui.dart` (known; tracked in `AMPM-036` / `AMPM-012`).

### Unit Tests (`flutter test`)

- **Command:** `flutter test`
- **Exit code:** `0`
- **Result:** `173 passed`, `0 failed`, `0 skipped` across 14 test files:

| Test File | Tests | Result | Scope |
|---|---:|---|---|
| `test/cores/utils/notification_service_test.dart` | 13 | Pass | Tap payload routing, `09:00` expiry fire-time calculation, `isReminderValid` boundaries (`7d`, `14d`, `30d`). |
| `test/cores/utils/safe_storage_test.dart` | 9 | Pass | Hive write failure propagation & state rollback across all notifiers (including `DayOverridesNotifier` and `IrritationModeNotifier`), `am_pm_corrupt_<name>_<ts>` preservation & latest-1 pruning, `SkinCareProduct.generateId` range/uniqueness. |
| `test/features/backup/data/backup_service_test.dart` | 8 | Pass | Atomic 7-key restore rollback on mid-restore write failure (including `am_pm_day_overrides` and `am_pm_irritation_mode`, deleting absent keys) and clean success ordering (including ignoring expired `irritationMode`). |
| `test/features/backup/domain/backup_codec_test.dart` | 16 | Pass | `schemaVersion: 1` encode/decode round-trip (including optional `dayOverrides` and `irritationMode`), malformed/wrong-app/newer-schema/bad-date rejections, legacy backups without `routineConfig`/`dayOverrides`/`irritationMode`, invalid `routineConfig`/`dayOverrides`/`irritationMode`, and `1..2147482999` / duplicate product ID rejections. |
| `test/features/daily_log/domain/history_calendar_test.dart` | 4 | Pass | Monday-first month grids, `Done`/`Partial`/`Missed`/`Paused`/`Empty` precedence, future days, monthly stats. |
| `test/features/daily_log/domain/streak_calculator_test.dart` | 21 | Pass | `dateKey`, `parseDateKey`, `current` streak, `longestStreak`, skipped/paused day bridging, unfinished today. |
| `test/features/reminders/domain/notification_action_coordinator_test.dart` | 8 | Pass | Ack-first live UI handoff (no double-write under slow async work), dead-UI headless fallback, 5 s ack timeout fallback, duplicate `actionId` suppression, already-done write skip, old-timestamp execution without reload-only branch, serialized FIFO UI queue for rapid taps. |
| `test/features/reminders/domain/reminder_message_builder_test.dart` | 8 | Pass | Fixed IDs `2147483002..2147483015`, AM/PM message formatting, `nextInstanceOfWeekdayAndTime` with and without `notBeforeDate` pause floor. |
| `test/features/reminders/domain/routine_notification_actions_test.dart` | 25 | Pass | Action ID parsing, `1.4.1`–`1.7.0` payload slot parsing & Today routing, snooze (`2147483100`/`2147483101`), override (`2147483102`/`2147483103`) & irritation (`2147483200..2147483273`) ID non-collision, `parseWeeklyReminderId`, `+15 min` snooze fire time, `shouldScheduleSnooze`, `DailyLogNotifier` snooze + override + day-0 irritation one-shot cancel on completion, and full `decideSlotSchedule` / `planWeekdaySlotSchedule` matrices. |
| `test/features/routine/domain/day_override_test.dart` | 16 | Pass | Single-day skip active, skip routine, night swaps (`Rest`/`Retinol`/`AHA`/`Mask`), layering/Retinol-AHA separation, expired/deleted product fallback, 60-day pruning, excused streak & History `"Skipped by you"`, swap/`skip_active` one-shot (`2147483102`/`2147483103`) + planned weekly alarm scheduling, undo, swap->skip, pause, time-passed, cross-midnight cancellation, and widget skipped/swapped snapshots. |
| `test/features/routine/domain/irritation_mode_test.dart` | 8 | Pass | Active/gentle-restart/inactive phase rules, duration bounds (`1..30`), Retinol/AHA exclusion with AM Sunscreen preserved and `"Recovery night"` label, 7-day gentle restart 1st-Retinol & 1st-AHA cap to `"Rest night"`, resolution precedence with `DayOverrideResolver`, bounded alarm scheduling (`<= 34` UI / `<= 48` max, `2147483200..2147483273`), and JSON validation. |
| `test/features/routine/domain/routine_config_test.dart` | 7 | Pass | `0..3` retinol/AHA limits, dynamic mask ceiling & auto-clamp, JSON parsing, `1.3.0` storage clamping. |
| `test/features/routine/domain/routine_engine_test.dart` | 13 | Pass | Layering order, sunscreen AM-only, strong-active PM-only & separation, even spreading, rotation, masks, warnings, and 80-combination config regression matrix. |
| `test/features/widget/domain/widget_summary_test.dart` | 17 | Pass | `15:00` slot cutoff, first 3 steps, blocked/empty fallback, snapshot JSON round-trip, one-tap `markSlotDone`. |
| **Total** | **173** | **Pass** | |

## 2. Repeatable Manual & Emulator Verification Checklist

`Last Result` entries below reflect only what is recorded in repository history (`CHANGELOG.md`, `RELEASE.md`, `DEVELOPMENT.md`, `docs/reports/`) and direct emulator/build runs; real-phone checks are marked `Pending`.

| Check | How | Last Result | Version |
|---|---|---|---|
| **Notification permission prompts** | Fresh install -> enable Morning/Night in Settings, save product with expiry reminder, and restore a backup with reminders enabled; verify Android `POST_NOTIFICATIONS` prompt appears once when ungranted and warning shows when denied. | not recorded | — |
| **Pause & reboot routine alarms** | Enable reminders -> Pause 1 day -> inspect `adb shell dumpsys alarm` for delayed weekly alarms on/after `pausedUntil` -> reboot device -> verify `ScheduledNotificationBootReceiver` restores alarms. | not recorded | — |
| **Expiry `09:00` alarm** | Add product expiring in 8 days with `1 week before` -> inspect `adb shell dumpsys alarm` for `09:00` local fire time and verify tap opens Shelf tab. | not recorded | — |
| **Widget Done with app killed** | Place **AM/PM Routine** widget -> return Home -> `adb shell am kill com.example.am_pm` -> tap **Done** on widget -> confirm widget shows `<Slot> · Done` + streak (`Morning · Done`, `Streak: 2 days`) and Today reflects checked steps (`4/4`) on reopen. | Pass (`emulator-5554`, `2026-12-03`: widget `Morning · Done` / `Streak: 2 days` while killed; Today `4/4`) | `1.7.0+15` |
| **Backup export & restore round-trip** | Settings -> Export backup -> confirm share sheet opens with `am_pm_backup_YYYY-MM-DD.json`; restore both legacy `1.6.1` backup (ignoring absent `irritationMode`) and `1.7.0` Gentle Restart backup -> confirm shelf, logs, routine config, reminders, irritation mode, and theme match. | Pass (`emulator-5554`, `2026-12-03`: `am_pm_backup_2026-12-03.json` share sheet + 1.6.1 & 1.7.0 restores) | `1.7.0+15` |
| **Invalid backup rejection** | Settings -> Restore from backup -> pick truncated JSON, non-AM/PM JSON, or invalid product ID JSON -> confirm error snackbar and zero changes to existing data. | Pass (`backup_codec_test.dart`; emulator `"The file is damaged"` toast on invalid schema) | `1.7.0+15` |
| **Light & dark mode** | Switch Settings theme (`System` / `Light` / `Dark`) and toggle Android night mode (`adb shell cmd uimode night yes/no`) -> verify Today, History, Routine, Shelf, Settings, and Home widget legibility. | Pass (emulator screenshots refreshed) | `1.4.1+10` |
| **T1–T5 Notification Done / Snooze / Upgrade regression** | `emulator-5554` verification of live Done (`NOTIFS=0`, 14 alarms), killed-app Done with `AmPmWidgetBridgePlugin` widget redraw, rapid foreground taps, Snooze `+15 min` & completion cancellation, and `1.5.0 -> 1.5.1` upgrade alarm preservation. | Pass (`emulator-5554`, `2026-12-02`) | `1.5.1+12` |
| **Signed APK signature, badging & permissions** | Build `--release --split-per-abi`, verify SHA-256 cert via `apksigner verify --print-certs`, check `aapt2 dump badging` and permissions (0 new permissions). | Pass (`dist/AM-PM-1.7.0-arm64.apk`: `20,086,238` bytes, `versionName='1.7.0'`, `versionCode='2015'`, SHA-256 `A0C7FF770AC607BBCFA5654947012FF06C02E5746977053BE4940956AB5B7505`, cert `0e8ae4cc...`, 0 new permissions) | `1.7.0+15` |
| **1.7.0 Irritation Mode sheet, active Recovery night, strong swap drop & Swap omission** | Swap Night to `Retinol night`, tap `"Skin feels irritated"`, verify `Mild 3d`/`Moderate 7d`/`Strong 14d`, `3/5/7/10/14` chips, `"Gentle restart afterwards"` default ON, and neutral disclaimer; start 7 days -> verify `swap_retinol` dropped, Morning kept `Daily Sunscreen` (`0/4`), Night shows `Recovery night` (`0/3`, Retinol/AHA absent), and Swap tonight lists only `Rest night`/`Mask night`. | Pass (`emulator-5554`, `2026-12-03`: `"Irritation mode until 9 Dec (day 1 of 7)"`, `Recovery night` `0/3`, `Adjust Night -> Swap tonight` `Rest`/`Mask` only) | `1.7.0+15` |
| **1.7.0 Routine tab untouched weekly plan, History & Settings row** | Under active Irritation Mode and Gentle Restart, open Routine tab, History day detail (`3 Dec 2026`), and Settings; verify Routine keeps weekly `Retinol night`/`AHA night` alongside banners & capped-day notes, History marks `"Irritation mode"`, and Settings shows active/restart status + `End early`/`Turn off`. | Pass (`emulator-5554`, `2026-12-03`: Routine Mon kept `3. Retinol Treatment` + banner/notes; History `"Irritation mode"`; Settings row synced) | `1.7.0+15` |
| **1.7.0 Bounded mode one-shots (`<= 34` UI), live fired Recovery notification & End early / Turn off cleanup** | Dump `dumpsys alarm` under default active mode (`18 <= 34` alarms), configure `3/3/1` at `10:05 AM` (`24 <= 34` alarms), wait for `10:05` fire (`dumpsys notification --noredact`), tap `End early` -> confirm 14 alarms restored; restore Gentle Restart `1.7.0` backup -> dump `dumpsys alarm` (`18 <= 34` alarms, capped Mon/Tue/Wed/Sat one-shots) -> tap `Turn off` -> confirm 14 weekly alarms restored. | Pass (`emulator-5554`, `2026-12-03`: `id=2147483201` fired `Night routine: Recovery night` / `Gentle Cleanser > Niacinamide Serum > Barrier Moisturizer`; `End early` & `Turn off` each restored exact 14 weekly alarms) | `1.7.0+15` |
| **1.7.0 Post-15:00 Home Widget `"Recovery night"` & cross-midnight mode expiry** | Verify Home Widget displays `"Recovery night · 3 steps"` when local time is `>= 15:00`, and verify automatic window expiry across midnight without opening the app until morning. | NEEDS MANUAL (emulator wall clock was `10:08 AM`, showing `Morning`; non-root `ro.debuggable=0` disallows clock jump; covered by `widget_summary_test.dart`, `irritation_mode_test.dart`, `day_override_test.dart`, and `DailyLogView._refreshTodayIfNeeded()`) | `1.7.0+15` |
| **1.6.1 T1–T5 Override one-shots & single-day overrides** | Verified `1.6.0` & `1.6.1` single-day skip active/routine, swaps, Undo, History `"Skipped by you"`, widget skipped/swapped, and `2147483102`/`2147483103` one-shot firing/cancellation. | Pass (`emulator-5554`, `2026-12-02`; T5 cross-midnight manual on non-root emulator) | `1.6.1+14` |
| **Real-phone check: Samsung S26 Ultra (`1.7.0+15`)** | Install `dist/AM-PM-1.7.0-arm64.apk` on Samsung S26 Ultra (battery Unrestricted), test **Skin feels irritated** / **End early** / **Turn off**, verify post-`15:00` Home Widget `"Recovery night"`, test **Done** and **Snooze 15 min** from lock screen and killed state, verify cross-midnight mode expiry, and verify Export/Restore backup. | Pending | `1.7.0+15` |
