# AM/PM Test Report

- **Date:** 2026-12-03
- **Version:** `1.7.1+16` (from `pubspec.yaml`, commit `77227c6`)
- **Automated suite:** Unit tests and widget overflow tests (`flutter test`) plus static analysis (`flutter analyze`). Broader UI integration tests remain tracked in `AMPM-012`.

## 1. Automated Checks (`2026-12-03`, `1.7.1+16`)

### Static Analysis (`flutter analyze`)

- **Command:** `flutter analyze`
- **Exit code:** `1`
- **Result:** `0 errors`, `0 warnings`, `1 info`
  - `info`: `lib/cores/cores.dart:3:1` — `'package:flutter/material.dart' is deprecated` recommending `package:material_ui/material_ui.dart` (known; tracked in `AMPM-036` / `AMPM-012`).

### Unit & Widget Tests (`flutter test`)

- **Command:** `flutter test`
- **Exit code:** `0`
- **Result:** `176 passed`, `0 failed`, `0 skipped` across 15 test files (`173` -> `176`, `+3` widget scaling tests):

| Test File | Tests | Result | Scope |
|---|---:|---|---|
| `test/cores/utils/notification_service_test.dart` | 13 | Pass | Tap payload routing, `09:00` expiry fire-time calculation, `isReminderValid` boundaries (`7d`, `14d`, `30d`). |
| `test/cores/utils/safe_storage_test.dart` | 9 | Pass | Hive write failure propagation & state rollback across all notifiers (including `DayOverridesNotifier` and `IrritationModeNotifier`), `am_pm_corrupt_<name>_<ts>` preservation & latest-1 pruning, `SkinCareProduct.generateId` range/uniqueness. |
| `test/features/backup/data/backup_service_test.dart` | 8 | Pass | Atomic 7-key restore rollback on mid-restore write failure (including `am_pm_day_overrides` and `am_pm_irritation_mode`, deleting absent keys) and clean success ordering (including ignoring expired `irritationMode`). |
| `test/features/backup/domain/backup_codec_test.dart` | 16 | Pass | `schemaVersion: 1` encode/decode round-trip (including optional `dayOverrides` and `irritationMode`), malformed/wrong-app/newer-schema/bad-date rejections, legacy backups without `routineConfig`/`dayOverrides`/`irritationMode`, invalid `routineConfig`/`dayOverrides`/`irritationMode`, and `1..2147482999` / duplicate product ID rejections. |
| `test/features/daily_log/domain/history_calendar_test.dart` | 4 | Pass | Monday-first month grids, `Done`/`Partial`/`Missed`/`Paused`/`Empty` precedence, future days, monthly stats. |
| `test/features/daily_log/domain/streak_calculator_test.dart` | 21 | Pass | `dateKey`, `parseDateKey`, `current` streak, `longestStreak`, skipped/paused day bridging, unfinished today. |
| `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | 3 | Pass | Widget layout overflow checks at `Size(360, 780)` and `TextScaler.linear(2.0)` on `DailyLogView` + Adjust Night sheet, `HistoryView` + Day detail sheet, and `RemindersView` (Settings) + `IrritationModeSheet`. |
| `test/features/reminders/domain/notification_action_coordinator_test.dart` | 8 | Pass | Ack-first live UI handoff (no double-write under slow async work), dead-UI headless fallback, 5 s ack timeout fallback, duplicate `actionId` suppression, already-done write skip, old-timestamp execution without reload-only branch, serialized FIFO UI queue for rapid taps. |
| `test/features/reminders/domain/reminder_message_builder_test.dart` | 8 | Pass | Fixed IDs `2147483002..2147483015`, AM/PM message formatting, `nextInstanceOfWeekdayAndTime` with and without `notBeforeDate` pause floor. |
| `test/features/reminders/domain/routine_notification_actions_test.dart` | 25 | Pass | Action ID parsing, `1.4.1`–`1.7.1` payload slot parsing & Today routing, snooze (`2147483100`/`2147483101`), override (`2147483102`/`2147483103`) & irritation (`2147483200..2147483273`) ID non-collision, `parseWeeklyReminderId`, `+15 min` snooze fire time, `shouldScheduleSnooze`, `DailyLogNotifier` snooze + override + day-0 irritation one-shot cancel on completion, and full `decideSlotSchedule` / `planWeekdaySlotSchedule` matrices. |
| `test/features/routine/domain/day_override_test.dart` | 16 | Pass | Single-day skip active, skip routine, night swaps (`Rest`/`Retinol`/`AHA`/`Mask`), layering/Retinol-AHA separation, expired/deleted product fallback, 60-day pruning, excused streak & History `"Skipped by you"`, swap/`skip_active` one-shot (`2147483102`/`2147483103`) + planned weekly alarm scheduling, undo, swap->skip, pause, time-passed, cross-midnight cancellation, and widget skipped/swapped snapshots. |
| `test/features/routine/domain/irritation_mode_test.dart` | 8 | Pass | Active/gentle-restart/inactive phase rules, duration bounds (`1..30`), Retinol/AHA exclusion with AM Sunscreen preserved and `"Recovery night"` label, 7-day gentle restart 1st-Retinol & 1st-AHA cap to `"Rest night"`, resolution precedence with `DayOverrideResolver`, bounded alarm scheduling (`<= 34` UI / `<= 48` max, `2147483200..2147483273`), and JSON validation. |
| `test/features/routine/domain/routine_config_test.dart` | 7 | Pass | `0..3` retinol/AHA limits, dynamic mask ceiling & auto-clamp, JSON parsing, `1.3.0` storage clamping. |
| `test/features/routine/domain/routine_engine_test.dart` | 13 | Pass | Layering order, sunscreen AM-only, strong-active PM-only & separation, even spreading, rotation, masks, warnings, and 80-combination config regression matrix. |
| `test/features/widget/domain/widget_summary_test.dart` | 17 | Pass | `15:00` slot cutoff, first 3 steps, blocked/empty fallback, snapshot JSON round-trip, one-tap `markSlotDone`. |
| **Total** | **176** | **Pass** | |

## 2. Repeatable Manual & Emulator Verification Checklist

`Last Result` entries below reflect only what is recorded in repository history (`CHANGELOG.md`, `RELEASE.md`, `DEVELOPMENT.md`, `docs/reports/`) and direct emulator/build runs; real-phone checks are marked `Pending`.

| Check | How | Last Result | Version |
|---|---|---|---|
| **1.7.1 Accessibility text scaling (`1.0` / `1.3` / `2.0`) & Home Widget** | Set `adb shell settings put system font_scale` to `1.0`, `1.3`, and `2.0`; navigate Today, Adjust Night sheet, Routine, Shelf (with Add/Edit sheet and Delete dialog), History (calendar cells and Day sheet), Settings (time rows, Pause chips, Routine steppers, Irritation card, theme buttons, Backup), and Irritation Mode sheet; inspect `uiautomator dump` bounds and `logcat` (`RenderFlex overflowed|A RenderFlex`); check Home Widget at `1.3` and `2.0`; reset `font_scale` to `1.0`. | Pass (`emulator-5554`, `2026-12-03`: 0 clipped bounds, 0 `RenderFlex overflowed` log lines; Home widget Done usable at `1.3` [60×33 dp] and `2.0` [80×44 dp]; debug overflow checks covered at `2.0` in `text_scaling_overflow_test.dart`; `font_scale` reset to `1.0`) | `1.7.1+16` |
| **1.7.1 Emulator smoke test (signed x86_64 release)** | Verify cold launch, all 3 tabs, History, Settings, Shelf add/edit/delete, Backup export share sheet & `1.7.0` restore, Widget **Done**, live reminder fire with **Done** and **Snooze 15 min** actions, and 14 weekly alarms (`2147483002..2147483015`) in `dumpsys alarm` / `dumpsys activity intents`. | Pass (`emulator-5554`, `2026-12-03`: cold launch `1105ms`, `SmokeTonic`->`SmokeTonic2`->delete, `am_pm_backup_2026-12-03.json` export & `1.6.1`/`1.7.0` restore, widget `Morning · Done` / `Streak: 2 days`, live `id=2147483008` `"Morning routine"` notification with `Done` + `Snooze 15 min`, and all 14 `PendingIntentRecord`s verified) | `1.7.1+16` |
| **Signed APK signature, badging & permissions** | Build `--release --split-per-abi`, verify SHA-256 cert via `apksigner verify --print-certs`, check `aapt2 dump badging` and permissions (identical to `1.7.0`). | Pass (`dist/AM-PM-1.7.1-arm64.apk`: `19,737,658` bytes [`-348,580` bytes vs `1.7.0`], `versionName='1.7.1'`, `versionCode='2016'`, cert SHA-256 `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`, 0 permission differences) | `1.7.1+16` |
| **Manual / remaining overflow checks (Add/Edit Product, Swap sheet, dialogs, toasts)** | Manually verify on a real phone (or future widget tests) at `2.0×` system font scale + zoomed Screen Zoom: `AddProductBottomSheet`, `_showSwapNightSheet`, Delete confirmation `AlertDialog`, and long `Toast` overlays. | Pass visually on `emulator-5554` at `2.0×` (`1.7.1+16`); automated widget coverage tracked in `AMPM-012` | `1.7.1+16` |
| **Notification permission prompts** | Fresh install -> enable Morning/Night in Settings, save product with expiry reminder, and restore a backup with reminders enabled; verify Android `POST_NOTIFICATIONS` prompt appears once when ungranted and warning shows when denied. | not recorded | — |
| **Pause & reboot routine alarms** | Enable reminders -> Pause 1 day -> inspect `adb shell dumpsys alarm` for delayed weekly alarms on/after `pausedUntil` -> reboot device -> verify `ScheduledNotificationBootReceiver` restores alarms. | not recorded | — |
| **Expiry `09:00` alarm** | Add product expiring in 8 days with `1 week before` -> inspect `adb shell dumpsys alarm` for `09:00` local fire time and verify tap opens Shelf tab. | not recorded | — |
| **Widget Done with app killed** | Place **AM/PM Routine** widget -> return Home -> `adb shell am kill com.example.am_pm` -> tap **Done** on widget -> confirm widget shows `<Slot> · Done` + streak and Today reflects checked steps on reopen. | Pass (`emulator-5554`, `2026-12-03`: widget `Morning · Done` / `Streak: 2 days` while killed; Today `4/4`) | `1.7.0+15` |
| **Invalid backup rejection** | Settings -> Restore from backup -> pick truncated JSON, non-AM/PM JSON, or invalid product ID JSON -> confirm error snackbar and zero changes to existing data. | Pass (`backup_codec_test.dart`; emulator `"The file is damaged"` toast on invalid schema) | `1.7.0+15` |
| **Light & dark mode** | Switch Settings theme (`System` / `Light` / `Dark`) and toggle Android night mode (`adb shell cmd uimode night yes/no`) -> verify Today, History, Routine, Shelf, Settings, and Home widget legibility. | Pass (emulator screenshots refreshed) | `1.4.1+10` |
| **T1–T5 Notification Done / Snooze / Upgrade regression** | `emulator-5554` verification of live Done (`NOTIFS=0`, 14 alarms), killed-app Done with `AmPmWidgetBridgePlugin` widget redraw, rapid foreground taps, Snooze `+15 min` & completion cancellation, and `1.5.0 -> 1.5.1` upgrade alarm preservation. | Pass (`emulator-5554`, `2026-12-02`) | `1.5.1+12` |
| **1.7.0 Irritation Mode & Gentle Restart verification** | Swap Night, start Irritation Mode, verify Recovery night, strong swap drop, Swap omission, untouched weekly Routine tab, History `"Irritation mode"`, Settings row, bounded mode alarms (`<= 34` UI), live fired Recovery notification (`id=2147483201`), Gentle Restart restore (`18` alarms), and `End early` / `Turn off` restoring 14 weekly alarms. | Pass (`emulator-5554`, `2026-12-03`) | `1.7.0+15` |
| **1.7.0 Post-15:00 Home Widget `"Recovery night"` & cross-midnight mode expiry** | Verify Home Widget displays `"Recovery night · 3 steps"` when local time is `>= 15:00`, and verify automatic window expiry across midnight without opening the app until morning. | NEEDS MANUAL (emulator wall clock was `10:08 AM`, showing `Morning`; non-root `ro.debuggable=0` disallows clock jump; covered by unit tests) | `1.7.0+15` |
| **1.6.1 T1–T5 Override one-shots & single-day overrides** | Verified `1.6.0` & `1.6.1` single-day skip active/routine, swaps, Undo, History `"Skipped by you"`, widget skipped/swapped, and `2147483102`/`2147483103` one-shot firing/cancellation. | Pass (`emulator-5554`, `2026-12-02`; T5 cross-midnight manual on non-root emulator) | `1.6.1+14` |
| **Real-phone check: Samsung S26 Ultra (`1.7.1+16`)** | Install `dist/AM-PM-1.7.1-arm64.apk` on Samsung S26 Ultra (battery Unrestricted): test Settings -> Display -> **Font size** (max) and **Screen zoom** across Today/Routine/Shelf/History/Settings/sheets, check One UI Home Widget layout & Done tap, enable **TalkBack** and swipe through icon-only buttons (`History`, `Settings`, `Undo`, `Adjust`, `Add product`, `Product options`, `Clear search`, steppers), and confirm post-`15:00` widget & lock-screen notification actions. | Pending | `1.7.1+16` |
