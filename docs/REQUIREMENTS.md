# AM/PM Requirements

- **Version:** `1.20.1` (`1.20.1+31`)
- **Last updated:** 2026-12-12

## 1. Purpose & Problem Statement

- **Target user:** Someone with several skincare products who forgets what to apply and when.
- **Problem:** Managing layering order, avoiding irritating active clashes (retinol and AHA), remembering expiry dates, and tracking daily consistency across morning and night routines is error-prone from memory.
- **Purpose:** AM/PM turns a user's product shelf into a deterministic weekly AM/PM plan, a daily checklist with streak and history tracking, local reminders, a home screen widget, and offline JSON backups.

## Product principles

- **Offline core, optional online extras:** Core shelf, routine generation, checklist, history, reminders, alarms, widgets, and backup/restore run 100% offline with zero network calls; optional online extras (online product lookup in `1.18.0`, Gemini assist in `1.19.0`, Weather & UV guidance in `1.20.0`) are strictly on-demand, HTTPS-only, privacy-scoped, and switchable off in Settings.
- **Optional advanced modules:** Extra tracking and tools stay optional so the core daily checklist stays fast and uncluttered.
- **Descriptive, never medical:** Skin observations and summaries are descriptive only, never medical diagnosis or advice; routine rules come from [ROUTINE_RULES.md](ROUTINE_RULES.md) and any new rule requires a verified source before implementation.
- **No guilt or shaming:** No punitive streak resets, guilt-based prompts, or shaming copy.
- **Gap-only shelf suggestions:** Shelf suggestions only point out routine gaps and never recommend brands or push purchases.

## 2. Scope

### In Scope

- Product shelf management (CRUD, categories, use times, actives including azelaic acid/vitamin C/BHA/benzoyl peroxide/tranexamic acid, optional step notes, optional 0–10 min wait times, optional 1–5 ratings, optional Testing flag, optional lifecycle status with Shelf filter chips, optional purchase price/date with customizable currency label, optional active concentration, stored PAO months `1..60`, local product photos and empties counter + Empty quick actions, offline product catalog autocomplete, offline INCI paste-ingredients parser, "What if I buy this?" checker & wishlist, routine gap analyzer, add-expiry-to-calendar intent, informational Ingredients to avoid list, searchable offline Ingredient guide with personal notes, opened/expiry dates, search, sort, expiry badges).
- Deterministic 7-day AM/PM routine generation with configurable weekly strong-active and mask frequency, pair-by-pair active compatibility matrix, confirm-only retinol ramp-up, routine templates, weekday pinning & step-order locks, travel mode with carry-on volume checks, owned shelf product alternatives, and body/targeted zone routines with cross-zone tracking.
- Daily Today checklist (including optional in-app step wait timers, optional Minimal mode, optional daily skin check-in tags, Tonight decision card, single-day skip/swap overrides with optional skip reason tags and Undo, and Irritation Mode with optional gentle restart), streak counter, History calendar, descriptive Check-in patterns, and local-only Skin diary with photos, zone tags, notes, and before/after slider.
- Local Morning/Night routine reminders (with pause windows, weekend times, quiet hours, 30-min follow-up nudges, sunscreen reapply, and evening streak check-in) and product expiry reminders.
- Material Design 3 Expressive light/dark/AMOLED/system theming with 5 accent palettes, reduced-motion-aware `AmPmMotion`, onboarding wizard with demo mode, diagnostic logs viewer, Android Quick Settings tile, launcher shortcuts, and Routine/Streak/Expiring soon home screen widgets.
- Offline JSON backup export and validated atomic restore, plus UTF-8 CSV history export.
- Direct shortcut from Settings to Android's system notification channel settings (`am_pm_reminders`).
- Optional online product lookup (`AMPM-019`) via Open Beauty Facts over HTTPS (`Find online` in Add/Edit product, prefills via existing offline INCI parser, review-before-save, toggleable via Settings -> **Online features**).
- Optional Gemini assist (`AMPM-018`) using the user's own Google AI Studio API key over HTTPS (`Explain ingredients` and `Scan label` in Add/Edit product; mandatory first-use consent + exact send preview with Send/Cancel, review-before-use through the offline INCI parser, non-medical disclaimer on every result, encrypted key storage excluded from backups, and independent **Gemini assist** toggle).
- Optional Weather & UV guidance (`AMPM-021`) via Open-Meteo over HTTPS for a user-chosen city (rounded ~1.1 km coordinates, zero GPS/location permissions, toggleable in Settings -> **Online features**, hidden in Minimal mode).

### Out of Scope

- Platforms other than Android (iOS, web, and desktop targets are removed; see `AMPM-023`).
- Analytics/telemetry and sending skin photos or routine logs to external AI services.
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
- **FR-004** — The app shall compute and persist expiry dates from opened date and period-after-opening (PAO).
  - Acceptance: Selecting a PAO duration (`3M`, `6M`, `12M`, `18M`, `24M`, `36M`) in the Add/Edit product sheet with an opened date calculates `expiryDate` via `addMonthsClamped` (clamping to month end, e.g. `31 Jan + 1M = 28/29 Feb`), displays helper text (`Expiry set from opened date + <N>M. You can change it.`), disables chips with `"Set the opened date first"` when no opened date is set, clears only the helper text when re-tapping the selected chip, and enforces `isReminderValid` so impossible reminders are rejected with the existing toast.
  - Acceptance: `SkinCareProduct` stores optional `paoMonths` (`1..60`, omitted in JSON when `null`, lenient local read), `effectiveExpiryDate` falls back to `addMonthsClamped(openedDate, paoMonths)` when `expiryDate` is `null`, Shelf cards display `PAO: <N>M`, `AddProductBottomSheet` recomputes expiry when `openedDate` changes while a PAO is set, and `schemaVersion: 1` backups round-trip and validate `paoMonths`.
  - Acceptance: Users can still override or clear the computed expiry date.
  - Status: `Implemented` (`AMPM-008`)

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
- **FR-009** — The app shall support additional active ingredients and pair compatibility rules.
  - Acceptance: `ActiveIngredient` supports `azelaicAcid`, `vitaminC`, `bha`, `benzoylPeroxide`, and `tranexamicAcid` alongside `retinol`, `niacinamide`, `alphaArbutin`, `centella`, and `aha`, round-tripping in Hive and `schemaVersion: 1` backups.
  - Acceptance: Pure-Dart `ActiveRuleEvaluator` (`kActiveCompatibilityRules`) evaluates shelf active pairs with `Block`, `Caution`, and `Tip` levels, `RuleEvidenceLevel` (`Verified`, `Precaution`, `Limited evidence`), plain-English reasons, and source citations surfaced in `RoutineView`'s **Active guidelines** card.
  - Status: `Implemented` (`AMPM-009`, `AMPM-015`)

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
  - Acceptance: Tapping **About** in Settings opens `AboutView` displaying `AM/PM`, the shared `kAppVersion` constant matching `pubspec.yaml`, `"What's new"` bullets from `whats_new.dart`, a short offline privacy and permissions summary (`POST_NOTIFICATIONS`, `USE_EXACT_ALARM`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`), `"This app is not medical advice."`, and a link to **Diagnostic logs** (`FR-070`), wrapping cleanly at `2.0×` text scale.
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
  - Acceptance: Optional `"avoidList"` round-trips in `schemaVersion: 1` backups with atomic restore (`BackupService.restoredStorageKeys`; old backups import empty; invalid payloads reject the import) and wraps cleanly at `2.0×` text scale in light and dark mode.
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

### Extended Routines, Zone Tracking & Shelf Tools (1.17.0)

- **FR-049** — The app shall provide confirm-only **Retinol ramp-up** guidance (`AMPM-007`).
  - Acceptance: `RetinolRampUp` / `RetinolRampUpNotifier` (`am_pm_retinol_ramp_up` with corrupt preservation) tracks ramp-up readiness starting at 1 night/week and only increments retinol frequency when explicitly confirmed by the user in Settings; never auto-increases active frequency.
  - Status: `Implemented`
- **FR-050** — The app shall support reusable **Routine templates** (`AMPM-016`).
  - Acceptance: `RoutineTemplate`, `RoutineTemplatesNotifier` (`am_pm_routine_templates`, validated in `schemaVersion: 1` backups), and `RoutineTemplatesView` provide 3 built-in presets (`Minimal 3-step`, `Barrier repair`, `Scar & tone focused`) plus **Save current routine**, **Apply**, **Duplicate**, and **Delete** actions, wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-051** — The app shall support optional weekday pinning and step-order locks (`AMPM-052`).
  - Acceptance: `SkinCareProduct` persists optional `pinnedWeekdays` (`1..7`) and `stepOrderLock` (`1..20`) validated in `BackupCodec` and editable in `AddProductBottomSheet`; `RoutinePlanner` applies `applyPinningAndOrderLocks` / `applyStepOrderLocks` while preserving `ROUTINE_RULES.md` safety invariants (expired excluded, sunscreen AM-only & last, Retinol/AHA never paired).
  - Status: `Implemented`
- **FR-052** — The app shall provide **Travel mode** with carry-on liquid checks (`AMPM-067`).
  - Acceptance: `TravelMode` / `TravelModeNotifier` (`am_pm_travel_mode`) and `TravelModeView` filter Today to essentials (cleanser, moisturizer, sunscreen) during trip dates without altering the weekly plan; optional `volumeMl` (`1..2000`) on `SkinCareProduct` and `BackupCodec` powers `100 ml` per-item and `1000 ml` carry-on packing checks, wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-053** — The app shall suggest owned shelf alternatives for unavailable scheduled products (`AMPM-077`).
  - Acceptance: `ProductAlternativesFinder` suggests up to 2 owned, active, non-expired, `ROUTINE_RULES`-compatible shelf alternatives (respecting slot, Irritation Mode, and Retinol/AHA separation) when a scheduled product is paused, finished, or expired, surfaced on Today's Morning note and **Tonight** card.
  - Status: `Implemented`
- **FR-054** — The app shall support body & targeted zone routines with cross-zone active tracking (`AMPM-082`).
  - Acceptance: `SkinCareProduct.zone` (`BodyZone`: `Face`, `Neck & chest`, `Back`, `Lips`) is editable in `AddProductBottomSheet` and validated in `BackupCodec`; `ZoneRoutineAnalyzer` groups active non-expired non-Face products by zone/slot and flags strong actives (`Retinol`, `AHA`, `BHA`, `Benzoyl peroxide`) used across multiple zones, rendered in `RoutineView`'s **Body & targeted zones** card at `2.0×` text scale.
  - Status: `Implemented`
- **FR-055** — The app shall surface shelf routine gaps without brand recommendations (`AMPM-010`).
  - Acceptance: `ShelfGapAnalyzer` detects missing essentials on non-empty shelves (daily SPF when retinol/AHA is present, missing sunscreen/cleanser/moisturizer; ignoring paused, finished, and expired items; zero brand push) and renders a collapsible **Routine gaps** card on Shelf wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-056** — The app shall support local product photos, an empties counter, and an Empty quick-action sheet (`AMPM-017`).
  - Acceptance: `SkinCareProduct` stores optional `photoPath` and `emptyCount` (`0..999`, validated in `BackupCodec`); `AddProductBottomSheet` supports local photo selection; Shelf cards display thumbnails, `Empties: N`, and an **Empty...** scrollable bottom sheet (**Mark finished (+1 empty)**, **Mark finished & add to wishlist**, **Swap in unopened spare (+1 empty)** resetting `openedDate` and `paoMonths`-based expiry) wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-057** — The app shall provide offline product catalog autocomplete (`AMPM-043`).
  - Acceptance: `ProductCatalog` bundles 46 offline staples (`brand`, `name`, `variant`, `type`, `useTime`, `volumeMl`, `actives`) with multi-token `search(query, limit: ...)` wired into `AddProductBottomSheet` to prefill editable fields with zero network calls, wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-058** — The app shall parse pasted ingredient lists offline using INCI/alias matching (`AMPM-060`, `AMPM-038`).
  - Acceptance: `IngredientDictionary` matches pasted INCI names and aliases with `Exact`/`Alias`/`Partial`/`Unknown` confidence and opens a **Paste ingredients** preview dialog in `AddProductBottomSheet` to auto-tick matched actives while flagging unrecognized tokens for manual review.
  - Status: `Implemented`
- **FR-059** — The app shall provide an offline "What if I buy this?" checker and wishlist (`AMPM-057`).
  - Acceptance: `PurchaseChecker`, `WishlistNotifier` (`am_pm_wishlist`, validated in `schemaVersion: 1` backups), and `WishlistCheckerView` (opened from Shelf) evaluate ingredient matches, routine fit, shelf overlaps, avoid-list matches, and `ActiveRuleEvaluator` interactions, supporting **Save to wishlist** and **Move to shelf** at `2.0×` text scale.
  - Status: `Implemented`
- **FR-060** — The app shall allow adding product expiry reminders to the Android system calendar without calendar permissions (`AMPM-075`).
  - Acceptance: Shelf card menu **Add expiry to calendar** calls `HomeWidgetService.addExpiryToCalendar` -> `AmPmWidgetBridgePlugin` launching `Intent.ACTION_INSERT` (`CalendarContract.Events.CONTENT_URI`) with an all-day UTC event (`<Name> expires`), requiring zero calendar permissions.
  - Status: `Implemented`

### Today, History, Reminders, Widgets & Appearance (1.17.0 & 1.17.1)

- **FR-061** — The app shall display a **Tonight** decision card on Today (`AMPM-078`).
  - Acceptance: `TonightDecisionBuilder` summarizes tonight's routine label, steps, and plain-English reasons (weekly plan, single-day overrides, Irritation Mode / gentle restart, and shelf alternatives) on `DailyLogView` (hidden in Minimal mode), wrapping cleanly at `2.0×` text scale in light and dark mode.
  - Status: `Implemented`
- **FR-062** — The app shall provide a local-only **Skin diary** with photos, zones, notes, and before/after comparison (`AMPM-013`).
  - Acceptance: `SkinDiaryEntry` (`maxEntries: 200`, `maxNoteLength: 300`, `kSkinDiaryZones`), `SkinDiaryNotifier` (`am_pm_skin_diary`, validated in `schemaVersion: 1` backups), and `SkinDiaryView` (opened from History) allow creating/deleting local entries and comparing two photos with a before/after slider at `2.0×` text scale without uploading data.
  - Status: `Implemented`
- **FR-063** — The app shall show descriptive **Check-in patterns** on History (`AMPM-083`).
  - Acceptance: `SkinCorrelationAnalyzer` counts shelf products logged in a `1d`/`2d`/`3d` lookback window preceding each `kSkinCheckInTags` day and displays them in a collapsible **Check-in patterns** card on `HistoryView` with the explicit `"Observation, not proof"` non-medical disclaimer, wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-064** — The app shall support optional follow-up nudges, weekend times, quiet hours, sunscreen reapply, and evening streak check-ins (`AMPM-045`, `AMPM-046`, `AMPM-047`, `AMPM-048`).
  - Acceptance: `ReminderSettings` / `RoutineReminderService` / `BackupCodec` support 30-min follow-up nudges (`2147483104`/`2147483105`, cancelled on completion/skip/pause), weekend Morning/Night times, quiet hours deferral/nudge suppression, sunscreen reapply (`2147483110`), and neutral evening streak check-in (`2147483111`), editable in Settings at `2.0×` text scale.
  - Status: `Implemented`
- **FR-065** — The app shall provide an Android Quick Settings tile and static launcher shortcuts (`AMPM-065`).
  - Acceptance: `RoutineTileService` (`TileService`) and `shortcuts.xml` open `MainActivity` with `"routine:morning"` (Today) or `"product:expiry"` (Shelf) using zero extra permissions or dependencies.
  - Status: `Implemented`
- **FR-066** — The app shall provide **Streak** and **Expiring soon** Android home screen widgets (`AMPM-066`).
  - Acceptance: `StreakWidgetProvider` and `ExpiringSoonWidgetProvider` read `am_pm_widget_prefs` (`WidgetDaySnapshot` including `expiringSoonText`), keeping all 3 home widgets synchronized from `WidgetSummaryBuilder` with zero new permissions.
  - Status: `Implemented`
- **FR-067** — The app shall provide a setup **Onboarding wizard** with optional demo data (`AMPM-071`).
  - Acceptance: `OnboardingWizardView` (reachable from Settings) lets users select an experience level, optional reminder times, and optional 6-product `buildDemoShelf()`, supports **Get started**, **Skip**, and Back navigation, and guards backup export when `am_pm_demo_mode_active` is true, wrapping cleanly at `2.0×` text scale.
  - Status: `Implemented`
- **FR-068** — The app shall provide pure-black **AMOLED dark mode** and a 5-option **Accent color** picker (`AMPM-072`).
  - Acceptance: `ThemeOptions` / `ThemeOptionsNotifier` (`am_pm_theme_options`, corrupt preservation, UI-only preference) persist `amoledDark` and `AccentPalette` (`Rose`, `Sage`, `Slate`, `Amber`, `Plum`); every light/dark/AMOLED × accent combination builds a valid M3 `ThemeData` with pure black (`#000000`) surfaces in AMOLED mode, wrapping cleanly in Settings at `2.0×` text scale.
  - Status: `Implemented`
- **FR-069** — The app shall provide a local-only **Diagnostic logs** viewer (`AMPM-085`).
  - Acceptance: `AppLogger` retains a bounded 200-entry in-memory ring buffer (`DiagnosticLogEntry`, `exportPlainText`, `clearEntries`) displayed in `DiagnosticLogsView` (opened from About) with level filter chips, Copy, and Clear at `2.0×` text scale and zero network upload.
  - Status: `Implemented`
- **FR-070** — The app shall implement Material Design 3 Expressive styling and reduced-motion-aware transitions (`AMPM-024`, `AMPM-025`).
  - Acceptance: `AmPmTheme` builds tonal `ColorScheme.fromSeed` themes using `AmPmShapes` tokens (`cardRadius`, `chipRadius`, `inputRadius`, `sheetRadius`, `dialogRadius`, `fabRadius`), pill buttons, and native M3 `NavigationBar` (`NavBarView`); `AmPmMotion.duration(context)` returns `Duration.zero` whenever `MediaQuery.disableAnimationsOf(context)` is true.
  - Status: `Implemented`

### Internet Foundation & Online Product Lookup (1.18.0)

- **FR-071** — The app shall provide a Settings switch for **Online features** and isolate all network code behind an HTTPS-only client (`1.18.0` Part A).
  - Acceptance: Settings displays an **Online features** switch (default ON) stored under Hive bool key `am_pm_online_features` (missing = `true`, corrupt preserved under `am_pm_corrupt_online_features_<ts>`, excluded from `schemaVersion: 1` backups, reset to ON by `resetToDefault`), with privacy copy stating that only typed search text is sent on tapping Search, with nothing in the background, no analytics, and no accounts; turning it OFF hides online entry points and shows an offline note.
  - Acceptance: `android:usesCleartextTraffic="false"` in `AndroidManifest.xml`, HTTPS-only `DartHttpJsonClient` (`dart:io` `HttpClient`, 10 s timeout, no retries, 1 MB cap, `User-Agent: AM-PM/<version>`, guarded JSON decode) in `lib/cores/network/http_json_client.dart`, and `network_guard_test.dart` prevents offline-core files from importing `HttpClient` or `http_json_client.dart`.
  - Status: `Implemented`
- **FR-072** — The app shall allow optional online product & INCI lookup in the Add/Edit product flow (`AMPM-019`).
  - Acceptance: Add/Edit product displays a **Find online** button (hidden when **Online features** is OFF) opening `OnlineLookupSheet` with a search field, Search button, privacy note, `"Source: Open Beauty Facts"` credit, loading/empty/error states (`"No connection. You can still add the product by hand."`), and up to 20 sanitized results (brand, name, ingredient count).
  - Acceptance: `OpenBeautyFactsLookupProvider` queries `https://world.openbeautyfacts.org/cgi/search.pl` behind `ProductLookupProvider`, sanitizes untrusted strings (control/bidi chars stripped, name `<= 120`, brand `<= 80`, ingredients `<= 4000`), ignores unknown fields/links, and discards raw responses. Tapping a result prefills the form name and runs the existing `IngredientDictionary.parseIngredientList` INCI active-detection path without auto-saving; Type and Use time stay user-chosen and saving uses the normal shelf path.
  - Status: `Implemented` (`AMPM-019`)

### Optional Gemini Assist (1.19.0)

- **FR-073** — The app shall provide Settings controls for a personal Gemini API key and **Gemini assist** toggle (`AMPM-018` Part A).
  - Acceptance: Settings -> Online features includes a **Gemini assist** switch (`am_pm_gemini_enabled`, excluded from backups) and a masked **Gemini API key** input with **Save**, **Test**, and **Remove** actions plus the Google AI Studio URL (`https://aistudio.google.com/apikey`).
  - Acceptance: Keys are stored encrypted in `flutter_secure_storage` (Android Keystore) and excluded from app JSON backups, share text, diagnostic logs, and Android Auto Backup / device transfer (`backup_rules.xml` / `data_extraction_rules.xml`), while preserving the exact 6 APK permissions. Requests pass the key only in the `x-goog-api-key` HTTPS header (30 s timeout, no retries) and map `400/401/403`, `429`, `5xx`, timeout, and offline errors to plain messages.
  - Status: `Implemented` (`AMPM-018`)
- **FR-074** — The app shall allow user-confirmed **Explain ingredients** and **Scan label** via Gemini without mutating routine, shelf, or settings automatically (`AMPM-018` Part B).
  - Acceptance: With no key, **Online features** OFF, or **Gemini assist** OFF, all Gemini buttons are hidden and the app behaves identically to `1.18.0`. First use shows a consent dialog honestly disclosing Google's free-tier data-use terms (`https://ai.google.dev/gemini-api/terms`) persisted in `am_pm_gemini_consent_accepted` (excluded from backups). Every send shows an exact preview (the first 40 sanitized ingredients or the single downscaled `<= 1280 px`, EXIF-stripped JPEG) with **Send / Cancel**.
  - Acceptance: Every Gemini result displays `"AI-generated, may be wrong, not medical advice"`. **Explain ingredients** renders a read-only list of one-line cosmetic descriptions validated against a strict JSON schema; **Scan label** opens an editable review sheet whose **Use** button passes extracted ingredients through `IngredientDictionary.parseIngredientList` into the form without auto-saving. Skin/diary photos, routine logs, History, notes, prices, shelf contents, stored product photos, and device IDs are never sent.
  - Status: `Implemented` (`AMPM-018`)

## 4. Non-Functional Requirements

- **NFR-001 (Offline core, optional online extras):** Core shelf, routine generation, checklist, history, reminders, alarms, widgets, and backup/restore run 100% offline with zero network calls (`network_guard_test.dart` enforces this boundary). Optional online features (`AMPM-019`, `AMPM-018`) run strictly on demand over HTTPS (`android:usesCleartextTraffic="false"`) and can be disabled in Settings -> **Online features**. — `Implemented`.
- **NFR-002 (Minimal permissions):** The signed `1.19.0+29` release APK declares exactly six permissions enforced by `tool/release.ps1` (`INTERNET`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `USE_EXACT_ALARM`, plus build-merged `VIBRATE` and `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`) — zero storage, camera, microphone, location, calendar, contacts, or `ACCESS_NETWORK_STATE` permissions. — `Implemented`.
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
| `FR-004` | `lib/features/track_product/domain/pao_date.dart`, `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/backup/domain/backup_codec.dart` | `test/features/track_product/domain/pao_date_test.dart`, `test/features/track_product/domain/product_pao_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` (`AMPM-008`) |
| `FR-005` | `lib/features/track_product/presentation/ui/views/track_product_view.dart` | none | `Implemented` |
| `FR-006` | `lib/cores/utils/notification_service.dart` | `test/cores/utils/notification_service_test.dart` | `Implemented` |
| `FR-007` | `lib/features/routine/domain/routine_engine.dart` | `test/features/routine/domain/routine_engine_test.dart` | `Implemented` |
| `FR-008` | `lib/features/routine/presentation/views/routine_view.dart` | `test/features/routine/domain/routine_engine_test.dart` | `Implemented` |
| `FR-009` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/routine/domain/active_rules.dart`, `lib/features/routine/presentation/views/routine_view.dart` | `test/features/routine/domain/active_rules_test.dart`, `test/features/backup/domain/backup_codec_test.dart` | `Implemented` (`AMPM-009`, `AMPM-015`) |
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
| `FR-049` | `lib/features/routine/domain/retinol_ramp_up.dart`, `lib/features/routine/presentation/notifiers/retinol_ramp_up_notifier.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/routine/domain/retinol_ramp_up_test.dart` | `Implemented` |
| `FR-050` | `lib/features/routine/domain/routine_template.dart`, `lib/features/routine/presentation/notifiers/routine_templates_notifier.dart`, `lib/features/routine/presentation/views/routine_templates_view.dart` | `test/features/routine/domain/routine_template_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-051` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/routine/domain/routine_planner.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart` | `test/features/routine/domain/routine_pinning_test.dart`, `test/features/backup/domain/backup_codec_test.dart` | `Implemented` |
| `FR-052` | `lib/features/routine/domain/travel_mode.dart`, `lib/features/routine/presentation/notifiers/travel_mode_notifier.dart`, `lib/features/routine/presentation/views/travel_mode_view.dart` | `test/features/routine/domain/travel_mode_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-053` | `lib/features/routine/domain/product_alternatives.dart`, `lib/features/daily_log/presentation/daily_log_view.dart` | `test/features/routine/domain/product_alternatives_test.dart` | `Implemented` |
| `FR-054` | `lib/features/routine/domain/zone_routine.dart`, `lib/features/routine/presentation/views/routine_view.dart`, `lib/features/track_product/domain/models/skincare_product.dart` | `test/features/routine/domain/zone_routine_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-055` | `lib/features/track_product/domain/shelf_gap_analyzer.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart` | `test/features/track_product/domain/shelf_gap_analyzer_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-056` | `lib/features/track_product/domain/models/skincare_product.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart` | `test/features/track_product/domain/product_empty_photo_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-057` | `lib/features/track_product/domain/product_catalog.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart` | `test/features/track_product/domain/product_catalog_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-058` | `lib/features/track_product/domain/ingredient_dictionary.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart` | `test/features/track_product/domain/ingredient_dictionary_test.dart` | `Implemented` |
| `FR-059` | `lib/features/track_product/domain/purchase_checker.dart`, `lib/features/track_product/presentation/notifiers/wishlist_notifier.dart`, `lib/features/track_product/presentation/ui/views/wishlist_checker_view.dart` | `test/features/track_product/domain/purchase_checker_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-060` | `lib/features/widget/data/home_widget_service.dart`, `packages/am_pm_widget_bridge/android/src/main/kotlin/com/example/am_pm_widget_bridge/AmPmWidgetBridgePlugin.kt`, `lib/features/track_product/presentation/ui/views/track_product_view.dart` | `test/features/widget/data/home_widget_calendar_test.dart` | `Implemented` |
| `FR-061` | `lib/features/daily_log/domain/tonight_decision.dart`, `lib/features/daily_log/presentation/daily_log_view.dart` | `test/features/daily_log/domain/tonight_decision_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-062` | `lib/features/daily_log/domain/skin_diary_entry.dart`, `lib/features/daily_log/presentation/notifiers/skin_diary_notifier.dart`, `lib/features/daily_log/presentation/skin_diary_view.dart` | `test/features/daily_log/domain/skin_diary_entry_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-063` | `lib/features/daily_log/domain/skin_correlation.dart`, `lib/features/daily_log/presentation/history_view.dart` | `test/features/daily_log/domain/skin_correlation_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-064` | `lib/features/reminders/domain/reminder_settings.dart`, `lib/features/reminders/data/routine_reminder_service.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/features/reminders/domain/quiet_hours_weekend_test.dart`, `test/features/reminders/domain/reminder_nudges_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-065` | `android/app/src/main/kotlin/com/example/am_pm/RoutineTileService.kt`, `android/app/src/main/res/xml/shortcuts.xml`, `android/app/src/main/AndroidManifest.xml` | `test/features/reminders/domain/routine_notification_actions_test.dart` (`targetTabForPayload`); tile/shortcuts `NEEDS MANUAL` | `Implemented` |
| `FR-066` | `android/app/src/main/kotlin/com/example/am_pm/StreakWidgetProvider.kt`, `android/app/src/main/kotlin/com/example/am_pm/ExpiringSoonWidgetProvider.kt`, `lib/features/widget/domain/widget_summary.dart` | `test/features/widget/domain/widget_summary_test.dart` | `Implemented` |
| `FR-067` | `lib/features/onboarding/presentation/onboarding_wizard_view.dart`, `lib/features/onboarding/domain/demo_data.dart` | `test/features/onboarding/domain/demo_data_test.dart`, `test/features/onboarding/presentation/onboarding_wizard_view_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-068` | `lib/cores/constants/theme.dart`, `lib/app/am_pm_app.dart`, `lib/features/reminders/presentation/views/reminders_view.dart` | `test/cores/constants/theme_options_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-069` | `lib/cores/utils/logger.dart`, `lib/features/about/diagnostic_logs_view.dart` | `test/cores/utils/diagnostic_logger_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-070` | `lib/cores/constants/theme.dart`, `lib/features/nav_bar/nav_bar_view.dart`, `lib/features/daily_log/presentation/daily_log_view.dart`, `lib/features/daily_log/presentation/history_view.dart`, `lib/features/track_product/presentation/ui/views/track_product_view.dart` | `test/cores/constants/theme_options_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-071` | `lib/cores/network/http_json_client.dart`, `lib/cores/network/online_features_notifier.dart`, `lib/features/reminders/presentation/views/reminders_view.dart`, `android/app/src/main/AndroidManifest.xml` | `test/cores/network/http_json_client_test.dart`, `test/cores/network/online_features_notifier_test.dart`, `test/cores/network/network_guard_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `FR-072` | `lib/features/track_product/domain/product_lookup.dart`, `lib/features/track_product/data/product_lookup_repository.dart`, `lib/features/track_product/presentation/ui/components/online_lookup_sheet.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `lib/features/about/about_view.dart` | `test/features/track_product/data/product_lookup_test.dart`, `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` (`AMPM-019`) |
| `FR-073` | `lib/features/gemini/domain/gemini_config.dart`, `lib/features/gemini/data/gemini_key_store.dart`, `lib/features/gemini/data/gemini_repository.dart`, `lib/features/gemini/presentation/notifiers/gemini_settings_notifier.dart`, `lib/features/gemini/presentation/widgets/gemini_settings_section.dart` | `test/features/gemini/gemini_settings_test.dart`, `test/cores/network/network_guard_test.dart`, `test/cores/network/http_json_client_test.dart` | `Implemented` (`AMPM-018`) |
| `FR-074` | `lib/features/gemini/domain/gemini_models.dart`, `lib/features/gemini/data/label_image_service.dart`, `lib/features/gemini/presentation/widgets/gemini_consent_dialog.dart`, `lib/features/gemini/presentation/widgets/gemini_send_preview_dialog.dart`, `lib/features/gemini/presentation/widgets/gemini_results_sheets.dart`, `lib/features/track_product/presentation/ui/components/add_product_bm.dart`, `packages/am_pm_widget_bridge/android/src/main/kotlin/com/example/am_pm_widget_bridge/AmPmWidgetBridgePlugin.kt` | `test/features/gemini/gemini_features_test.dart`, `test/cores/network/network_guard_test.dart` | `Implemented` (`AMPM-018`) |
| `NFR-001` | `android/app/src/main/AndroidManifest.xml`, `lib/cores/network/http_json_client.dart` | `test/cores/network/network_guard_test.dart`, `test/cores/network/http_json_client_test.dart` | `Implemented` |
| `NFR-002` | `android/app/src/main/AndroidManifest.xml`, `tool/release.ps1` | Verified by `tool/release.ps1` (`aapt2 dump permissions`, exact 6) | `Implemented` |
| `NFR-003` | `lib/cores/utils/session_manager.dart` | `test/cores/utils/safe_storage_test.dart` | `Implemented` |
| `NFR-004` | `lib/cores/utils/notification_service.dart` | `test/features/reminders/domain/reminder_message_builder_test.dart` | `Implemented` |
| `NFR-005` | `lib/features/backup/data/backup_service.dart` | `test/features/backup/data/backup_service_test.dart` | `Implemented` |
| `NFR-006` | `lib/features/daily_log/presentation/history_view.dart` | none | `Implemented` |
| `NFR-007` | `lib/app/am_pm_app.dart` | `test/features/daily_log/presentation/text_scaling_overflow_test.dart` | `Implemented` |
| `NFR-008` | `android/app/build.gradle` | none | `Implemented` |
| `NFR-009` | `android/app/build.gradle` | none | `Implemented` |
