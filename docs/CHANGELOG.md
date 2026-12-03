# Changelog

All notable changes to AM/PM are documented below, derived from the repository git history.

## 1.7.1 (`1.7.1+16`) — 2026-12-03

- **Accessibility text scaling & TalkBack tooltips (`AMPM-033`):** Removed the `0.85..0.99` `textScaler` clamp in `lib/app/am_pm_app.dart` and removed double-scaling in `Sizers.sp` (`lib/cores/utils/sizer.dart`) so Android system font scaling applies cleanly. Updated responsive sizing, `Wrap`/`Expanded`/`Flexible`, scrollable modal sheets/dialogs, dynamic `AppBar.toolbarHeight`, `>= 48dp` icon touch targets, and TalkBack tooltips/semantics across `NavBarView`, `DailyLogView` (+ Adjust/Swap sheets), `HistoryView` (+ Day sheet), `RoutineView`, `IrritationModeSheet`, `TrackProductView` (+ `AddProductBottomSheet` & delete dialog), `RemindersView` (Settings), `CalendarDropdown`, `DropDownWidget`, `HintTipCard`, and `Toast` (`77227c6`).
- **Dead code, unused dependency & asset cleanup (`AMPM-035`):** Deleted `lib/cores/shared/app_bar.dart` (`CustomAppBar`) and its barrel export, unused `AppRouter` helpers (`goTo`, `go`, `goReplace`, `clearPath`, `goBack`), unused `Button` constructors (`loading`, `smallSized`, `textOnly`, `icon`), `AmPmTheme.theme`, `ExpiryReminder.fromJson`, `Toast.showSuccessToast`, `AppLogger.logSuccess`, `WidgetExtension.expand`, `SessionManager.getCachedBuiltInType` (kept `deleteStoredBuiltInType` as actively used), `LocalNotificationService.resolvedTimezoneName`, `RoutineView.route`, `RemindersView.route`, `cupertino_icons`, 5 unused Poppins font weights (`Thin`, `ExtraLight`, `Light`, `ExtraBold`, `Black`) + TTF assets, and old APKs in `dist/` (keeping only `dist/AM-PM-1.7.1-arm64.apk`) (`77227c6`).
- **Tests, release & verification:** Added `test/features/daily_log/presentation/text_scaling_overflow_test.dart` (`176` passing tests across `15` files, `0` analyzer errors/warnings), bumped to `1.7.1+16` (`pubspec.yaml`, `backupAppVersion`), reduced signed `arm64` APK by `348,580` bytes (`20,086,238` -> `19,737,658`, identical permissions), verified font scales `1.0`/`1.3`/`2.0` + Home widget on `emulator-5554` (0 clipping, 0 overflow log entries, reset to `1.0`), and passed full release smoke checks (`77227c6`).

## 1.7.0 (`1.7.0+15`) — 2026-12-03

- **Irritation Mode & Gentle Restart (`AMPM-005`):** Added **Skin feels irritated** from Today and Settings (`irritation_mode_sheet.dart`) with severity suggestions (`Mild` 3d, `Moderate` 7d, `Strong` 14d), direct day chips (`3`, `5`, `7`, `10`, `14`), `"Gentle restart afterwards"` toggle (default ON), neutral guidance disclaimer, and **End early** / **Turn off** controls (`e7710f8`).
- **Pure routine filter & weekly plan separation (`AMPM-005`):** Added pure-Dart `IrritationMode` and `IrritationModeResolver` (`lib/features/routine/domain/irritation_mode.dart`) layered cleanly before `DayOverrideResolver` without mutating `RoutineEngine`, `RoutineConfig`, or `RoutinePlan`: while active, removes Retinol/AHA and non-sunscreen strong-active products in the engine's exact layering order, keeps AM Sunscreen, shows Night as `"Recovery night"`, drops any pre-existing strong swap on today, and omits strong swaps (`swap_retinol`/`swap_aha`) from Swap tonight; during the optional 7-day gentle restart (`analyzeRestartWindow`), keeps the first planned Retinol night and first planned AHA night and caps extra strong nights to `"Rest night"`, while the Routine tab continues displaying the untouched weekly schedule alongside banners and capped-day notes (`e7710f8`).
- **Bounded reminder scheduling, storage, History, Widget & Backups:** Persisted state in `am_pm_irritation_mode` via `IrritationModeNotifier` (persist-before-mutate rollback, corrupt backup preservation, automatic expiry clearing), scheduled bounded mode one-shots under reserved IDs `2147483200..2147483273` (`<= 34` UI / `<= 48` max alarms, keeping weekly alarms on planned text), surfaced `"Irritation mode"` / `"Easing back in"` in History day details, synced effective steps to the home screen widget (live and headless), and added optional `data.irritationMode` to `schemaVersion: 1` backups with atomic 7-key restore (`e7710f8`).
- **Tests, build & emulator verification:** Fixed wall-clock timezone comparison in `planWeekdaySlotSchedule`, added `test/features/routine/domain/irritation_mode_test.dart` (`173` passing across `14` files, `0` analyzer errors/warnings), verified signed APK (`dist/AM-PM-1.7.0-arm64.apk`, 0 new permissions), verified active mode, Swap tonight omission, Routine/History/Settings views, live fired `Recovery night` notification (`id=2147483201`), End early / Turn off alarm cleanup, Gentle Restart restore & capped alarms, Export backup share sheet, and killed-app widget **Done** on `emulator-5554`, and bumped version to `1.7.0+15` (`e7710f8`).

## 1.6.1 (`1.6.1+14`) — 2026-12-02

- **Fix stale swapped & active-skipped reminder text (`AMPM-004`):** Stopped writing swapped or active-skipped text into repeating weekly alarms (`2147483002..2147483015`). Weekly alarms now always carry the planned `RoutinePlan` text; when a today-only swap (`swap_*`) or active skip (`skip_active`) changes today's text before fire time (and the slot is enabled, unpaused, and not yet done), `RoutineReminderService` delays that single weekly alarm (`delayFirstFire: true`) to next week and schedules one non-repeating one-shot notification for today under reserved ID **`2147483102`** (Morning) or **`2147483103`** (Night) with the same **Done** / **Snooze 15 min** actions and `routine:morning` / `routine:night` payload (`b4531c0`).
- **Pure scheduling decision & complete cancellation paths:** Extracted `RoutineNotificationActions.decideSlotSchedule(...)` (`lib/features/reminders/domain/routine_notification_actions.dart`) and ensured Undo, tapping the planned type, skipping after a swap, marking the slot done (Today, widget, or notification), pausing, disabling, and midnight rollover all cancel `2147483102`/`2147483103` while keeping next week's planned weekly alarm intact (`b4531c0`).
- **Tests, verification & release:** Added 7 unit tests covering the full `decideSlotSchedule` matrix and expanded `day_override_test.dart` (`158` passing across `13` files), verified T1–T4 on `emulator-5554` (T5 cross-midnight marked manual on non-root emulator), verified signed APK (`dist/AM-PM-1.6.1-arm64.apk`, 0 new permissions), and bumped version to `1.6.1+14` (`b4531c0`).

## 1.6.0 (`1.6.0+13`) — 2026-12-02

- **Single-day routine overrides (`AMPM-004`):** Added per-date, per-slot overrides for today only on the Today screen without modifying the weekly schedule (`RoutinePlan` or `RoutineConfig`). For any unfinished slot, users can **Skip tonight's / today's active** (when a removable strong active or mask is present), **Skip this routine**, or **Swap tonight** (Night-only: `Rest night`, `Retinol night`, `AHA night`, or `Mask night`, offered only when supported by non-expired shelf products), with a neutral inline banner and one-tap **Undo** (`3887186`).
- **Rule-safe resolution & persistence (`AMPM-004`):** Added pure-Dart `DayOverrideResolver` (`lib/features/routine/domain/day_override.dart`) reusing `RoutineEngine.buildPmSteps` so expired exclusion, Retinol/AHA separation, PM layering order, and safe `Rest night` fallback always hold. Persisted overrides under Hive key `am_pm_day_overrides` via `DayOverridesNotifier` with persist-before-mutate rollback, corrupt-value preservation (`am_pm_corrupt_day_overrides_<ts>`), and automatic 60-day pruning on load (`3887186`).
- **Streak, History, reminder & widget integration (`AMPM-004`):** Kept skipped slots streak-neutral (shown as `"Skipped by you"` in History), suppressed today's skipped reminder with `delayFirstFire: true` (preserving next week's recurring alarm, cancelling pending snoozes, and restoring today's alarm on Undo if the time has not passed), updated today's swapped notification text only when `scheduledDate` is today, and synced overrides to the Android home screen widget (`"Skipped today"` with **Done** hidden when skipped; swapped night label and steps when swapped) (`3887186`).
- **Backup & tests:** Added optional `dayOverrides` to `schemaVersion: 1` offline backups (strict validation on restore, backwards compatible when omitted, atomic 6-key restore ordering with `am_pm_products_list` last), added `test/features/routine/domain/day_override_test.dart` plus backup/storage tests (151 total passing across 13 files), verified on `emulator-5554`, and bumped version to `1.6.0+13` (`3887186`).

## 1.5.1 (`1.5.1+12`) — 2026-12-02

- **Immediate widget refresh after killed-app notification Done:** Extracted the widget `MethodChannel` (`com.example.am_pm/widget`) from `MainActivity` into local Android path plugin `packages/am_pm_widget_bridge` (`AmPmWidgetBridgePlugin`), registered via `GeneratedPluginRegistrant` on every `FlutterEngine` (UI, widget headless, and notification headless) with zero pub.dev dependencies and zero new permissions. Headless notification **Done** now pushes a fresh widget snapshot immediately without opening the app (`79617e8`).
- **Safe notification action handoff & serialized UI queue (`NotificationActionCoordinator`):** Added pure-Dart `NotificationActionCoordinator` (`lib/features/reminders/domain/notification_action_coordinator.dart`) with immediate synchronous ack on UI receipt before async work, a 5-second ack timeout, stable `actionId` (`<slot>:<sentAtMs>`) deduplication, already-done write skipping, and a serialized FIFO UI work queue shared between live notification actions and live widget **Done** taps. Removed the premature `ageMs > 1500` reload-only branch and dead `SessionManager.reloadFromDisk()` / `DailyLogNotifier.reloadFromStorage()` helpers (`79617e8`).
- **Single-open-Hive safety for widget background callbacks:** Kept `AmPmWidgetBridgePlugin.activeChannel` bound across Activity configuration changes and guarded `homeWidgetBackgroundEntryPoint` with an `IsolateNameServer` live-UI-port check before opening Hive so background widget callbacks forward to the live UI isolate when one exists (`79617e8`).
- **Docs, tests & verification:** Corrected the documented snooze action ID from `routine_snooze_15` to `routine_snooze`, added 8 unit tests in `test/features/reminders/domain/notification_action_coordinator_test.dart` (133 total passing across 12 files), verified T1–T5 on `emulator-5554` (including killed-app widget redraw and `1.5.0` -> `1.5.1` upgrade), and bumped version to `1.5.1+12` (`79617e8`).

## 1.5.0 (`1.5.0+11`) — 2026-12-02

- **Notification Done & Snooze actions (`AMPM-006`):** Added **Done** (`routine_done`) and **Snooze 15 min** (`routine_snooze`) action buttons to Morning and Night routine reminder notifications (and their snoozes) with zero new permissions or dependencies (`83fa416`). Expiry notifications keep no action buttons, and tapping the notification body continues to open Today.
- **Headless & live-isolate handling (`AMPM-006`):** Declared `com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver` (`android:exported="false"`, kept in `proguard-rules.pro`) and wired `onDidReceiveBackgroundNotificationResponse` so **Done** marks the slot complete using the shared `markSlotDone` logic without opening the app UI—handing off over `IsolateNameServer` when the app is alive (updating Today/History and the home screen widget immediately) or falling back to a fresh Hive open/write/close when the app is killed (`83fa416`). On write failure, the notification stays visible; on success, next week's recurring alarm is preserved while any pending snooze for that slot is cancelled.
- **Snooze scheduling & cleanup (`AMPM-006`):** Assigned disjoint snooze notification IDs `2147483100` (Morning) and `2147483101` (Night) in the reserved band so a second snooze replaces the first without colliding with product or weekly IDs; skipped snoozing when paused or already done; cancelled pending snoozes automatically when the slot is completed in Today or the widget, or when reminders are paused/disabled (`83fa416`).
- **Tests & version bump:** Added 16 unit tests in `test/features/reminders/domain/routine_notification_actions_test.dart` (125 total passing), verified T1–T5 on `emulator-5554`, and bumped version to `1.5.0+11` (`83fa416`).
- **Release signing hygiene (`AMPM-031`, tooling & docs):** Validated `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`, and keystore file existence) early on release Gradle tasks in `android/app/build.gradle` without affecting debug builds, added tracked `android/key.properties.example`, updated `docs/RELEASE.md`, fixed stale reminder-pause docs (`docs/ARCHITECTURE.md`, `docs/DEVELOPMENT.md`), listed all unit test files in `docs/DEVELOPMENT.md`, and removed local paths from tracked files.

## 1.4.1 (`1.4.1+10`) — 2026-12-02

- **Safe storage writes (`AMPM-029a`):** Propagated Hive write failures from `SessionManager` (including `storeObjectList`) via rethrow backed by a minimal `KeyValueStore` interface; updated `ProductNotifier`, `DailyLogNotifier`, `ReminderSettingsNotifier`, `RoutineConfigNotifier`, and `ThemeModeNotifier` to persist before mutating state (or roll back to storage) and return failure status so UI actions show `"Could not save changes. Please try again."` once per failed action without leaving unsaved state on screen (`9572d4a`).
- **Corrupt data preservation (`AMPM-029a`):** On startup decode failure for any persisted key (`products`, `daily_logs`, `reminder_settings`, `routine_config`, `theme_mode`), preserved the raw stored payload under `am_pm_corrupt_<name>_<timestamp>` (keeping only the latest copy per name) so subsequent edits never silently overwrite it (`9572d4a`).
- **Atomic backup restore (`AMPM-029b`):** Updated `BackupService.applyBackup` to snapshot all touched Hive keys before writing, roll back the snapshot per key on any write failure, reload providers from storage, and show `"Restore failed. Your existing data was kept."` without touching notifications or the home screen widget; rescheduling, permission requests, and widget refreshes now run only after all writes succeed (`9572d4a`).
- **Product ID validation & safe generation (`AMPM-030`):** Enforced integer product IDs in `1..2147482999` (below the `2147483000+` routine reminder band) and uniqueness inside `BackupCodec.decode`, and fixed `SkinCareProduct.generateId` so generated IDs never enter the reserved band or collide with existing products; added unit tests for ID validation, atomic restore rollback/success, save failure rollback, and corrupt payload preservation, and bumped version to `1.4.1+10` (`9572d4a`).

## 1.4.0 (`1.4.0+9`) — 2026-12-02

- Added the **History** screen (`HistoryView`), reached from a calendar icon button in the Today screen header (keeping the 3-tab bottom navigation unchanged) (`69b6c28`).
- Added a Monday-first month calendar built with plain Flutter widgets and `intl` (no calendar package), previous/next month navigation, non-selectable future days, outlined Today indicator, distinct color-blind-safe shape + color glyphs (`Done`, `Partial`, `Missed`, `Paused`, `Empty`), a legend, a stats header (`Current streak`, `Best streak`, and monthly completion count), an empty state, and read-only day detail bottom sheets (`69b6c28`).
- Added pure-Dart `StreakCalculator.longestStreak` (matching `StreakCalculator.current` rules without changing `current`) and `HistoryCalendarBuilder` (`lib/features/daily_log/domain/history_calendar.dart`) with unit tests (`test/features/daily_log/domain/streak_calculator_test.dart`, `test/features/daily_log/domain/history_calendar_test.dart`), and bumped version to `1.4.0+9` (`69b6c28`).

## 1.3.1 (`1.3.1+8`) — 2026-12-02

- Aligned Settings **Routine** steppers, `RoutineConfig` validation, and `BackupCodec` with `RoutineEngine`'s existing limits from one shared source on `RoutineConfig`: retinol `0..3`, AHA `0..3`, and mask `0..(7 - retinol - AHA)` (`5a0dbf3`).
- Automatically clamped stored mask nights down when raising retinol or AHA shrinks available rest nights, removed the now-unreachable combined-7 block message, and replaced the high-frequency note with *"3 nights a week is the maximum. Higher frequency can irritate skin. Increase slowly."* when retinol or AHA is `3` (`5a0dbf3`).
- Clamped stored `1.3.0` Hive configs that exceed the new limits on load (without resetting to defaults), updated the Settings live preview to include scheduled mask nights from `routinePlanProvider`, updated unit and 80-combo engine regression tests, and bumped version to `1.3.1+8` (`5a0dbf3`).

## 1.3.0 (`1.3.0+7`) — 2026-12-02

- Added a **Routine** section in Settings with steppers for Retinol, AHA, and Mask nights per week (`0..7`, defaults `2 / 1 / 1`), a **Reset to defaults** action, blocking validation for `retinol + AHA <= 7` with an inline message, a soft irritation note when retinol `> 4` or AHA `> 3`, and a one-line live preview taken directly from `RoutineEngine` (`289b841`).
- Persisted routine frequency settings under Hive key `am_pm_routine_config` via `RoutineConfigNotifier` (corrupt/missing JSON falls back to defaults without overwriting) and wired `routinePlanProvider`, Routine tab, Today checklist, routine reminders, and the home screen widget (live and headless background callback) through the existing provider flow (`289b841`).
- Added optional `routineConfig` (`retinolNights`, `ahaNights`, `maskNights`) to `schemaVersion: 1` offline backups with full validation on restore and backwards compatibility for older backups (`289b841`).
- Added unit tests for `RoutineConfig`, an exhaustive 288-combination `RoutineEngine` regression test, and `BackupCodec` tests (including legacy backups without `routineConfig` and invalid configs); bumped version to `1.3.0+7` (`289b841`).

## 1.2.0 (`1.2.0+6`) — 2026-12-02

- Added a resizable Android home screen widget (minimum 2×1) backed by a native `AppWidgetProvider` + `MethodChannel` + `SharedPreferences` JSON bridge with zero new dependencies or permissions (`0cd831f`).
- Shows Morning before `15:00` local time and Night from `15:00` with step count, first 3 step names from `RoutineEngine`, light/dark theme sync, blocked/empty fallback (`"Add products in the app"`), and `"Done"` + streak count once completed (`0cd831f`).
- Added one-tap **Done** check-off (writing directly to `am_pm_daily_logs` in Hive both when the app is running and via a headless Dart background callback when closed, without rescheduling notifications) and widget-body tap routing to the Today tab (`0cd831f`).
- Added pure-Dart domain logic (`lib/features/widget/domain/widget_summary.dart`), unit tests (`test/features/widget/domain/widget_summary_test.dart`), and bumped version to `1.2.0+6` (`0cd831f`).

## 1.1.2 (`1.1.2+5`) — 2026-12-02

- Fixed an off-by-one bug in product expiry reminder validation (`isReminderValid`) by delegating to `LocalNotificationService.computeExpiryFireTime` (calendar-date comparison with the `09:00` fire time) via `ExpiryReminder.period`, so validation and scheduling always agree (`687d8aa`).
- Added unit tests covering all `1 week before`, `2 weeks before`, and `1 month before` expiry validation boundaries (`test/cores/utils/notification_service_test.dart`) and bumped version to `1.1.2+5` (`687d8aa`).

## 1.1.1 (`1.1.1+4`) — 2026-12-01

- Requested Android notification permission (`POST_NOTIFICATIONS`) when saving a product with an expiry reminder and after restoring a backup with reminders enabled, skipping the prompt when already granted and showing a warning toast/snackbar if denied (`70c2552`).
- Kept paused routine reminders repeating weekly after `pausedUntil` using Android `ScheduledNotificationRepeatFrequency.Weekly` so reminders resume automatically without opening the app while staying silent during the pause (`70c2552`).
- Scheduled product expiry reminders at `09:00` local time instead of `00:00`, skipping past reminder times, via pure `LocalNotificationService.computeExpiryFireTime` (`70c2552`).
- Added unit tests for paused first-fire dates and expiry reminder fire times (`test/features/reminders/domain/reminder_message_builder_test.dart`, `test/cores/utils/notification_service_test.dart`) and bumped version to `1.1.1+4` (`70c2552`).

## 1.1.0 (`1.1.0+3`) — 2026-12-01

- Untracked local agent files (`.agents/` and `AGENTS.md`) while keeping them on disk (`a5e886f`).
- Ignored `.agents` and `AGENTS.md` in `.gitignore` (`c457394`).
- Added project board (`BOARD.md`) (`5e0d3a6`).
- Added offline JSON **Backup & Restore** in Settings using `share_plus` (export via share sheet) and `file_picker` (system file picker, no storage permissions), and bumped version to `1.1.0+3` (`ad2d6b2`).
- Added pure-Dart `BackupCodec` (`schemaVersion: 1`) with full validation before apply, typed failures, and unit tests (`test/features/backup/domain/backup_codec_test.dart`) (`ad2d6b2`).
- Added `docs/BACKUP_FORMAT.md` and updated `docs/ARCHITECTURE.md` and `README.md` (`ad2d6b2`).
- Added local Ponytail agent instructions (`AGENTS.md`) and project skills (`55566c4`; now untracked in `a5e886f`).
- Reorganized project directory: moved `ANALYSIS_REPORT.md` to `docs/reports/`, mirrored `test/` structure to `lib/features/<feature>/domain/`, updated `.gitignore`, and wrote `docs/reports/CLEANUP_REPORT.md` (`afbe3d3`).
- Added full project documentation (`README.md`, `docs/ARCHITECTURE.md`, `docs/ROUTINE_RULES.md`, `docs/DEVELOPMENT.md`, `docs/CHANGELOG.md`), light-mode emulator screenshots, and Dart `///` doc comments (`c50553e`).

## 1.0.1 (`1.0.1+2`) — 2026-11-28

- Removed dead `skincare_goals` feature, legacy notification helpers, unused routes, and unused SVG assets (`0a52ff3`).
- Fixed Flutter/Dart deprecations (`withValues`, `ColorScheme.surface`, `AppBarTheme.backgroundColor`, redundant imports) (`bc27b42`).
- Cleaned up Gradle configuration for AGP 9 built-in Kotlin and new DSL; removed hardcoded `org.gradle.java.home`; trimmed `.metadata` to Android-only (`14c8ead`).
- Added Shelf search bar, sort chips (`Newest`, `Name A-Z`, `Type`, `Expiry soonest`), and **Expires soon** / **Expired** badges (`ac1474a`).
- Renamed Reminders screen to Settings and added persisted `System` / `Light` / `Dark` theme switching (`d52450d`).
- Routed notification taps to Today (routine reminders) and Shelf (expiry reminders) for both warm and cold starts (`d5f3b44`) and fixed root `/` route handling (`0c59044`).
- Added **Pause reminders** (`1`, `3`, `7`, `14` days + `Resume`) with streak protection and unit tests (`04d907e`).
- Added dismissible first-run hint cards on Today and Shelf plus an actives helper label in the Add/Edit sheet (`e3a8269`).
- Replaced launcher icons with a vector AM/PM adaptive icon and light/dark Android 12+ native splash; removed the typing splash screen and unused `Orelega` font (`e11309d`).
- Bumped version to `1.0.1+2` and updated `docs/RELEASE.md` for `--split-per-abi` builds (`d1eb060`).

## 1.0.0 (`1.0.0+1`) — 2026-11-28

- Forked from `skeen` (`eb0994a`) and stripped to an offline Android-only base (`a978be4`).
- Audited the repository (`1bd06cc`, `6d86b0e`), removed unused legacy code/assets (`a73be9e`), and renamed the app and package to **AM/PM** (`52571be`).
- Upgraded Shelf (`SkinCareProduct` and Add/Edit bottom sheet) with stable product IDs, `ProductType`, `UseTime`, `ActiveIngredient`s, and optional opened/expiry dates (`e8c52ac`).
- Built the pure-Dart `RoutineEngine` with layering order, strong-active night separation, mask nights, warnings, and unit tests (`caba347`).
- Added 3-tab bottom navigation (`Today`, `Routine`, `Shelf`) and the weekly Routine screen (`baeed25`).
- Implemented the Today checklist screen, Hive persistence (`am_pm_daily_logs`), and consecutive-day `StreakCalculator` (`adfe4cf`).
- Added Morning/Night daily routine reminders with `flutter_timezone`, Android exact-alarm & boot receivers, and Reminders settings (`5c41f54`).
- Configured local release keystore signing, R8/ProGuard keep rules, and initial release documentation (`45efcf7`).
