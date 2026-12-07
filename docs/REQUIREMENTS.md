# AM/PM Requirements

- **Version:** `1.16.0` (`1.16.0+25`)
- **Last updated:** 2026-12-07

## 1. Purpose & Problem Statement

- **Target user:** Someone with several skincare products who forgets what to apply and when.
- **Problem:** Managing layering order, avoiding irritating active clashes (retinol and AHA), remembering expiry dates, and tracking daily consistency across morning and night routines is error-prone from memory.
- **Purpose:** AM/PM turns a user's product shelf into a deterministic weekly AM/PM plan, a daily checklist with streak and history tracking, local reminders, a home screen widget, and offline JSON backups.

## Product principles

- **Offline-first with no accounts:** Core features run locally on the device without servers, sign-in, or internet access.
- **Optional advanced modules:** Extra tracking and tools stay optional so the core daily checklist stays fast and uncluttered.
- **Descriptive, never medical:** Skin observations and summaries are descriptive only, never medical diagnosis or advice; routine rules come from [ROUTINE_RULES.md](ROUTINE_RULES.md) and any new rule requires a verified source before implementation.
- **No guilt or shaming:** No punitive streak resets, guilt-based prompts, or shaming copy.
- **Gap-only shelf suggestions:** Shelf suggestions only point out routine gaps and never recommend brands or push purchases.

## 2. Scope

### In Scope

- Product shelf management (CRUD, categories, use times, actives, optional step notes, optional 0–10 min wait times, optional 1–5 ratings, optional Testing flag, optional lifecycle status with Shelf filter chips, optional purchase price/date with customizable currency label, informational Ingredients to avoid list, opened/expiry dates, search, sort, expiry badges).
- Deterministic 7-day AM/PM routine generation with configurable weekly strong-active and mask frequency.
- Daily Today checklist (including optional in-app step wait timers, optional Minimal mode, optional daily skin check-in tags, single-day skip/swap overrides with optional skip reason tags and Undo, and Irritation Mode with optional gentle restart), streak counter, and History calendar.
- Local Morning/Night routine reminders (with pause windows) and product expiry reminders.
- Light/dark/system theming and Android home screen widget.
- Offline JSON backup export and validated atomic restore, plus UTF-8 CSV history export.
- Direct shortcut from Settings to Android's system notification channel settings (`am_pm_reminders`).

### Out of Scope

- Platforms other than Android (iOS, web, and desktop targets are removed; see `AMPM-023`).
- Accounts, remote servers, cloud sync, analytics, or internet connectivity.
- Medical or dermatological diagnosis, prescription management, or ingredient safety claims beyond [ROUTINE_RULES.md](ROUTINE_RULES.md).
- Explicitly declined items are tracked in [BOARD.md — Not planned](../BOARD.md#not-planned).

## 3. Functional Requirements

### Shelf & Products

- **FR-001** — The app shall allow adding, editing, and deleting skincare products on the shelf.
  - Acceptance: Product requires a non-empty name and accepts type (`Cleanser`, `Toner`, `Serum`, `Treatment`, `Moisturizer`, `Sunscreen`, `Mask`), use time (`AM`, `PM`, `Both`), zero or more actives (`Retinol`, `Niacinamide`, `Alpha arbutin`, `Centella`, `AHA`), and optional opened/expiry dates.
  - Acceptance: Each product receives a unique integer ID in `1..2147482999`; deleting prompts for confirmation and cancels any expiry alarm for that ID.
  - Status: `Implemented`
- **FR-002** — The app shall support searching and sorting products on the shelf.
  - Acceptance: Text search filters products case-insensitively by name with a clear button.
  - Acceptance: Sort chips reorder the list by `Newest`, `Name A-Z`, `Type`, or `Expiry soonest` (products without an expiry date sort last).
  - Status: `Implemented`
- **FR-003** — The app shall show a dismissible first-run tip card on Today and Shelf.
  - Acceptance: Dismissing either card persists its flag in Hive (`am_pm_hint_today_dismissed`, `am_pm_hint_shelf_dismissed`) so it does not reappear.
  - Acceptance: The Add/Edit sheet displays an inline actives helper line (`Tick every active listed on the label.`).
  - Status: `Implemented`
- **FR-004** — The app shall compute expiry dates automatically from opened date and period-after-opening (PAO).
  - Acceptance: Selecting a PAO duration (`3M`, `6M`, `12M`, `18M`, `24M`, `36M`) in the Add/Edit product sheet with an opened date calculates `expiryDate` via `addMonthsClamped` (clamping to month end, e.g. `31 Jan + 1M = 28/29 Feb`), displays helper text (`Expiry set from opened date + <N>M. You can change it.`), disables chips with `"Set the opened date first"` when no opened date is set, clears only the helper text when re-tapping the selected chip, and enforces `isReminderValid` so impossible reminders are rejected with the existing toast.
  - Acceptance: Users can still override or clear the computed expiry date.
  - Note: Shipped minimal UI-only PAO helper in `1.8.0` (the chosen PAO chip is not stored on `SkinCareProduct` and is not remembered when the sheet reopens). Stored PAO, per-product warning thresholds, and a separate hard expiry date remain unimplemented.
  - Status: `Partly` (`AMPM-008`)

### Expiry Tracking & Reminders

- **FR-005** — The app shall highlight expiring and expired products on the shelf.
  - Acceptance: Products with `expiryDate` before today display an `Expired` chip; products expiring within `0..30` calendar days display an `Expires soon` chip.
  - Acceptance: Clearing `expiryDate` automatically clears `expiryReminder`.
  - Status: `Implemented`
- **FR-006** — The app shall schedule a local notification at `09:00` local time for valid product expiry reminders.
  - Acceptance: Lead times are `1 week before` (7 days), `2 weeks before` (14 days), or `1 month before` (30 days); reminders whose `09:00` fire time is not strictly in the future are rejected with a toast and not scheduled.
  - Acceptance: Saving a product with an expiry reminder requests `POST_NOTIFICATIONS` if not already granted and warns if denied.
  - Status: `Implemented`

### Routine Generation & Warnings

- **FR-007** — The app shall generate a deterministic Monday–Sunday AM/PM routine plan from the current shelf and `RoutineConfig`.
  - Acceptance: Excludes products expired before today, enforces AM/PM layering order, keeps sunscreen AM-only, moves Retinol/AHA to PM Treatment slots, never schedules Retinol and AHA on the same night, spreads strong nights via `((k * 7) ~/ S) + 1`, rotates multiple strong actives by `id`, and places non-strong masks on rest nights.
  - Acceptance: Plans are computed in memory on demand whenever the shelf, `RoutineConfig`, or local calendar day changes (see [ROUTINE_RULES.md](ROUTINE_RULES.md)).
  - Status: `Implemented`
- **FR-008** — The app shall emit non-fatal shelf and scheduling warnings on the Routine tab.
  - Acceptance: Emits warnings for expired products, Retinol+AHA in one product, strong active moved to PM, multiple sunscreens, multiple cleansers, and missing sunscreen/cleanser/moisturizer.
  - Acceptance: Displays all active warnings in a card at the top of the Routine tab when the shelf is non-empty.
  - Status: `Implemented`
- **FR-009** — The app shall support additional active ingredients.
  - Acceptance: Track azelaic acid, vitamin C, BHA, benzoyl peroxide, and tranexamic acid with pair rules.
  - Status: `Planned` (`AMPM-009`)

### Routine Tab

- **FR-010** — The app shall display the generated 7-day plan in a weekday-selectable Routine tab.
  - Acceptance: Shows a Monday–Sunday selector defaulting to today with a dot marker on today's chip.
  - Acceptance: Shows ordered Morning and Night cards with product name, type label, and night badge (`Retinol night`, `AHA night`, `Mask night`, or `Rest night`), or an empty-shelf prompt when no products exist.
  - Status: `Implemented`

### Today Checklist & Streak

- **FR-011** — The app shall provide a Today checklist for the current calendar day's Morning and Night steps.
  - Acceptance: Tapping a step toggles its checked state, updates per-card progress (`checked/total`), marks the day `done` when every non-empty section is fully checked, and persists to `am_pm_daily_logs`.
  - Acceptance: Refreshes automatically at local midnight, on app resume, and when returning to the Today tab.
  - Status: `Implemented`
- **FR-012** — The app shall calculate and display the user's consecutive-day streak.
  - Acceptance: Counts consecutive `done` days ending today (or yesterday if today is unfinished) while treating `pausedDates` as neutral skipped days that neither increment nor break the streak.
  - Acceptance: Displays `Streak: N day(s)` at the top of Today.
  - Status: `Implemented`

### History

- **FR-013** — The app shall provide a History calendar screen reachable from the Today header.
  - Acceptance: Displays `Current streak`, `Best streak`, monthly completion count (`X of Y days done`), and a Monday-first month grid with previous/next month navigation (future months disabled).
  - Acceptance: Renders each day using a distinct shape and color (`Done`, `Partial`, `Missed`, `Paused`, `Empty`), outlines today, disables future day taps, and shows a legend and empty state when no history exists.
  - Status: `Implemented`
- **FR-014** — The app shall show a read-only day detail bottom sheet when tapping a past or current day on History.
  - Acceptance: Displays the date, status badge, Morning and Night check counts, and checked step details without allowing edits from History.
  - Acceptance: Does not open for future dates.
  - Status: `Implemented`

### Routine Reminders & Pause

- **FR-015** — The app shall schedule weekly Morning and Night routine notifications containing that weekday's routine summary.
  - Acceptance: Users can enable/disable Morning (default `07:30`) and Night (default `21:30`) independently and pick custom times; enabling requests `POST_NOTIFICATIONS`.
  - Acceptance: Each weekday/slot with steps schedules a notification on channel `am_pm_reminders` using fixed IDs `2147483002..2147483015` (never canceling expiry IDs), formatted as `Morning routine` or `Night routine: <pmLabel>` with steps joined by ` > `.
  - Status: `Implemented`
- **FR-016** — The app shall allow pausing routine reminders for 1, 3, 7, or 14 days without breaking streaks.
  - Acceptance: Pausing records `pausedUntil` and adds each paused day to `pausedDates`, delays next alarms until on/after `pausedUntil` while keeping weekly repetition active, and displays a `Resume` action.
  - Acceptance: Resuming clears `pausedUntil`, drops today/future keys from `pausedDates` while retaining past paused days, and reschedules normally.
  - Status: `Implemented`

### Settings (Theme & Routine Frequency)

- **FR-017** — The app shall allow selecting and persisting the app theme (`System`, `Light`, `Dark`).
  - Acceptance: Defaults to `System`, persists under `am_pm_theme_mode`, applies immediately across the app, and syncs to the home screen widget.
  - Acceptance: Settings also displays a Samsung battery guidance card with an `Open app settings` button.
  - Status: `Implemented`
- **FR-018** — The app shall allow configuring weekly Retinol, AHA, and Mask nights in Settings.
  - Acceptance: Enforces limits from `RoutineConfig`: Retinol `0..3` (default `2`), AHA `0..3` (default `1`), Mask `0..(7 - retinol - AHA)` (default `1`), auto-clamping Mask when strong nights increase, and provides a `Reset to defaults` button.
  - Acceptance: Displays a one-line live plan preview from `routinePlanProvider` and a non-blocking irritation note when Retinol or AHA equals `3`.
  - Status: `Implemented`

### Backup & Restore

- **FR-019** — The app shall export all user data to an offline JSON backup via the Android share sheet.
  - Acceptance: Writes `am_pm_backup_YYYY-MM-DD.json` (`schemaVersion: 1`) containing products, daily logs, reminder settings, paused dates, theme mode, routine config, single-day overrides, and optional irritation mode window to app cache and opens the system share sheet.
  - Acceptance: Records `am_pm_last_backup_at` only when the share sheet reports success.
  - Status: `Implemented`
- **FR-020** — The app shall validate and atomically restore a selected JSON backup file.
  - Acceptance: Opens the system file picker (no storage permissions), validates the entire file in memory before writing, rejects malformed/wrong-app/newer-schema/invalid-key files without modifying data, and asks for confirmation with a summary before replacing.
  - Acceptance: Snapshots existing Hive keys before writing and rolls back on any write error without touching notifications or the widget; on success, reschedules alarms, refreshes the widget, and requests notification permission if reminders are enabled.
  - Status: `Implemented`

### Home Screen Widget

- **FR-021** — The app shall provide a resizable Android home screen widget (minimum 2×1) displaying the current routine slot.
  - Acceptance: Shows Morning before `15:00` local time and Night from `15:00`, with step count, up to 3 step names (hidden in compact height `< 80dp`), light/dark styling, and `"Add products in the app"` when the slot has no steps.
  - Acceptance: Tapping the widget body opens the Today tab on warm and cold starts.
  - Status: `Implemented`
- **FR-022** — The widget shall support one-tap **Done** completion both when the app is open and when closed.
  - Acceptance: Marks every step in the displayed slot complete in `am_pm_daily_logs` (via live `MethodChannel` or headless background `FlutterEngine`), re-reads Hive before writing, updates the widget to `<Slot> · Done` with streak text, and does not reschedule notifications.
  - Status: `Implemented`

### Notification Tap Routing

- **FR-023** — Tapping a notification shall navigate to the relevant tab on both warm and cold starts.
  - Acceptance: `routine:morning` and `routine:night` open tab `0` (Today); `product:expiry` opens tab `2` (Shelf).
  - Acceptance: Warm-start taps pop any pushed secondary route (such as Settings or History) back to the main navigation shell.
  - Status: `Implemented`
- **FR-024** — Morning and Night routine reminder notifications shall provide **Done** and **Snooze 15 min** action buttons that run without opening the app UI.
  - Acceptance: **Done** marks that slot complete for today using the shared `markSlotDone` logic (re-reading Hive before writing), refreshes the home screen widget immediately (including when the app process is killed), dismisses the notification, cancels any pending snooze for that slot, preserves next week's recurring alarm, and leaves the notification visible if the write fails.
  - Acceptance: **Snooze 15 min** dismisses the current notification and schedules a one-shot exact alarm 15 minutes later (ID `2147483100` morning / `2147483101` night) with the same message and actions; snoozing again replaces the pending snooze; snoozing is skipped when paused or already done; marking the slot done in the app or widget, or pausing/disabling reminders, cancels any pending snooze for that slot. Expiry notifications have no action buttons.
  - Status: `Implemented`

### Single-Day Routine Overrides

- **FR-025** — The app shall allow overriding today's Morning or Night routine for one day only without editing the weekly schedule.
  - Acceptance: For an unfinished slot on Today, users can **Skip tonight's/today's active** (when a removable strong active or mask is present), **Skip this routine**, or **Swap tonight** (Night-only: `Rest night`, `Retinol night`, `AHA night`, or `Mask night`, offered only when supported by non-expired shelf products, keeping Retinol and AHA separate and all layering rules enforced).
  - Acceptance: Applying an override shows a neutral banner with an **Undo** action that restores the planned routine; skipping a slot never breaks streaks, displays `"Skipped by you"` in History, suppresses today's reminder (and cancels pending snoozes) while preserving next week's recurring alarm, and restores today's alarm on Undo if the time has not passed.
  - Acceptance: Overrides sync to the home screen widget (`"Skipped today"` with **Done** hidden when skipped; swapped night label and steps when swapped), are pruned after 60 days, and round-trip in optional `schemaVersion: 1` backup JSON (`dayOverrides`).
  - Status: `Implemented`

### Irritation Mode & Gentle Restart

- **FR-026** — The app shall allow temporarily pausing strong actives for Irritation Mode with an optional 7-day gentle restart.
  - Acceptance: Users can start Irritation Mode from Today (`"Skin feels irritated"`) or Settings (`"Skin feels irritated"`) via a sheet with severity suggestions (`Mild` 3d, `Moderate` 7d, `Strong` 14d), direct day selection (`3`, `5`, `7`, `10`, `14`), `"Gentle restart afterwards"` toggle (default ON), and neutral disclaimer; no medical claims are made.
  - Acceptance: While active (`startDate..endDate`), effective routines remove Retinol and AHA steps (including non-sunscreen strong-active masks/treatments) while keeping gentle steps in layering order, keeping AM Sunscreen, showing Night as `"Recovery night"`, dropping any pre-existing strong swap on today, and omitting strong swaps from Swap tonight.
  - Acceptance: When gentle restart is ON (`endDate + 1 .. endDate + 7`), only the first planned Retinol night and first planned AHA night are kept; extra strong nights in that week are capped to `"Rest night"` while the Routine tab preserves the untouched weekly plan alongside status banners and capped-day notes.
  - Acceptance: Ending early (`End early` / `Turn off`) restores planned routines and weekly reminders immediately; bounded mode one-shots (`2147483200..2147483273`, `<= 34` UI / `<= 48` max alarms) keep weekly alarms on planned text; persists in `am_pm_irritation_mode`, appears in History day details (`"Irritation mode"` / `"Easing back in"`), syncs to the home screen widget, and round-trips optionally in `schemaVersion: 1` backups.
  - Status: `Implemented`

### History CSV Export & System Notification Shortcut

- **FR-027** — The app shall allow exporting daily routine history as a plain UTF-8 CSV file (`AMPM-068`).
  - Acceptance: Pure-Dart `HistoryCsvFormatter` generates UTF-8 CSV (no BOM, consistent `\n` line endings, RFC 4180 quoting only if needed) with header `date,morning,night,status` and one row per calendar day (ISO `yyyy-MM-dd`) from the first logged day to today, where `morning` and `night` are `done`, `skipped`, or `missing`, and `status` matches `HistoryCalendarBuilder` (`done`, `partial`, `missed`, `paused`, `empty`), with no product names, notes, or personal data.
  - Acceptance: Reachable via **Export history as CSV** in the Settings Backup card and the History screen overflow menu; writes `am_pm_history_YYYY-MM-DD.csv` to app cache and opens the Android share sheet, shows `"No history to export yet."` toast without writing/sharing when no logs exist, and shows the save-error toast on error.
  - Status: `Implemented`
- **FR-028** — The app shall provide a Settings shortcut to Android's notification sound and vibration settings for the routine reminders channel (`AMPM-070`).
  - Acceptance: Tapping **Notification sound and vibration** in Settings creates channel `am_pm_reminders` only if missing (without altering existing channel settings), opens `ACTION_CHANNEL_NOTIFICATION_SETTINGS` for `am_pm_reminders`, falls back to `ACTION_APP_NOTIFICATION_SETTINGS` (and legacy app notification settings on API 24–25) and then `openAppSettings()`, requires zero new permissions, and shows a short toast if opening fails.
  - Status: `Implemented`

### Streak Milestone Labels & Weekly Plan Text Share

- **FR-029** — The app shall display a calm milestone label on Today when the current streak reaches 7, 30, or 100 days (`AMPM-063`).
  - Acceptance: Pure `StreakCalculator.milestoneFor(int streak)` returns `null` below `7` (including `0` and negatives), `7` for `7..29`, `30` for `30..99`, and `100` for `100+`.
  - Acceptance: Today's streak card displays `"<N>-day streak"` and `"Nice and steady."` for the highest reached milestone without sound, confetti, notifications, storage, streak-loss messages, or display on excused (paused/skipped) days or streaks below `7`, wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-030** — The app shall allow sharing the planned Monday–Sunday routine as plain text from the Routine tab (`AMPM-069`).
  - Acceptance: Tapping the Routine tab app bar share icon formats the planned weekly `RoutinePlan` (ignoring today's overrides and Irritation Mode) via pure `formatWeeklyPlan` (`AM/PM weekly plan`, Monday first, Morning and Night with night label and `" > "`-separated product names, plus any warnings under `Notes`) and opens the Android share sheet (`share_plus`).
  - Acceptance: Shows `"Add products first."` without opening the share sheet when the shelf is empty, and shows the existing error toast if sharing fails.
  - Status: `Implemented`

### Future-Date Preview, Actives Overview & About

- **FR-031** — The app shall allow previewing the routine for a chosen date up to 60 days ahead without changing the live schedule (`AMPM-076`).
  - Acceptance: Routine tab includes a **Preview a date** calendar action opening a date picker bounded to `today..today+60 days`; picking a date shows a read-only preview (`RoutineEngine.generate(today: previewDate)`) with banner `"Preview for <date> - not your live schedule"` and a **Back to live plan** action, and leaving the Routine tab or pressing back returns to the live plan without saving or touching reminders, widgets, or storage.
  - Acceptance: Preview lists products expiring on or before the chosen date (`"<Name> expires before this date"` / `"expires on this date"`), applies `IrritationModeResolver` with `"Irritation mode applies on this date"` when active or in the gentle-restart window, applies today's `dayOverrides` only on today (matching Today's effective routine), and ignores today's overrides on other dates.
  - Status: `Implemented`
- **FR-032** — The app shall display a collapsible **Actives overview** summary on the Shelf screen (`AMPM-058`).
  - Acceptance: Collapsed by default at the top of Shelf and hidden when the shelf is empty; shows counts for every `ActiveIngredient` across non-expired products plus the excluded expired count, neutral duplicate notices when 2 or more non-expired products share an active (`"<N> products contain <active>"`), and a weekly exposure line counted directly from the active weekly `RoutinePlan` (retinol nights, AHA nights, mask nights, sunscreen mornings), wrapping cleanly at `2.0×` text scale with no advice to discard products, brand recommendations, or medical claims.
  - Status: `Implemented`
- **FR-033** — The app shall provide an **About** screen in Settings with version, What's New, and privacy summary (`AMPM-073`).
  - Acceptance: Tapping **About** in Settings opens `AboutView` displaying `AM/PM`, the shared `kAppVersion` constant matching `pubspec.yaml`, `"What's new"` bullets from `whats_new.dart`, a short offline privacy and permissions summary (`POST_NOTIFICATIONS`, `USE_EXACT_ALARM`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`), and `"This app is not medical advice."`, wrapping cleanly at `2.0×` text scale. (The in-app diagnostic log viewer stays in Backlog as `AMPM-085`.)
  - Status: `Implemented`

### Experience Level Presets & Retinol Buffering

- **FR-034** — The app shall provide derived experience level presets in Settings > Routine (`AMPM-037`).
  - Acceptance: Displays three selectable choice chips above the weekly steppers — `Beginner` (`1/1/1`), `Intermediate` (`2/1/1`, default), and `Advanced` (`3/2/1`) — sourced from a single constant map `kExperienceLevelPresets` next to `RoutineConfig`, with every preset satisfying `RoutineConfig.isValid` and engine limits.
  - Acceptance: Experience level is derived via pure `experienceLevelFor(RoutineConfig)` (never stored in Hive or backups); deviating from any preset shows a non-selectable `"Custom"` chip, tapping **Reset to defaults** selects `Intermediate`, users can adjust steppers afterwards, and Settings displays `"Presets are app conventions to start from, not medical advice."` under the chips while keeping the existing max-frequency note and wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-035** — The app shall provide an optional **Buffer retinol with moisturizer** toggle in Settings > Routine (`AMPM-040`).
  - Acceptance: Persists optional boolean `bufferRetinol` (default `false`, reset to `false` by **Reset to defaults**) in `am_pm_routine_config` and optional backup `data.routineConfig` (`schemaVersion: 1`; missing means `false`; non-boolean rejects the whole import).
  - Acceptance: Settings shows switch `"Buffer retinol with moisturizer"` with subtitle `"On retinol nights, moisturizer goes on before the retinol. A common technique; optional."` wrapping cleanly at `2.0×` text scale.
  - Acceptance: Implemented as pure `applyRetinolBuffer` inside one shared wrapper (`RoutinePlanner`) routing every production call to `RoutineEngine.generate` / `RoutineEngine.buildPmSteps` without changing `RoutineEngine` internals: when ON, on nights whose Treatment step is a Retinol product and a moisturizer is on the shelf, Moisturizer moves directly before Retinol carrying `"buffer"` in its detail text (`Moisturizer (buffer)`), never adding a second moisturizer and keeping multiple moisturizers in `id` order; AHA, Mask, Rest nights, Morning, missing-moisturizer shelves, and active Irritation Mode are unchanged; Today, Routine, swaps, date preview, widget, reminders, and weekly share text all reflect the same order.
  - Status: `Implemented`

### Product Step Notes

- **FR-036** — The app shall allow an optional short per-product note shown on Routine and Today step rows (`AMPM-039`).
  - Acceptance: `SkinCareProduct` stores an optional `note` string (max `80` characters, trimmed, empty means none/omitted in JSON; missing means none for existing data), edited via a `"Note (optional)"` field with a character counter and enforced 80-character cap in the Add/Edit product sheet.
  - Acceptance: Non-empty notes display as a small secondary line under the product name on Routine and Today step rows (wrapping without overflow in light and dark mode at `2.0×` text scale), without altering step order, counts, home screen widget text, or notification text.
  - Acceptance: Optional `"note"` string round-trips in `schemaVersion: 1` backup JSON (missing imports as none; present non-string or length `> 80` rejects the whole import).
  - Status: `Implemented`

### Skip Reason Tags, Product Rating & Minimal Mode

- **FR-037** — The app shall allow an optional fixed skip reason tag on skipped daily log slots (`AMPM-050`).
  - Acceptance: Fixed constant list `kSkipReasons` (`Tired`, `Irritated skin`, `Travelling`, `Out of product`, `Forgot`, `Other`; no free text). Stored as optional `skipReason` on `DailyLogRecord` in `am_pm_daily_logs` (missing = none; unknown stored value reads as `Other` without crashing); valid only on a skipped slot and cleared when the skip is cleared/undone. Skipping without a reason remains one tap.
  - Acceptance: After skipping on Today, optional `"Reason (optional)"` chips appear with a dismiss action (dismissing keeps the skip). History day detail shows `"Reason: <tag>"` as a small secondary line, and History displays a neutral monthly count (`"Skips this month: <N> - <Tag> <C>, ..."` using local calendar boundaries, no red/warnings, streak rules unchanged).
  - Acceptance: Optional `"skipReason"` string round-trips in `schemaVersion: 1` backup `data.dailyLogs` (must be in `kSkipReasons` or the entire import is rejected; old backups import as none; rollback restores original logs). Chips and History summary wrap cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-038** — The app shall allow an optional 1–5 rating per product (`AMPM-055`).
  - Acceptance: `SkinCareProduct` stores an optional `rating` integer in `1..5` (`null` = unrated; omitted in JSON when null; missing or out-of-range on local read defaults to `null`). Editable via a `"Rating (optional)"` 5-star control with `"Clear"` in `AddProductBottomSheet` and shown as `<N>/5` on the Shelf card. Does not add a second notes field (the existing 80-char `note` from `FR-036` remains as is) and does not alter routine order, widget text, or notification text.
  - Acceptance: Optional `"rating"` integer (`1..5`) round-trips in `schemaVersion: 1` backup `data.products` (old backups import unrated; present non-int or out-of-range value rejects the entire import; rollback restores original products). Rating control wraps cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-039** — The app shall provide a Settings switch for Minimal mode on Today (`AMPM-049`).
  - Acceptance: Settings > Routine includes a `"Minimal mode"` switch (default off, persisted under Hive bool key `am_pm_minimal_mode`, corrupt non-bool preserved under `am_pm_corrupt_minimal_mode_<ts>` and reads `false`, excluded from `schemaVersion: 1` backups as a UI-only preference, reset to off by **Reset to defaults**).
  - Acceptance: When enabled, Today shows only the current routine slot (`Morning` before `15:00`, `Night` from `15:00`) with a large full-width **Done** button and hides the Hint card, streak/milestone banner, Irritation button/banner, non-current slot, recovery note, daily skin check-in card, and step secondary note/detail lines without changing any data or reminder behavior, wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`

### Step Timers, Testing Flag & Daily Skin Check-in

- **FR-040** — The app shall support optional per-product wait times with an in-app step timer on Today (`AMPM-051`).
  - Acceptance: `SkinCareProduct` stores an optional `waitMinutes` integer in `0..10` (`0` = none, omitted in JSON; missing/out-of-range/non-int reads as `0` locally; existing 80-char `note` is never parsed). Editable via a `"Wait time (optional)"` `0..10` stepper in `AddProductBottomSheet`.
  - Acceptance: On Today, steps with `waitMinutes > 0` show a `"Start timer"` button and `<N> min` label. Starting runs a single in-memory countdown (`mm:ss` with `"Cancel"` button; starting another replaces the first without firing the first's vibration), vibrates once on finish via the existing `VIBRATE` permission (`AmPmWidgetBridgePlugin.vibrateOnce` / `HapticFeedback.vibrate` fallback), and stops when the app closes (no notifications, no alarms, no new permissions, no background work). Routine order, widget text, and reminder text remain unchanged.
  - Acceptance: Optional `"waitMinutes"` integer (`0..10`) round-trips in `schemaVersion: 1` backup `data.products` (old backups import `0`; present non-int or out-of-range rejects the entire import; rollback restores original products). Wait field and timer row wrap cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-041** — The app shall allow marking a product as currently being tested (`AMPM-056`).
  - Acceptance: `SkinCareProduct` stores an optional boolean `testing` (default `false`, omitted in JSON when `false`; missing/non-bool reads as `false` locally). Toggled via `"Trying this product"` in `AddProductBottomSheet` and displayed as a small `"Testing"` chip on the Shelf card.
  - Acceptance: Display-only; does not alter routine generation, ordering, warnings, widget text, or reminders.
  - Acceptance: Optional `"testing"` boolean round-trips in `schemaVersion: 1` backup `data.products` (old backups import `false`; present non-bool rejects the entire import; rollback restores original products). Switch and chip wrap cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-042** — The app shall allow an optional daily skin check-in with fixed descriptive tags (`AMPM-062`).
  - Acceptance: Fixed constant list `kSkinCheckInTags` (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`; multi-select plus none; no scores, no advice, no charts). Stored as optional `skinCheckIn` array on `DailyLogRecord` in `am_pm_daily_logs` (omitted when empty; missing = none; unknown/invalid stored tags ignored on local read). Preserved across step toggles, recomputes, skip reasons, and widget **Done** writes.
  - Acceptance: Today shows an optional `"How is your skin today?"` chip row with `"Clear"` when any tag is selected; skippable, no streak or reminder effect, hidden in Minimal mode. History opens when check-ins exist (without changing streak or completion counts) and shows `"Skin check-in: <tags>"` as a secondary line in day detail.
  - Acceptance: Optional `"skinCheckIn"` array of strings from `kSkinCheckInTags` round-trips in `schemaVersion: 1` backup `data.dailyLogs` (old backups import none; wrong type or unknown tag rejects the entire import; rollback restores original logs). Chips and History line wrap cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`

### Product Status, Purchase Metadata & Avoid List

- **FR-043** — The app shall support an optional display-only lifecycle status on products with Shelf filter chips (`AMPM-053`).
  - Acceptance: `SkinCareProduct` stores optional `status` (`ProductStatus`: `Active`, `Finished`, `Paused`; default `Active`, omitted in JSON; missing/unknown local read = `Active`). Editable via status chips in `AddProductBottomSheet`; Shelf shows filter chips (`All`, `Active`, `Finished`, `Paused`) and status tags on non-Active cards without changing routine generation, widget text, or reminders.
  - Acceptance: Optional `"status"` round-trips in `schemaVersion: 1` backup `data.products` (old backups import `Active`; unknown values reject the import) and wraps cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-044** — The app shall support optional purchase price, purchase date, and a Settings currency label (`AMPM-054`).
  - Acceptance: `SkinCareProduct` stores optional `priceCents` (`int? >= 0`) and date-only `purchasedOn` (`yyyy-MM-dd`), both omitted when null, editable in `AddProductBottomSheet`, and displayed secondary on Shelf cards using `CurrencyLabelNotifier` (`am_pm_currency_label`, default `RM`, max 10 chars, excluded from backups).
  - Acceptance: Optional `"priceCents"` and `"purchasedOn"` round-trip in `schemaVersion: 1` backup `data.products` (old backups import `null`; invalid values reject the import) and wrap cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-045** — The app shall provide a user-defined Settings > Ingredients to avoid list with informational matching in the product form (`AMPM-059`).
  - Acceptance: `AvoidListView` and `AvoidListNotifier` (`am_pm_avoid_list`) manage up to `20` unique (case-insensitive) entries of up to `40` characters with **Clear avoid list** confirmation and corrupt payload preservation. `AddProductBottomSheet` displays a neutral informational match note when an entry matches the product name or note (case-insensitive substring) without blocking saves or altering routines.
  - Acceptance: Optional `"avoidList"` round-trips in `schemaVersion: 1` backups with atomic 8-key restore (old backups import empty; invalid payloads reject the import) and wraps cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`

### Active Concentration, Monthly Report & Ingredient Guide

- **FR-046** — The app shall support an optional display-only active concentration field on products (`AMPM-061`).
  - Acceptance: `SkinCareProduct` stores optional `concentration` (`<= 20` chars after trim, omitted when empty; invalid/over-length local read = `null`), editable in `AddProductBottomSheet` and shown secondary on Shelf cards without altering routine order, warnings, widget text, or reminders. Optional `"concentration"` round-trips in `schemaVersion: 1` backups (old backups import `null`; invalid values reject the import) and wraps cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-047** — The app shall provide a collapsible Monthly adherence report on History (`AMPM-064`).
  - Acceptance: Pure-Dart `MonthlyReportBuilder` computes Morning vs. Night logged days, Mon–Sun `done/tracked` breakdown, most/least used shelf products, and upcoming expiries within `0..30` days from existing daily logs and shelf products, rendered in a collapsible card on `HistoryView` wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-048** — The app shall provide a searchable offline Ingredient guide screen with personal notes (`AMPM-041`).
  - Acceptance: Settings > **Ingredient guide** (`IngredientGuideView`) displays verified rules grounded in `docs/ROUTINE_RULES.md` for Retinol, AHA, Niacinamide, Alpha arbutin, Centella, Sunscreen, and Masks with a non-medical notice, case-insensitive search across rules and user notes, and per-entry personal notes (`IngredientNotesNotifier`, `am_pm_ingredient_notes`, max `200` chars, corrupt preservation, rollback), wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`

## 4. Non-Functional Requirements

- **NFR-001 (Offline-only):** The release app shall operate with zero network calls and no remote dependencies. — `Implemented` (no network client code in `lib/`; no `INTERNET` permission in release APK).
- **NFR-002 (Minimal permissions):** The app manifest shall declare only permissions required for local notifications and reboot persistence (`POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `USE_EXACT_ALARM`). — `Implemented` (verified in `AndroidManifest.xml` and release APK badging; AndroidX/plugin build merge adds `VIBRATE` and `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`).
- **NFR-003 (Local storage safety):** Storage writes shall surface failures to the caller, preserve consistent in-memory state, notify the user with `"Could not save changes. Please try again."`, and preserve corrupt startup payloads under `am_pm_corrupt_<name>_<timestamp>`. — `Implemented`.
- **NFR-004 (Reminder resilience):** Routine and expiry reminders shall survive device reboot via `ScheduledNotificationBootReceiver` and automatically resume weekly after a reminder pause ends without opening the app. — `Implemented`.
- **NFR-005 (Atomic restore):** Backup restore shall either persist all restored Hive keys or roll back to the pre-restore snapshot. — `Implemented`.
- **NFR-006 (Color-blind-safe status cues):** History calendar day statuses (`Done`, `Partial`, `Missed`, `Paused`, `Empty`) shall be distinguishable by both shape and color. — `Implemented`.
- **NFR-007 (Accessibility text scaling):** App text shall respect Android system font scale settings. — `Implemented` (`lib/app/am_pm_app.dart` removes the `textScaler` clamp, `lib/cores/utils/sizer.dart` avoids double-scaling `sp`, icon-only controls expose tooltips/semantics with `>= 48dp` targets, and layouts render without overflow or clipping up to `2.0×`).
- **NFR-008 (Supported Android versions):** The app shall support Android `minSdk 24` (Android 7.0) through `targetSdk 36` (`compileSdk 36`, Android 16). — `Implemented` (resolved from Flutter Gradle plugin and verified via `aapt2 dump badging` on `1.4.1+10`).
- **NFR-009 (Release build configuration):** Release APKs shall enable R8 code shrinking and resource shrinking (`minifyEnabled true`, `shrinkResources true`) with keep rules for `flutter_local_notifications` and fail fast if `android/key.properties` or any required signing key is missing. — `Implemented` (validated at release task start in `android/app/build.gradle`; debug builds unaffected).

## 5. Assumptions & Constraints

- **Single local user:** One user profile per installation; no multi-user separation.
- **Device clock & time zone:** Routine midnight cutoffs, streaks, and alarms use the local device clock and the time zone resolved at startup by `FlutterTimezone.getLocalTimezone()` (fallback: `Asia/Kuala_Lumpur`).
- **Exact alarms:** `USE_EXACT_ALARM` enables exact alarms on Android 13+; if exact alarms are unavailable, `LocalNotificationService` falls back to `AndroidScheduleMode.inexactAllowWhileIdle`.
- **OEM battery optimization:** Aggressive OEM battery managers (such as Samsung One UI) can delay or drop alarms unless the app's battery usage is set to **Unrestricted**.
- **Sideload signing:** Release builds are sideloaded directly and signed with a single personal keystore stored outside the repository so upgrades preserve Hive data.

## 6. Screens

Captured on Android emulator (`emulator-5554`, `1.4.1+10`) with generic sample products in light and dark themes:

| Screen | Light | Dark | What it shows |
|---|---|---|---|
| **Today** | [today-light.png](screenshots/today-light.png) | [today-dark.png](screenshots/today-dark.png) | Current date, streak banner, Morning and Night checklists with `done/total` counters, and History/Settings header buttons. |
| **History** | [history-light.png](screenshots/history-light.png) | [history-dark.png](screenshots/history-dark.png) | Current and best streak stats, monthly completion count, Monday-first month grid with Done/Partial/Missed/Paused glyphs, and legend. |
| **Routine** | [routine-light.png](screenshots/routine-light.png) | [routine-dark.png](screenshots/routine-dark.png) | Mon–Sun weekday bar with today dot, Morning and Night ordered step cards, and night label badge. |
| **Shelf** | [shelf-light.png](screenshots/shelf-light.png) | [shelf-dark.png](screenshots/shelf-dark.png) | Search bar, sort chips, product cards with type/use-time/active/expiry badges, and `+` add button. |
| **Settings** | [settings-light.png](screenshots/settings-light.png) | [settings-dark.png](screenshots/settings-dark.png) | Routine frequency steppers with live preview, `Reset to defaults`, `System`/`Light`/`Dark` theme selector, and Backup export/restore controls. |
| **Home Widget** | [widget-light.png](screenshots/widget-light.png) | [widget-dark.png](screenshots/widget-dark.png) | Android home screen widget showing active slot (Morning/Night), step count, first 3 steps, and one-tap **Done** button. |

## 7. Traceability Matrix

Note: Automated coverage consists of domain/data unit tests plus `text_scaling_overflow_test.dart` widget checks at `2.0×` scaling; broader UI integration tests remain tracked in `AMPM-012`.

| Requirement | Code (main file) | Test (file) | Status |
|---|---|---|---|
| `FR-001` | `lib/features/track_product/presentation/notifiers/skin_product_notifier.dart` | `test/cores/utils/safe_storage_test.dart`, `test/features/backup/domain/backup_codec_test.dart` | `Implemented` |
| `FR-002` | `lib/features/track_product/presentation/ui/views/track_product_view.dart` | none | `Implemented` |
| `FR-003` | `lib/features/daily_log/presentation/daily_log_view.dart` | none | `Implemented` |
| `FR-004` | `lib/features/track_product/domain/pao_date.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart` | `test/features/track_product/domain/pao_date_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Partly` (`AMPM-008`: UI helper shipped; stored PAO & thresholds remain) |
| `FR-005` | `lib/features/track_product/presentation/ui/views/track_product_view.dart` | none | `Implemented` |
| `FR-006` | `lib/cores/utils/notification_service.dart` | `test/cores/utils/notification_service_test.dart` | `Implemented` |
| `FR-007` | `lib/features/routine/domain/routine_engine.dart` | `test/features/routine/domain/routine_engine_test.dart` | `Implemented` |
| `FR-008` | `lib/features/routine/presentation/views/routine_view.dart` | `test/features/routine/domain/routine_engine_test.dart` | `Implemented` |
| `FR-009` | — | none | `Planned` (`AMPM-009`) |
| `FR-010` | `lib/features/routine/presentation/views/routine_view.dart` | none | `Implemented` |
| `FR-011` | `lib/features/daily_log/presentation/daily_log_view.dart` | `test/cores/utils/safe_storage_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-012` | `lib/features/daily_log/domain/streak_calculator.dart` | `test/features/daily_log/domain/streak_calculator_test.dart` | `Implemented` |
| `FR-013` | `lib/features/daily_log/presentation/history_view.dart` | `test/features/daily_log/domain/history_calendar_test.dart`, `test/features/daily_log/domain/streak_calculator_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-014` | `lib/features/daily_log/presentation/history_view.dart` | `test/features/daily_log/domain/history_calendar_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-015` | `lib/features/reminders/data/routine_reminder_service.dart` | `test/features/reminders/domain/reminder_message_builder_test.dart` | `Implemented` |
| `FR-016` | `lib/features/reminders/presentation/notifiers/reminder_settings_notifier.dart` | `test/features/reminders/domain/reminder_message_builder_test.dart`, `test/features/daily_log/domain/streak_calculator_test.dart` | `Implemented` |
| `FR-017` | `lib/cores/constants/theme.dart` | `test/cores/utils/safe_storage_test.dart` | `Implemented` |
| `FR-018` | `lib/features/routine/presentation/notifiers/routine_config_notifier.dart` | `test/features/routine/domain/routine_config_test.dart` | `Implemented` |
| `FR-019` | `lib/features/backup/data/backup_service.dart` | `test/features/backup/domain/backup_codec_test.dart` | `Implemented` |
| `FR-020` | `lib/features/backup/data/backup_service.dart` | `test/features/backup/data/backup_service_test.dart`, `test/features/backup/domain/backup_codec_test.dart` | `Implemented` |
| `FR-021` | `android/app/src/main/kotlin/com/example/am_pm/RoutineWidgetProvider.kt` | `test/features/widget/domain/widget_summary_test.dart` | `Implemented` |
| `FR-022` | `lib/features/widget/data/home_widget_service.dart` | `test/features/widget/domain/widget_summary_test.dart` | `Implemented` |
| `FR-023` | `lib/app/am_pm_app.dart` | `test/cores/utils/notification_service_test.dart` | `Implemented` |
| `FR-024` | `lib/features/reminders/data/routine_notification_action_handler.dart` | `test/features/reminders/domain/routine_notification_actions_test.dart`, `test/features/reminders/domain/notification_action_coordinator_test.dart` | `Implemented` |
| `FR-025` | `lib/features/routine/domain/day_override.dart` | `test/features/routine/domain/day_override_test.dart` | `Implemented` |
| `FR-026` | `lib/features/routine/domain/irritation_mode.dart` | `test/features/routine/domain/irritation_mode_test.dart` | `Implemented` |
| `FR-027` | `lib/features/daily_log/domain/history_csv_formatter.dart`, `lib/features/backup/data/backup_service.dart` | `test/features/daily_log/domain/history_csv_formatter_test.dart` | `Implemented` |
| `FR-028` | `packages/am_pm_widget_bridge/android/src/main/kotlin/com/example/am_pm_widget_bridge/AmPmWidgetBridgePlugin.kt`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-029` | `lib/features/daily_log/domain/streak_calculator.dart`, `lib/features/daily_log/presentation/daily_log_view.dart` | `test/features/daily_log/domain/streak_calculator_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-030` | `lib/features/routine/domain/weekly_plan_formatter.dart`, `lib/features/routine/presentation/views/routine_view.dart` | `test/features/routine/domain/weekly_plan_formatter_test.dart` | `Implemented` |
| `FR-031` | `lib/features/routine/domain/routine_date_preview.dart`, `lib/features/routine/presentation/views/routine_view.dart` | `test/features/routine/domain/routine_date_preview_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-032` | `lib/features/track_product/domain/actives_overview.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart` | `test/features/track_product/domain/actives_overview_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-033` | `lib/features/about/about_view.dart`, `lib/features/about/whats_new.dart`, `lib/cores/constants/app_version.dart` | `test/features/about/about_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-034` | `lib/features/routine/domain/routine_models.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/routine/domain/routine_config_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-035` | `lib/features/routine/domain/routine_planner.dart`, `lib/features/routine/domain/routine_models.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/routine/domain/retinol_buffer_test.dart`, `test/features/routine/domain/routine_planner_guard_test.dart`, `test/features/routine/domain/routine_config_test.dart`, `test/features/backup/domain/backup_codec_test.dart`, `test/features/backup/data/backup_service_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-036` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/routine/presentation/views/routine_view.dart`, `lib/features/daily_log/presentation/daily_log_view.dart` | `test/features/track_product/domain/product_note_test.dart`, `test/features/backup/domain/backup_codec_test.dart`, `test/features/backup/data/backup_service_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-037` | `lib/features/daily_log/domain/daily_log_record.dart`, `lib/features/daily_log/domain/history_calendar.dart`, `lib/features/daily_log/presentation/daily_log_view.dart`, `lib/features/daily_log/presentation/history_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/daily_log/domain/skip_reason_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-038` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/track_product/domain/product_rating_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-039` | `lib/features/routine/presentation/notifiers/minimal_mode_notifier.dart`, `lib/features/reminders/presentation/views/reminders_view.dart`, `lib/features/daily_log/presentation/daily_log_view.dart` | `test/features/routine/domain/minimal_mode_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-040` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/daily_log/domain/step_timer.dart`, `lib/features/daily_log/presentation/daily_log_view.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `packages/am_pm_widget_bridge/android/src/main/kotlin/com/example/am_pm_widget_bridge/AmPmWidgetBridgePlugin.kt` | `test/features/track_product/domain/step_timer_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-041` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/track_product/domain/product_testing_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-042` | `lib/features/daily_log/domain/daily_log_record.dart`, `lib/features/daily_log/presentation/notifiers/daily_log_notifier.dart`, `lib/features/daily_log/presentation/daily_log_view.dart`, `lib/features/daily_log/presentation/history_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/daily_log/domain/skin_check_in_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-043` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/track_product/domain/product_status_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-044` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/notifiers/currency_label_notifier.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/track_product/domain/product_purchase_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-045` | `lib/features/track_product/domain/avoid_list.dart`, `lib/features/track_product/presentation/notifiers/avoid_list_notifier.dart`, `lib/features/track_product/presentation/ui/views/avoid_list_view.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/backup/data/backup_service.dart` | `test/features/track_product/domain/avoid_list_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-046` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/track_product/domain/product_concentration_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-047` | `lib/features/daily_log/domain/monthly_report.dart`, `lib/features/daily_log/presentation/history_view.dart` | `test/features/daily_log/domain/monthly_report_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-048` | `lib/features/track_product/domain/ingredient_guide.dart`, `lib/features/track_product/presentation/notifiers/ingredient_notes_notifier.dart`, `lib/features/track_product/presentation/ui/views/ingredient_guide_view.dart` | `test/features/track_product/domain/ingredient_guide_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `NFR-001` | `android/app/src/main/AndroidManifest.xml` | none | `Implemented` |
| `NFR-002` | `android/app/src/main/AndroidManifest.xml` | none | `Implemented` |
| `NFR-003` | `lib/cores/utils/session_manager.dart` | `test/cores/utils/safe_storage_test.dart` | `Implemented` |
| `NFR-004` | `lib/cores/utils/notification_service.dart` | `test/features/reminders/domain/reminder_message_builder_test.dart` | `Implemented` |
| `NFR-005` | `lib/features/backup/data/backup_service.dart` | `test/features/backup/data/backup_service_test.dart` | `Implemented` |
| `NFR-006` | `lib/features/daily_log/presentation/history_view.dart` | none | `Implemented` |
| `NFR-007` | `lib/app/am_pm_app.dart` | `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `NFR-008` | `android/app/build.gradle` | none | `Implemented` |
| `NFR-009` | `android/app/build.gradle` | none | `Implemented` |
