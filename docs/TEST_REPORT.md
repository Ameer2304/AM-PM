# AM/PM Test Report

- **Date:** 2026-12-02
- **Version:** `1.6.0+13` (from `pubspec.yaml`, commit `3887186`)
- **Automated suite:** Pure-Dart unit tests (`flutter test`) and static analysis (`flutter analyze`). No widget or integration test suite exists yet (`AMPM-012`).

## 1. Automated Checks (`2026-12-02`, `1.6.0+13`)

### Static Analysis (`flutter analyze`)

- **Command:** `flutter analyze`
- **Exit code:** `1`
- **Result:** `0 errors`, `0 warnings`, `1 info`
  - `info`: `lib/cores/cores.dart:3:1` — `'package:flutter/material.dart' is deprecated` recommending `package:material_ui/material_ui.dart` (known; tracked in `AMPM-036` / `AMPM-012`).

### Unit Tests (`flutter test`)

- **Command:** `flutter test`
- **Exit code:** `0`
- **Result:** `151 passed`, `0 failed`, `0 skipped` across 13 test files:

| Test File | Tests | Result | Scope |
|---|---:|---|---|
| `test/cores/utils/notification_service_test.dart` | 13 | Pass | Tap payload routing, `09:00` expiry fire-time calculation, `isReminderValid` boundaries (`7d`, `14d`, `30d`). |
| `test/cores/utils/safe_storage_test.dart` | 8 | Pass | Hive write failure propagation & state rollback across all notifiers (including `DayOverridesNotifier`), `am_pm_corrupt_<name>_<ts>` preservation & latest-1 pruning, `SkinCareProduct.generateId` range/uniqueness. |
| `test/features/backup/data/backup_service_test.dart` | 6 | Pass | Atomic 6-key restore rollback on mid-restore write failure (including `am_pm_day_overrides` and deleting keys absent before restore) and clean success ordering. |
| `test/features/backup/domain/backup_codec_test.dart` | 15 | Pass | `schemaVersion: 1` encode/decode round-trip (including optional `dayOverrides`), malformed/wrong-app/newer-schema/bad-date rejections, legacy backups without `routineConfig`/`dayOverrides`, invalid `routineConfig`/`dayOverrides`, and `1..2147482999` / duplicate product ID rejections. |
| `test/features/daily_log/domain/history_calendar_test.dart` | 4 | Pass | Monday-first month grids, `Done`/`Partial`/`Missed`/`Paused`/`Empty` precedence, future days, monthly stats. |
| `test/features/daily_log/domain/streak_calculator_test.dart` | 21 | Pass | `dateKey`, `parseDateKey`, `current` streak, `longestStreak`, skipped/paused day bridging, unfinished today. |
| `test/features/reminders/domain/notification_action_coordinator_test.dart` | 8 | Pass | Ack-first live UI handoff (no double-write under slow async work), dead-UI headless fallback, 5 s ack timeout fallback, duplicate `actionId` suppression, already-done write skip, old-timestamp execution without reload-only branch, serialized FIFO UI queue for rapid taps. |
| `test/features/reminders/domain/reminder_message_builder_test.dart` | 8 | Pass | Fixed IDs `2147483002..2147483015`, AM/PM message formatting, `nextInstanceOfWeekdayAndTime` with and without `notBeforeDate` pause floor. |
| `test/features/reminders/domain/routine_notification_actions_test.dart` | 16 | Pass | Action ID parsing, `1.4.1`/`1.5.0`/`1.5.1` payload slot parsing & Today routing, snooze IDs (`2147483100`/`2147483101`) non-collision & replacement, `parseWeeklyReminderId`, `+15 min` snooze fire time, `shouldScheduleSnooze` (paused/done/other-slot/empty), `DailyLogNotifier` snooze cancel on completion (and skip on write failure), `routineReminderActions` config. |
| `test/features/routine/domain/day_override_test.dart` | 15 | Pass | Single-day skip active, skip routine, night swaps (`Rest`/`Retinol`/`AHA`/`Mask`), layering/Retinol-AHA separation, expired/deleted product fallback, 60-day pruning, excused streak & History `"Skipped by you"`, reminder skip/Undo & swap text, and widget skipped/swapped snapshots. |
| `test/features/routine/domain/routine_config_test.dart` | 7 | Pass | `0..3` retinol/AHA limits, dynamic mask ceiling & auto-clamp, JSON parsing, `1.3.0` storage clamping. |
| `test/features/routine/domain/routine_engine_test.dart` | 13 | Pass | Layering order, sunscreen AM-only, strong-active PM-only & separation, even spreading, rotation, masks, warnings, and 80-combination config regression matrix. |
| `test/features/widget/domain/widget_summary_test.dart` | 17 | Pass | `15:00` slot cutoff, first 3 steps, blocked/empty fallback, snapshot JSON round-trip, one-tap `markSlotDone`. |
| **Total** | **151** | **Pass** | |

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
| **T1 — Notification Done (app alive in background)** | Schedule Morning reminder, go Home keeping app alive (`PID_ALIVE=9067`), tap **Done** in shade; verify notification dismissed (`NOTIFS=0`), 14 weekly alarms intact (`origWhen=2026-12-09 21:32:00.000`), widget updates live (`Night · Done`, `Streak: 1 day`), and Today shows `Morning 1/1` (`checked="true"`), `Night 1/1`, `Streak: 1 day`. | Pass (`emulator-5554`, `2026-12-02 21:32:36 +08`: `id=2147483006`, `NOTIFS=0`, `u0a240:14`, widget + Today updated) | `1.5.1+12` |
| **T2 — Notification Done (app killed) + immediate widget refresh** | Place 4×2 `AM/PM Routine` widget, kill app via `am kill com.example.am_pm` (verify empty PID before fire and tap), let Night `id=2147483007` fire, tap **Done** in shade; verify within seconds without opening app that `NOTIFS=0`, `u0a240:14`, widget redraws to `Night · Done` (`Streak: 0 days`), and cold reopen shows `Night 1/1`. | Pass (`emulator-5554`, `2026-12-02 21:29:01 +08`: `PID_BEFORE_DONE=''`, `NOTIFS=0`, `u0a240:14`, widget `Night · Done` without opening app, Today `Night 1/1`) | `1.5.1+12` |
| **T3 — Rapid foreground taps & already-done slot** | Verify tapping **Done** on an already-done Morning notification dismisses cleanly (`NOTIFS=0`, `u0a240:14`, 0 errors); then fire Morning (`2147483006`) and Night (`2147483007`) together while Today is in foreground and rapidly tap **Done** on both back-to-back; verify `NOTIFS=0`, `u0a240:14`, zero errors in logcat, and Today shows `Morning 1/1`, `Night 1/1`, `Streak: 1 day`. | Pass (`emulator-5554`, `2026-12-02 21:39:24 +08` & `21:44:45 +08`: `NOTIFS=0`, `u0a240:14`, 0 logcat errors, both slots `1/1`, `Streak: 1 day`) | `1.5.1+12` |
| **T4 — Snooze regression** | Uncheck Morning, fire Morning reminder, tap **Snooze 15 min**; verify `origWhen=+15 min` (`2026-12-02 22:02:21.000`, `u0a240:15`); check off Morning on Today and verify pending snooze is cancelled (`u0a240:14`). | Pass (`emulator-5554`, `2026-12-02 21:47:23 +08` -> `21:47:46 +08`: `u0a240:15 -> 14`, `+15m` alarm removed) | `1.5.1+12` |
| **T5 — Upgrade path `1.5.0` -> `1.5.1`** | Verify `1.5.0` (`versionCode=4011`) with 14 `RTC_WAKEUP` alarms, `adb install -r` `1.5.1` (`versionCode=4012`); verify `MY_PACKAGE_REPLACED` recreates all 14 alarms before launch (`e6f7d0e -> b07e7fc`), shelf intact, and tapping `id=2147483006` body from Shelf opens Today. | Pass (`emulator-5554`, `2026-12-02 21:12:14 +08` & `21:20:14 +08`: 14 alarms restored on upgrade, data intact, body tap routed Shelf -> Today) | `1.5.1+12` |
| **Signed APK signature, badging & permissions** | Build `--release --split-per-abi`, verify SHA-256 cert via `apksigner verify --print-certs`, check `aapt2 dump badging` and `aapt2 dump permissions` (0 new permissions vs `1.5.1`). | Pass (`dist/AM-PM-1.6.0-arm64.apk`: `19,954,882` bytes, `versionName='1.6.0'`, `versionCode='2013'`, SHA-256 `0e8ae4cc...`, 0 new permissions) | `1.6.0+13` |
| **Single-day override: Skip tonight's active** | On Wednesday (`AHA night`, `0/3`), tap Adjust Night -> **Skip tonight's active**; verify `Rest night` (`0/2`), AHA Toner removed, banner `"Active skipped for today"` + `Undo`. | Pass (`emulator-5554`, `2026-12-02`: `AHA night` -> `Rest night` `0/2`, AHA Toner excluded, `Undo` shown) | `1.6.0+13` |
| **Single-day override: Swap tonight & Routine tab unchanged** | Swap tonight through `Rest night` (`0/2`), `Retinol night` (`0/3`, AHA excluded), and back to `AHA night (planned)`; verify Routine tab still lists Wednesday as `AHA night`. | Pass (`emulator-5554`, `2026-12-02`: all 4 shelf-backed options listed with previews; swaps enforced rules; Routine tab unchanged) | `1.6.0+13` |
| **Single-day override: Skip routine, History, Streak & Reminder suppression** | Skip both Morning and Night; verify Morning sheet has no Swap/Active option, streak stays `2 days`, History marks `2 Dec 2026` as `Paused` / `Skipped by you`, and Night alarm moves from `2026-12-02 22:31:00.000` to `2026-12-09 22:31:00.000` without firing (`NOTIFS=0`). | Pass (`emulator-5554`, `2026-12-02 22:30:22` -> `22:31:57`: `COUNT: 14`, `origWhen=2026-12-09 22:31:00.000`, `NOTIFS=0`, streak `2 days`, History `Skipped by you`) | `1.6.0+13` |
| **Single-day override: Undo restores planned routine & reminder** | Set Night reminder to `23:31` while skipped (`origWhen=2026-12-09 23:31:00.000`), tap `Undo` on Night; verify `AHA night` (`0/3`) restored and alarm re-armed for today. | Pass (`emulator-5554`, `2026-12-02`: `COUNT: 14`, `origWhen=2026-12-02 23:31:00.000 exactAllowReason=policy_permission`) | `1.6.0+13` |
| **Single-day override: Home screen widget (skipped & swapped)** | Place `AM/PM Routine` widget while Night is skipped, then swap Night to `Retinol night`; verify skipped hides steps & Done button (`"Skipped today"`) and swapped shows `"Retinol night · 3 steps"` + `Done` + 3 steps. | Pass (`emulator-5554`, `2026-12-02`: skipped `widget_subtitle="Skipped today"`, no `widget_done_button`; swapped `widget_subtitle="Retinol night · 3 steps"`, `widget_done_button="Done"`) | `1.6.0+13` |
| **Single-day override: Backup export, 1.6.0 restore & 1.5.1 legacy restore** | Export backup (opens Share sheet with `am_pm_backup_2026-12-02.json`), `pm clear`, restore 1.6.0 JSON with `dayOverrides`, then restore `1.5.1+12` JSON without `dayOverrides`. | Pass (`emulator-5554`, `2026-12-02`: 1.6.0 restored Morning skipped + Night swapped to `Retinol night`; 1.5.1 legacy restored cleanly with empty overrides) | `1.6.0+13` |
| **Release signing fail-fast & debug without `key.properties`** | Temporarily rename `android/key.properties`, confirm `flutter build apk --release --split-per-abi` fails early pointing to `docs/RELEASE.md`, confirm `flutter build apk --debug` succeeds, then restore `android/key.properties`. | Pass (release failed early in 3s; debug succeeded) | `1.4.1+10` (tooling) |
| **Real-phone check: Samsung battery, lock screen & notification actions** | Install `dist/AM-PM-1.6.0-arm64.apk` on Samsung S26 Ultra, set battery to Unrestricted, test **Done** and **Snooze 15 min** (full 15-minute wait) from lock screen and shade with app backgrounded and swiped away, verify single-day skip suppresses tonight's alarm, and observe overnight/reboot alarm delivery. | Pending | `1.6.0+13` |
| **Real-phone check: Widget, overrides & share sheet** | Place widget on real phone launcher, verify **Done** after idle/background eviction, verify immediate widget sync on skip/swap and killed-app notification **Done**, and test **Export backup** -> share to device storage + **Restore from backup**. | Pending | `1.6.0+13` |
