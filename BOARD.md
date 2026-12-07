# AM/PM

Offline, Android-only personal skincare routine app that turns your product shelf into a weekly AM/PM plan, daily checklist, and local reminders with no accounts or internet.

- **Last updated:** 2026-12-07
- **Current version:** `1.16.0` (`1.16.0+25`)
- **Current focus:** Implemented `1.16.0+25` bundle (`AMPM-061` optional active concentration field on products, `AMPM-064` collapsible Monthly report on History, `AMPM-041` searchable offline Ingredient guide with personal notes in Settings; 362 passing tests across 36 files, `flutter analyze` has 0 warnings and only the 1 known `material_ui` `info`, `RoutineEngine`, `RoutinePlanner`, notification IDs, and alarm logic untouched, 0 new permissions/dependencies; signed APK build and visual/emulator/phone testing deferred until feature batch is complete); ready to pick the next item from Backlog.
- **Docs:** [Requirements](docs/REQUIREMENTS.md) · [Routine Rules](docs/ROUTINE_RULES.md) · [Data Dictionary](docs/DATA_DICTIONARY.md) · [Backup Format](docs/BACKUP_FORMAT.md) · [Privacy](docs/PRIVACY.md) · [Risks](docs/RISKS.md) · [Test Report](docs/TEST_REPORT.md) · [Architecture](docs/ARCHITECTURE.md)

## Status at a glance

| Status | Count |
|---|---:|
| Done | 77 |
| In progress | 0 |
| Next up | 0 |
| Backlog | 41 |
| Future / scope change | 5 |
| Not planned | 10 |

## In progress

Nothing in progress.

## Next up

Nothing queued yet — pick the next item from **Backlog**.

## Backlog

### Bugs and reliability

| ID | Priority | Item | Notes |
|---|---|---|---|
| `AMPM-036` | Low | Fix the `material.dart` deprecation analyzer `info` in `lib/cores/cores.dart` | Resolve when the replacement package (`material_ui`) is acceptable (see `AMPM-012`). |

### Medium

| ID | Item | Notes |
|---|---|---|
| `AMPM-007` | Retinol ramp-up (start 1 night a week and raise gradually) | Schedule progression for users starting retinol. Also: raise frequency in steps, only when the user confirms. |
| `AMPM-008` | Opened date plus period-after-opening (PAO) for automatic expiry | Minimal PAO helper shipped in 1.8.0; stored PAO and thresholds remain. |
| `AMPM-009` | More actives with block/caution/tip levels per rule | Add azelaic acid, vitamin C, BHA, benzoyl peroxide, and tranexamic acid. |
| `AMPM-010` | Suggestions for gaps in the shelf | Surface actionable tips when essentials (e.g. moisturizer) are missing. Also: only point out routine gaps (for example no SPF with retinoids or AHA); never recommend brands. |
| `AMPM-011` | Malay language support and accessibility checks | Bahasa Melayu localization plus large-font scaling and TalkBack verification. |
| `AMPM-012` | Dependency updates plus widget and integration tests | Keep packages current (including the `material_ui` analyzer notice) and expand test coverage beyond domain unit tests. |
| `AMPM-038` | Paste an ingredient list to auto-tick actives | Offline rule-based matching; no AI. Also: show parsing confidence, flag unknown ingredients, allow manual correction. |
| `AMPM-045` | Reminder follow-up nudge (30 minutes later if slot still unchecked) | Builds on `AMPM-006`; cancels automatically when the slot is checked; no new permissions or dependencies; offline. |
| `AMPM-046` | Quiet hours, and separate weekday and weekend reminder times | Extends `RoutineReminderService`; no new permissions or dependencies; offline. |
| `AMPM-047` | Optional midday sunscreen reapply reminder | Reuses local alarm scheduling; off by default; no new permissions or dependencies; offline. |
| `AMPM-048` | Optional evening "streak at risk" prompt | Off by default, neutral wording (no guilt), one tap to open Today; no new permissions or dependencies; offline. |
| `AMPM-052` | Pin a product to fixed weekdays and lock a step order | Extends `RoutineEngine` while keeping `docs/ROUTINE_RULES.md` safety rules; no new permissions or dependencies; offline. |
| `AMPM-057` | "What if I buy this?" checker and wishlist | Paste an ingredient list to see where it fits and which shelf items overlap; needs `AMPM-038` and `AMPM-060`; no brand pushing; no new permissions or dependencies; offline. |
| `AMPM-060` | Offline ingredient dictionary and alias table (INCI and common names, confidence level, "unknown ingredient" flag) | Prerequisite for `AMPM-038`, `AMPM-042`, and `AMPM-043`; every entry needs a verified source and license check; bundled local asset; no new permissions or dependencies; offline. |
| `AMPM-065` | Android Quick Settings tile and launcher shortcuts (Today, Add product) | Native Android `TileService` and static/dynamic shortcuts; no new permissions or Dart dependencies; offline. |
| `AMPM-066` | More home screen widgets: expiring-soon and streak | Builds on `AMPM-001`'s native `AppWidgetProvider` + `SharedPreferences` bridge; no new permissions or dependencies; offline. |
| `AMPM-067` | Travel mode: lighter routine for a date range with optional carry-on volume check | Needs the product volume field from `AMPM-043`; no new permissions or dependencies; offline. |
| `AMPM-071` | Onboarding wizard on first run (add products, experience level, reminder times) and demo-data mode | Builds on `AMPM-037`; demo data must never be written into a real backup unless the user confirms; no new permissions or dependencies; offline. |
| `AMPM-072` | Theme options: Material You dynamic color, pure-black AMOLED, accent picker | After `AMPM-024` decides the visual design direction; optional `dynamic_color` package; no new permissions; offline. |
| `AMPM-075` | Add expiry dates to system calendar via standard calendar intent | Uses Android `ACTION_INSERT` calendar intent (`CalendarContract`); no calendar permission or new dependencies; offline. |
| `AMPM-077` | Alternatives: when a scheduled product is paused, empty, or expired, suggest an owned compatible product | Builds on `AMPM-053` and `AMPM-004`; uses only owned shelf items and `docs/ROUTINE_RULES.md`; no new permissions or dependencies; offline. |
| `AMPM-078` | "Tonight" decision card on Today explaining what to use and why | Based on skips, irritation mode, paused, and expired products; builds on `AMPM-004`, `AMPM-005`, and `AMPM-053`; no new permissions or dependencies; offline. |
| `AMPM-084` | GitHub Actions CI (`flutter analyze` and `flutter test` on push) | Split from `AMPM-074` after `tool/release.ps1` shipped; developer tooling only; needs a remote repository; no app permissions or dependencies. |
| `AMPM-085` | In-app diagnostic log viewer | Split from `AMPM-073` after the About & What's New screen shipped; local logs only (no network upload); no new permissions or dependencies; offline. |

### High

| ID | Item | Notes |
|---|---|---|
| `AMPM-013` | Skin diary with weekly photos and notes | Local-only photo timeline and notes stored on device. Also: zone tags (forehead, cheeks, chin), photo timeline, before and after comparison slider. |
| `AMPM-014` | Replace Hive JSON strings with a typed database (Drift) | Schema-typed local SQLite with a safe one-time migration from `am_pm_local_cache`. |
| `AMPM-015` | Pair-by-pair conflict engine from a verified rules file | Data-driven compatibility matrix replacing hardcoded active rules. Also: label each rule as verified, precaution or insufficient evidence, with a plain-English reason and a source reference. |
| `AMPM-016` | Routine templates | Presets such as minimal 3-step, barrier repair, and scar-focused routines. Also: let users save, duplicate and customize templates. |
| `AMPM-017` | Product photos and an "empty product" counter | Attach local product images and track empties / repurchase history. Also: "Empty" quick action: archive, add to wishlist, or swap in an unopened spare. |
| `AMPM-042` | Camera ingredient label scan with on-device text recognition | Local on-device OCR for scanning ingredient labels offline. Also: image quality check and manual correction after the scan. |
| `AMPM-043` | Bundled offline product list for name autocomplete | Use an open dataset for offline autocomplete; check the license first. Also: include categories, brands, variants and volume (ml or g). |
| `AMPM-079` | Scheduled automatic backup to a user-picked folder (keep last 5 versions) and "last backup N days ago" warning | Uses Android folder picker (Storage Access Framework) and local scheduling (WorkManager or AlarmManager); backup restore keeps existing counts confirmation before replacing; may need SAF / WorkManager dependency; no internet permission; offline. |
| `AMPM-080` | Optional encrypted backup with a passphrase | Use an audited Dart/Flutter crypto package with standard AES-GCM and a proper key derivation (no custom crypto); document the lost-passphrase consequence in `docs/BACKUP_FORMAT.md`; adds an audited crypto dependency; no new permissions; offline. |
| `AMPM-081` | App lock (fingerprint or PIN) with optional hiding of photos and notes | Needs a biometric dependency (e.g. `local_auth`) and Android `USE_BIOMETRIC` permission; update `docs/PRIVACY.md` when built; offline. |
| `AMPM-082` | Body and targeted zone routines (neck and chest, back, lips) with cross-zone active tracking | Needs a `RoutineEngine` extension — design first and verify rules in `docs/ROUTINE_RULES.md`; no new permissions or dependencies; offline. |
| `AMPM-083` | Descriptive correlation view between check-ins and products used in the preceding days | Needs `AMPM-062` and `AMPM-013`; display a clear "observation, not proof" disclaimer (descriptive only, never medical); no new permissions or dependencies; offline. |

### XHigh

| ID | Item | Notes |
|---|---|---|
| `AMPM-022` | Google Play publishing | Store listing, Play Console account, policy compliance, and Play App Signing. |
| `AMPM-023` | iOS version | Re-add iOS host project, notifications, signing, and Apple developer setup. |

### Design and polish

| ID | Item | Notes |
|---|---|---|
| `AMPM-024` | Decide the visual design direction | Not decided yet; settle palette, typography, and component style before heavy polish. |
| `AMPM-025` | Motion and animation polish after the features settle | Respect Android's remove-animations setting and test on a real phone. |

## Future / scope change (needs network, accounts or location)

| ID | Item | Notes |
|---|---|---|
| `AMPM-018` | Gemini-assisted features (ingredient-label scan, plain-language explanations) | Needs API key handling or a small proxy, plus rule-engine validation of any output; overlaps `AMPM-042` (offline scan); must not send skin photos. |
| `AMPM-019` | Online product and ingredient lookup | Optional catalog lookup to prefill product details. |
| `AMPM-020` | Cloud sync and accounts | Cross-device sync; major shift from the current offline-only model. |
| `AMPM-021` | Weather/UV-based adjustments | Adjust AM/PM guidance based on local humidity or UV index. |
| `AMPM-044` | Google Assistant / voice actions | Voice triggers for checking off or viewing Today via Android App Actions / `shortcuts.xml`; relies on Google Assistant (network / Google account); no new runtime permissions expected. |

## Not planned

| Item | Reason |
|---|---|
| Create or edit Samsung Modes & Routines from the app | No public way for an app to create routines was found; the home screen widget and the app's own notifications cover this need. |
| Warnings for shellfish-derived skincare ingredients | Declined by the owner. |
| AI detection of skin conditions from photos | Out of scope; accuracy and safety cannot be guaranteed. |
| Social feeds and public profiles | Needs accounts and moderation; against the offline principle. |
| Affiliate or purchase-pushing recommendations | Shelf suggestions only identify routine gaps. |
| Guilt-based gamification (punitive streak resets, shaming copy) | Against the product principles. |
| Menstrual-cycle based routine syncing | Sensitive personal data and no verified rules to base it on. |
| Brand batch-code manufacture-date decoder | Formats differ per brand and change, so results cannot be verified. |
| Sending skin photos or routine logs to external AI services | Against the privacy promise; any AI feature stays under Future / scope change and must not send photos. |
| Medical diagnosis or prescriptions | Out of scope. |

## Done

### 1.16.0 (`1.16.0+25`)

- `AMPM-061`: Added optional display-only `concentration` (`String?`, max 20 chars, trimmed, omitted in JSON; invalid/over-length local read = `null`) on `SkinCareProduct`, editable in `AddProductBottomSheet` and shown secondary on Shelf cards without changing routine order, warnings, widget, or reminders, optional `"concentration"` in `schemaVersion: 1` backups, `product_concentration_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)
- `AMPM-064`: Added pure-Dart `MonthlyReportBuilder` (`lib/features/daily_log/domain/monthly_report.dart`) and a collapsible **Monthly report** card on `HistoryView` showing Morning vs. Night logged days, Mon–Sun completion breakdown (`done/tracked`), most and least used shelf products, and upcoming expiries in the next 30 days, `monthly_report_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)
- `AMPM-041`: Added offline searchable Settings > **Ingredient guide** (`IngredientGuideView`, `IngredientGuideRules`, `kIngredientGuideEntries` reusing verified `docs/ROUTINE_RULES.md` wording for Retinol, AHA, Niacinamide, Alpha arbutin, Centella, Sunscreen, and Masks) with personal notes per entry (`IngredientNotesNotifier`, Hive key `am_pm_ingredient_notes`, max 200 chars, corrupt preservation, rollback), `ingredient_guide_test.dart`, and `2.0×` light/dark widget tests (`48487b6`, 2026-12-07)

### 1.15.0 (`1.15.0+24`)

- `AMPM-053`: Added optional display-only `ProductStatus` (`Active`, `Finished`, `Paused`; default `Active`, omitted in JSON; missing/unknown local read = `Active`; archive/timeline/7-status lifecycle skipped for minimal scope) on `SkinCareProduct`, status chips in `AddProductBottomSheet`, Shelf status filter chips (`All`, `Active`, `Finished`, `Paused`), and non-Active status tags on Shelf cards without changing routine order, widget, or reminders, optional `"status"` in `schemaVersion: 1` backups, `product_status_test.dart`, and `2.0×` light/dark widget tests (`3e5b193`, 2026-12-07)
- `AMPM-054`: Added optional `priceCents` (`int? >= 0`, omitted in JSON; negative/non-int local read = `null`) and date-only `purchasedOn` (`yyyy-MM-dd`, omitted in JSON) on `SkinCareProduct`, editable in `AddProductBottomSheet` and displayed small/secondary on Shelf cards, plus Settings **Currency label** (`CurrencyLabelNotifier`, Hive key `am_pm_currency_label`, default `RM`, max 10 chars, excluded from backups, corrupt preservation; store/cost-per-month/collection stats skipped for minimal scope), optional `"priceCents"` and `"purchasedOn"` in `schemaVersion: 1` backups, `product_purchase_test.dart`, and `2.0×` light/dark widget tests (`9b1f86d`, 2026-12-07)
- `AMPM-059`: Added Settings > **Ingredients to avoid** (`AvoidListView`, `AvoidListNotifier`, Hive key `am_pm_avoid_list`, pure `AvoidListRules` allowing up to 20 entries of up to 40 chars with case-insensitive deduplication, corrupt preservation, and **Clear avoid list** confirmation), neutral informational substring match note against product name/note in `AddProductBottomSheet` (never blocks saving or alters routines), optional `"avoidList"` in `schemaVersion: 1` backups with atomic 8-key restore, `avoid_list_test.dart`, and `2.0×` light/dark widget tests (`4e23d72`, 2026-12-07)

### 1.14.0 (`1.14.0+23`)

- Cleanup: Removed unused `routine_models.dart` import in `test/features/track_product/domain/product_note_test.dart:2:8` so `flutter analyze` has 0 warnings and only the 1 known `material_ui` `info` (`2a6f211`, 2026-12-06)
- `AMPM-051`: Added optional per-product `waitMinutes` (`0..10` whole minutes, `0` = none, omitted in JSON; missing/out-of-range local read = `0`; existing 80-char `note` not parsed) on `SkinCareProduct` and `"Wait time (optional)"` stepper in `AddProductBottomSheet`, plus in-app `StepTimerController` on Today (`Start timer` button, `mm:ss` countdown, `Cancel`, one active timer at a time, one-shot 250 ms finish vibration via `AmPmWidgetBridgePlugin.vibrateOnce` using existing `VIBRATE` permission, stops when app closes; notifications/alarms/background work skipped for minimal scope), optional `"waitMinutes"` in `schemaVersion: 1` backups, `step_timer_test.dart`, and `2.0×` light/dark widget tests (`1b66ccd`, 2026-12-06)
- `AMPM-056`: Added optional display-only boolean `testing` (`"Trying this product"`, default `false`, omitted in JSON; missing/non-bool local read = `false`; 14-day timer, patch-test log, and unverified two-actives warning skipped for minimal scope) on `SkinCareProduct`, toggled in `AddProductBottomSheet` and shown as a small `"Testing"` chip on Shelf cards without changing routine order, widget, or reminders, optional `"testing"` in `schemaVersion: 1` backups, `product_testing_test.dart`, and `2.0×` light/dark widget tests (`a5fb0cc`, 2026-12-06)
- `AMPM-062`: Added optional daily skin check-in with fixed tags `kSkinCheckInTags` (`Calm`, `Oily`, `Dry`, `Irritated`, `Breakout`, `Dull`; multi-select plus none; scores, breakout count, trigger tags, baseline, advice, and charts skipped for minimal scope) stored as optional `skinCheckIn` on `DailyLogRecord` in `am_pm_daily_logs` (missing = none; unknown local tags ignored; preserved across step toggles, skip reasons, and widget **Done**), shown as `"How is your skin today?"` chips on Today (skippable, streak/reminder neutral, hidden in Minimal mode) and `"Skin check-in: <tags>"` in History day detail, optional `"skinCheckIn"` in `schemaVersion: 1` backups, `skin_check_in_test.dart`, and `2.0×` light/dark widget tests (`ef8d6db`, 2026-12-06)

### 1.13.0 (`1.13.0+22`)

- `AMPM-050`: Added optional skip reason tags (`kSkipReasons`: `Tired`, `Irritated skin`, `Travelling`, `Out of product`, `Forgot`, `Other`, no free text) on `DailyLogRecord` in `am_pm_daily_logs` (missing = none; unknown local value reads as `Other`; valid only on a skipped slot and cleared on unskip; one-tap skip preserved), dismissible `"Reason (optional)"` chips on Today after skipping, neutral monthly skip summary (`"Skips this month: <N> - <Tag> <C>, ..."`) and `"Reason: <tag>"` in History day detail (streak rules unchanged), optional `"skipReason"` validation in `schemaVersion: 1` backups, `skip_reason_test.dart`, and `2.0×` light/dark widget tests (`ae43814`, 2026-12-06)
- `AMPM-055`: Added optional 1–5 integer `rating` (`null` = unrated; out-of-range local read = `null`; existing 80-char `note` from `1.12.0` kept as is without adding a second notes field; multi-axis sub-ratings skipped for minimal scope) on `SkinCareProduct`, displayed as `<N>/5` on Shelf cards and editable via a `"Rating (optional)"` 5-star picker + `"Clear"` in `AddProductBottomSheet` (no routine order, widget, or notification text changes), optional `"rating"` validation in `schemaVersion: 1` backups, `product_rating_test.dart`, and `2.0×` light/dark widget tests (`bf13920`, 2026-12-06)
- `AMPM-049`: Added Settings > Routine `"Minimal mode"` switch (`MinimalModeNotifier`, Hive bool key `am_pm_minimal_mode`, default off, corrupt preservation, excluded from `schemaVersion: 1` backups as a UI-only preference, reset to off by **Reset to defaults**; cleanse-only routine rewrite and notification changes skipped for minimal scope) making Today show only the current slot (`Morning` `< 15:00`, `Night` `>= 15:00`) with a big full-width **Done** button and hiding Hint, streak/milestone flair, Irritation banner/button, non-current slot, recovery note, and step secondary note/detail lines, `minimal_mode_test.dart`, and `2.0×` light/dark widget tests (`6a4efcd`, 2026-12-06)

### 1.12.0 (`1.12.0+21`)

- `AMPM-039`: Added optional short `note` (`<= 80` chars, trimmed, empty stored as `null` and omitted in JSON) to `SkinCareProduct`, a `"Note (optional)"` text field with character counter and enforced 80-char cap in `AddProductBottomSheet`, secondary-line note rendering under product names on Routine and Today step rows (leaving step order, counts, home screen widget text, and reminder text untouched), optional `"note"` validation in `schemaVersion: 1` backups (missing imports as none, non-string or `> 80` chars rejects the import), plus `routine_planner_guard_test.dart` scanning `lib/` to enforce calling `RoutinePlanner` instead of `RoutineEngine.generate`/`buildPmSteps` directly (note: Settings toggle to hide notes was skipped as not requested in the 1.12.0 scope; notes are already optional per product), `product_note_test.dart`, light/dark `textScaler: 2.0` tests, and emulator verification (`6e91fcb`, 2026-12-06)

### 1.11.0 (`1.11.0+20`)

- `AMPM-037`: Added derived experience level presets (`Beginner` `1/1/1`, `Intermediate` `2/1/1`, `Advanced` `3/2/1`, and non-selectable `Custom`) above the Settings > Routine steppers backed by `kExperienceLevelPresets` and pure `experienceLevelFor(RoutineConfig)` (no new Hive key or backup field, neutral disclaimer `"Presets are app conventions to start from, not medical advice."`, Reset to defaults selects `Intermediate`), plus unit and `textScaler: 2.0` widget tests (`8a6c299`, 2026-12-06)
- `AMPM-040`: Added optional `bufferRetinol` (`bool`, default `false`) to `RoutineConfig` (`am_pm_routine_config` and optional `schemaVersion: 1` backup `data.routineConfig`) and **Buffer retinol with moisturizer** switch in Settings > Routine. Implemented pure `applyRetinolBuffer` in single shared wrapper `RoutinePlanner` (`lib/features/routine/domain/routine_planner.dart`) routing all 6 production `RoutineEngine.generate` / `buildPmSteps` call sites without editing `RoutineEngine` internals (`Moisturizer (buffer)` directly before Retinol on retinol nights across Routine, Today, swaps, date preview, widget, reminders, and weekly share text; AHA/Mask/Rest/Morning, missing moisturizer, and Irritation Mode unchanged), plus unit, backup rollback, `textScaler: 2.0`, and emulator tests (`8a6c299`, 2026-12-06)

### 1.10.0 (`1.10.0+19`)

- `AMPM-076`: Added **Preview a date** on the Routine tab (`today..today+60 days`) backed by pure `previewRoutineFor` (`lib/features/routine/domain/routine_date_preview.dart`) calling `RoutineEngine.generate(today: previewDate)`, displaying `"Preview for <date> - not your live schedule"`, expiry notes (`expires before/on this date`), Irritation Mode / gentle-restart indicator, today's overrides on today only, and **Back to live plan** (tab switch / Back resets to live) without touching storage, reminders, or widgets (`ae51a46`, 2026-12-04)
- `AMPM-058`: Added collapsible **Actives overview** card on Shelf (collapsed by default, hidden when empty) backed by pure `activesOverview` (`lib/features/track_product/domain/actives_overview.dart`), counting all `ActiveIngredient`s across non-expired products + excluded expired count, neutral duplicate notices (`"<N> products contain <active>"`), and weekly exposure counted from the real `RoutinePlan`, plus unit and `textScaler: 2.0` widget tests (`ae51a46`, 2026-12-04)
- `AMPM-073` *(About and What's New screen)*: Added **About** in Settings opening `AboutView` (`lib/features/about/about_view.dart`) with shared `kAppVersion` (`lib/cores/constants/app_version.dart`, aliased by `BackupCodec.backupAppVersion`), `"What's new"` bullets from `lib/features/about/whats_new.dart`, short privacy & permissions summary, `"This app is not medical advice."`, and `tool/release.ps1` sync checks for `kAppVersion` and `whats_new.dart`; diagnostic log viewer split to Backlog `AMPM-085` (`ae51a46`, 2026-12-04)

### 1.9.0 (`1.9.0+18`)

- `AMPM-074` *(local release script)*: Added Windows PowerShell 5.1-compatible [`tool/release.ps1`](tool/release.ps1) running `flutter analyze` (allowing only the known `material_ui` `info`), `flutter test`, `flutter build apk --release --split-per-abi`, `aapt2` version/permission checks, `apksigner` SHA-256 certificate verification, and copying to `dist/` (with `-KeepOld` and `-Emulator` switches) without modifying tracked files or printing signing secrets; GitHub Actions CI split to `AMPM-084` (`21c73da`, 2026-12-03)
- `AMPM-063`: Added pure `StreakCalculator.milestoneFor(int)` (`7`, `30`, `100` days; `null` below `7`) and calm `<N>-day streak` / `Nice and steady.` label in Today's `_StreakLine` (hidden below `7` and on excused days; zero sound/confetti/notifications/storage/loss copy), plus unit and `textScaler: 2.0` widget tests (`677bb64`, 2026-12-03)
- `AMPM-069`: Added pure `formatWeeklyPlan(RoutinePlan)` (`lib/features/routine/domain/weekly_plan_formatter.dart`) and a Routine app bar **Share weekly plan** action using `share_plus` (plain text Monday–Sunday plan + night labels + `Notes` warnings, `"Add products first."` guard when empty; image capture skipped as unrequested), plus unit tests and `docs/PRIVACY.md` update (`677bb64`, 2026-12-03)

### 1.8.0 (`1.8.0+17`)

- `AMPM-068`: Added pure-Dart `HistoryCsvFormatter` (`date,morning,night,status` from first logged day to today; `morning`/`night` in `done|skipped|missing`; `status` shared with `HistoryCalendarBuilder.dayStatus`; no product names/notes/personal data) and **Export history as CSV** in Settings (Backup card) and the History overflow menu via `BackupService.exportHistoryCsv()` (`share_plus` cache-file flow, `"No history to export yet."` toast when empty), plus unit tests and `docs/PRIVACY.md` update (`ec924ce`, 2026-12-03)
- `AMPM-070`: Added **Notification sound and vibration** row in Settings wired through `HomeWidgetService` and `AmPmWidgetBridgePlugin` to open `ACTION_CHANNEL_NOTIFICATION_SETTINGS` for `am_pm_reminders` (create-if-missing without changing existing channel settings), falling back to `ACTION_APP_NOTIFICATION_SETTINGS`, API 24–25 settings (`minSdk` 24), `openAppSettings()`, and a short error toast; zero new permissions (`ec924ce`, 2026-12-03)
- `AMPM-008` *(partial — ticket stays in Backlog)*: Shipped UI-only PAO quick-fill chips (`3M`–`36M`, pure `addMonthsClamped`, disabled without opened date, helper text toggle, `isReminderValid` guard, `textScaler: 2.0` wrap test, no model/backup change); stored PAO and warning thresholds remain in Backlog (`ec924ce`, 2026-12-03)

### 1.7.1 (`1.7.1+16`)

- `AMPM-033`: Removed the `0.85..0.99` `textScaler` clamp in `lib/app/am_pm_app.dart` and double-scaling in `Sizers.sp` (`lib/cores/utils/sizer.dart`), fixed responsive layouts, scrollable sheets/dialogs, dynamic `AppBar.toolbarHeight`, `>= 48dp` icon touch targets, and TalkBack tooltips/semantics across all screens (`NavBarView`, `DailyLogView`, `HistoryView`, `RoutineView`, `IrritationModeSheet`, `TrackProductView`, `AddProductBottomSheet`, `RemindersView`, `CalendarDropdown`, `DropDownWidget`, `HintTipCard`, `Toast`), added 3 widget overflow tests at `TextScaler.linear(2.0)` (`test/features/daily_log/presentation/text_scaling_overflow_test.dart`, 176 passing across 15 files), and verified `1.0`/`1.3`/`2.0` + Home widget on `emulator-5554` (`77227c6`, 2026-12-03)
- `AMPM-035`: Removed `lib/cores/shared/app_bar.dart` (`CustomAppBar`) + barrel export, unused `AppRouter` helpers, unused `Button` constructors (`loading`, `smallSized`, `textOnly`, `icon`), `AmPmTheme.theme`, `ExpiryReminder.fromJson`, `Toast.showSuccessToast`, `AppLogger.logSuccess`, `WidgetExtension.expand`, `SessionManager.getCachedBuiltInType` (kept `deleteStoredBuiltInType` as actively used), `LocalNotificationService.resolvedTimezoneName`, `RoutineView.route`, `RemindersView.route`, `cupertino_icons`, 5 unused Poppins font weights/TTFs, and old APKs in `dist/` (`AM-PM-1.7.1-arm64.apk` shrunk by `348,580` bytes); bumped to `1.7.1+16` (`77227c6`, 2026-12-03)

### 1.7.0 (`1.7.0+15`)

- `AMPM-005`: Added **Irritation mode** (started from Today `"Skin feels irritated"` or Settings with `Mild` 3d / `Moderate` 7d / `Strong` 14d presets, `3/5/7/10/14` day chips, `"Gentle restart afterwards"` default ON, neutral disclaimer, and **End early** / **Turn off**). Added pure-Dart `IrritationMode` + `IrritationModeResolver` (`analyzeRestartWindow`, keeping 1st planned Retinol + 1st planned AHA night in the 7-day restart and capping extras to `"Rest night"`) without mutating `RoutineEngine`, `RoutineConfig`, or weekly `RoutinePlan`; persisted in `am_pm_irritation_mode` with rollback/corrupt preservation, scheduled bounded mode one-shots `2147483200..2147483273` (`<= 34` UI / `<= 48` max alarms), synced History, Widget, and optional `schemaVersion: 1` `data.irritationMode` atomic 7-key backup restore; 173 unit tests across 14 files, signed APK + emulator checks verified, and version bump to `1.7.0+15` (`e7710f8`, 2026-12-03)

### 1.6.1 (`1.6.1+14`)

- Fixed stale swapped and active-skipped reminder text: kept repeating weekly alarms (`2147483002..2147483015`) strictly on planned `RoutinePlan` text and used today-only override one-shots (`2147483102` Morning / `2147483103` Night, same Done/Snooze actions & payloads) via pure-Dart `RoutineNotificationActions.decideSlotSchedule(...)` while delaying today's weekly alarm to next week (`delayFirstFire: true`); cancelled override one-shots on Undo, Skip, Done (Today/widget/notification), Pause, Disable, and midnight rollover; removed the stale-text risk from `docs/RISKS.md`; 158 unit tests across 13 files, emulator T1–T4 verified, signed APK verified, and version bump to `1.6.1+14` (`b4531c0`, 2026-12-02)

### 1.6.0 (`1.6.0+13`)

- `AMPM-004`: Added single-day routine overrides for today only (**Skip tonight's/today's active**, **Skip this routine**, and Night-only **Swap tonight** to `Rest`, `Retinol`, `AHA`, or `Mask` night) with neutral inline banners and one-tap **Undo**, without editing `RoutinePlan` or `RoutineConfig`. Added pure-Dart `DayOverrideResolver` reusing `RoutineEngine.buildPmSteps`, Hive storage `am_pm_day_overrides` with 60-day pruning and corrupt-value preservation, streak-neutral History (`"Skipped by you"`), today-only reminder suppression (`delayFirstFire: true`) and Undo restore, home screen widget skipped/swapped rendering, optional `dayOverrides` in `schemaVersion: 1` backups (atomic 6-key restore), 151 passing unit tests across 13 files, signed APK + emulator verification, and version bump to `1.6.0+13` (postponing, automatic rescheduling of later nights, and skip-reason tags `AMPM-050` remain out of scope / backlog) (`3887186`, 2026-12-02)

### 1.5.1 (`1.5.1+12`)

- Fixed all four `1.5.0` notification-action verification defects: extracted the widget `MethodChannel` into local Android path plugin `packages/am_pm_widget_bridge` (`AmPmWidgetBridgePlugin`, registered via `GeneratedPluginRegistrant` on all engines) so killed-app notification **Done** refreshes the home widget immediately; added pure-Dart `NotificationActionCoordinator` (immediate sync ack, 5 s timeout, stable `actionId` deduplication, already-done write skip, serialized FIFO UI queue shared with live widget taps) and removed dead `reloadFromDisk()`/`reloadFromStorage()`; kept `activeChannel` across config changes and guarded `homeWidgetBackgroundEntryPoint` against dual-Hive opens via `IsolateNameServer`; corrected docs from `routine_snooze_15` to `routine_snooze`; added 8 coordinator tests (133 total), verified T1–T5 on `emulator-5554`, and bumped version to `1.5.1+12` (`79617e8`, 2026-12-02)

### 1.5.0 (`1.5.0+11`)

- `AMPM-006`: Added **Done** and **Snooze 15 min** actions to Morning and Night routine reminder notifications (reusing `routine:morning`/`routine:night` payloads, snooze IDs `2147483100`/`2147483101`, `ActionBroadcastReceiver` + `IsolateNameServer` live handoff and headless Hive fallback, automatic snooze cancellation on completion/pause/disable, 16 unit tests, emulator T1–T5 verified, and version bump to `1.5.0+11`; Skip remains gated on `AMPM-004`) (`83fa416`, 2026-12-02)
- `AMPM-031`: Validated `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`, and keystore existence) early on release tasks in `android/app/build.gradle`, added tracked `android/key.properties.example`, updated `docs/RELEASE.md`, fixed stale pause docs in `docs/ARCHITECTURE.md` and `docs/DEVELOPMENT.md`, and removed local paths from tracked files (2026-12-02)

### Documentation

- Added [Requirements](docs/REQUIREMENTS.md) covering scope, functional/non-functional requirements (`FR-001`..`FR-023`, `NFR-001`..`NFR-009`), light/dark screens, and code/test traceability (2026-12-02)
- Verified [Routine Rules](docs/ROUTINE_RULES.md) against `RoutineEngine` and added a warning decision table (2026-12-02)
- Added [Data Dictionary](docs/DATA_DICTIONARY.md) documenting all Hive keys, JSON shapes, corrupt backups, notification IDs, and widget `SharedPreferences` snapshot schema aligned with [Backup Format](docs/BACKUP_FORMAT.md) (2026-12-02)
- Added [Privacy](docs/PRIVACY.md) documenting local-only storage, network audit, Android permissions, unencrypted backup warnings, and data deletion (2026-12-02)
- Added [Risks](docs/RISKS.md) and [Test Report](docs/TEST_REPORT.md) with verified `1.4.1+10` automated results (`109` unit tests, `1` known analyzer `info`) and repeatable manual/emulator checklist (2026-12-02)
- `AMPM-034`: Refreshed light and dark emulator screenshots for Today, History, Routine, Shelf, Settings (including Routine & Backup), and Home Widget in `docs/screenshots/` (2026-12-02)

### 1.4.1 (`1.4.1+10`)

- `AMPM-029`: Surfaced Hive write failures across `SessionManager` and all notifiers with state rollback and one-shot save-error toasts, preserved corrupt startup payloads under `am_pm_corrupt_<name>_<timestamp>`, and made `BackupService.applyBackup` atomic with snapshot rollback before notification/widget updates (`9572d4a`, 2026-12-02)
- `AMPM-030`: Enforced unique integer product IDs in `1..2147482999` in `BackupCodec.decode`, fixed `SkinCareProduct.generateId` range/collision safety, added unit tests, and bumped version to `1.4.1+10` (`9572d4a`, 2026-12-02)

### 1.4.0 (`1.4.0+9`)

- `AMPM-002`: Added the History screen (`HistoryView`) opened from Today's header with a Monday-first month calendar (no calendar package), color-blind-safe status shapes (`Done`, `Partial`, `Missed`, `Paused`, `Empty`), outlined Today, non-selectable future days, read-only day bottom sheet, `StreakCalculator.longestStreak`, `HistoryCalendarBuilder`, unit tests, and version bump to `1.4.0+9` (`69b6c28`, 2026-12-02)

### 1.3.1 (`1.3.1+8`)

- Aligned Routine settings steppers, `RoutineConfig` validation, and `BackupCodec` with `RoutineEngine` limits (`0..3` retinol/AHA, `0..(7 - retinol - AHA)` dynamic mask ceiling with auto-clamp), added mask nights to the live preview, clamped stored `1.3.0` Hive configs on load, updated tests, and bumped version to `1.3.1+8` (`5a0dbf3`, 2026-12-02)

### 1.3.0 (`1.3.0+7`)

- `AMPM-003`: Added **Routine** frequency steppers (Retinol, AHA, Mask nights/week, `0..7`, defaults `2/1/1`) in Settings with `retinol + AHA <= 7` blocking, soft irritation note (`retinol > 4` or `AHA > 3`), live `RoutineEngine` preview, Reset to defaults, Hive persistence (`am_pm_routine_config`), optional `routineConfig` in `schemaVersion: 1` backups, unit & 288-combo engine regression tests, and version bump to `1.3.0+7` (`289b841`, 2026-12-02)

### 1.2.0 (`1.2.0+6`)

- `AMPM-001`: Added a resizable Android home screen widget (min 2×1) with one-tap **Done** check-off (live and headless background Hive writes), Morning/Night 15:00 switch, first 3 steps from `RoutineEngine`, light/dark theme sync, Today-tab tap routing, unit tests, and version bump to `1.2.0+6` (`0cd831f`, 2026-12-02)

### 1.1.2 (`1.1.2+5`)

- Fixed off-by-one expiry reminder validation (`isReminderValid`) by sharing `LocalNotificationService.computeExpiryFireTime` and `ExpiryReminder.period`, added boundary unit tests, and bumped version to `1.1.2+5` (`687d8aa`, 2026-12-02)

### 1.1.1 (`1.1.1+4`)

- `AMPM-027`: Requested `POST_NOTIFICATIONS` when saving an expiry reminder and after restoring a backup with reminders enabled, skipping the prompt when already granted and warning if denied (`70c2552`, 2026-12-01)
- `AMPM-028`: Re-armed weekly routine alarms after a reminder pause ends by scheduling delayed weekly alarms so reminders resume automatically without opening the app (`70c2552`, 2026-12-01)
- `AMPM-032`: Scheduled expiry reminders at `09:00` local time instead of `00:00` with unit tests and bumped version to `1.1.1+4` (`70c2552`, 2026-12-01)

### 1.1.0 (`1.1.0+3`)

- Untracked local agent files (`.agents/` and `AGENTS.md`) while keeping them on disk (`a5e886f`, 2026-12-01)
- Added `.agents` and `AGENTS.md` to `.gitignore` (`c457394`, 2026-12-01)
- Added project board (`BOARD.md`) (`5e0d3a6`, 2026-12-01)
- Version bump to `1.1.0+3` and offline JSON backup export and restore with `BackupCodec` (`schemaVersion: 1`), validation, tests, and `docs/BACKUP_FORMAT.md` (`ad2d6b2`, 2026-12-01)
- Ponytail agent instructions (`AGENTS.md`) and lean project skills (`55566c4`, 2026-11-28; untracked in `a5e886f`)
- Project documentation (`README.md`, `docs/ARCHITECTURE.md`, `docs/ROUTINE_RULES.md`, `docs/DEVELOPMENT.md`, `docs/CHANGELOG.md`), emulator screenshots, and Dart doc comments (`c50553e`, 2026-11-28)
- Repository directory cleanup, `docs/reports/CLEANUP_REPORT.md`, and mirrored `test/` layout (`afbe3d3`, 2026-11-28)

### 1.0.1 (`1.0.1+2`)

- Root `/` route fix for notification tap handling (`0c59044`, 2026-11-28)
- Version bump to `1.0.1+2` and split-per-ABI arm64 release guide (`d1eb060`, 2026-11-28)
- Vector AM/PM adaptive launcher icon and light/dark Android 12+ native splash; removed typing splash and `Orelega` font (`e11309d`, 2026-11-28)
- Dismissible first-run hint cards on Today and Shelf plus actives helper label (`e3a8269`, 2026-11-28)
- Pause reminders (`1`, `3`, `7`, `14` days + Resume) with streak protection and unit tests (`04d907e`, 2026-11-28)
- Notification taps open Today (routine) and Shelf (expiry) on warm and cold starts (`d5f3b44`, 2026-11-28)
- Renamed Reminders screen to Settings and added persisted `System`/`Light`/`Dark` theme switching (`d52450d`, 2026-11-28)
- Shelf search bar, sort chips (`Newest`, `Name A-Z`, `Type`, `Expiry soonest`), and Expires soon / Expired badges (`ac1474a`, 2026-11-28)
- Gradle cleanup for AGP 9 built-in Kotlin and new DSL; removed hardcoded JDK path; Android-only `.metadata` (`14c8ead`, 2026-11-28)
- Fixed Flutter/Dart deprecations (`withValues`, `ColorScheme.surface`, `AppBarTheme.backgroundColor`) (`bc27b42`, 2026-11-28)
- Removed dead `skincare_goals` feature, legacy notification helpers, unused routes, and unused SVGs (`0a52ff3`, 2026-11-28)

### 1.0.0 (`1.0.0+1`)

- Local release keystore signing config, R8/ProGuard keep rules, and initial `docs/RELEASE.md` (`45efcf7`, 2026-11-28)
- Daily Morning/Night routine reminders with `flutter_timezone` and Android exact-alarm & boot receivers (`5c41f54`, 2026-11-28)
- Today checklist, Hive persistence (`am_pm_daily_logs`), and consecutive-day `StreakCalculator` (`adfe4cf`, 2026-11-28)
- 3-tab bottom navigation (`Today`, `Routine`, `Shelf`) and weekly Routine screen (`baeed25`, 2026-11-28)
- Pure-Dart `RoutineEngine` (layering order, strong-active night separation, mask nights, warnings) and unit tests (`caba347`, 2026-11-28)
- Upgraded Shelf with stable product IDs, product type, use time, actives, edit sheet, and optional opened/expiry dates (`e8c52ac`, 2026-11-28)
- Added verification results to initial analysis report (`6d86b0e`, 2026-11-28)
- Renamed app and package from `skeen` to **AM/PM** (`52571be`, 2026-11-28)
- Removed unused legacy code and assets (`a73be9e`, 2026-11-28)
- Pre-cleanup audit snapshot and initial analysis report (`1bd06cc`, 2026-11-28)
- Stripped `skeen` fork to an offline Android-only base (`a978be4`, 2026-11-23)
- Initial baseline fork from `skeen` (`eb0994a`, 2026-11-23)

## Known issues and limitations

- **Single analyzer `info` (`material_ui`):** `flutter analyze` reports one `info` in `lib/cores/cores.dart:3:1` recommending `package:material_ui/material_ui.dart`, which is not bundled in the Flutter SDK (tracked in `AMPM-012` / `AMPM-036`).
- **Android only:** iOS, web, and desktop targets have been removed (tracked in `AMPM-023`).
- **On-device storage only (manual backups):** All data stays in local Hive storage with no automatic cloud sync; export a JSON backup from Settings before uninstalling or switching devices (see [README](README.md) and [Backup Format](docs/BACKUP_FORMAT.md)).

## Decisions log

| Date | Decision | Why |
|---|---|---|
| 2026-11-23 | Flutter and Android only | Personal phone target; cutting iOS, web, and desktop keeps maintenance and build overhead minimal. |
| 2026-11-23 | Fully offline — no server, accounts, or cloud sync | Privacy, zero hosting cost, and instant startup; offline JSON backup covers device transfers. |
| 2026-11-23 | Hive (`am_pm_local_cache`) for local storage | Already present in the `skeen` baseline and sufficient for small personal shelf/log datasets until a typed DB (`AMPM-014`) is warranted. |
| 2026-11-23 | Riverpod `2.6` and Navigator `1.0` | Keep the baseline's working state and routing stack instead of rewriting for marginal gain. |
| 2026-11-28 | Routine rules live in the app's own pure-Dart `RoutineEngine`, not generated by AI | Deterministic, offline, unit-testable, and safe from LLM hallucinations (see [Routine Rules](docs/ROUTINE_RULES.md)). |
| 2026-11-28 | Strong actives (retinol, AHA) are night-only and never on the same night | Conservative, irritation-safe default schedule enforced by `RoutineEngine`. |
| 2026-11-28 | Releases are signed with one personal keystore kept outside the repository | Keeps secrets out of git while guaranteeing every in-place APK upgrade uses the same signing key (preserving Hive data). |
| 2026-11-28 | Distribute as a sideloaded APK, no Play Store account | Personal app; avoids Play Console fees, review delays, and store compliance overhead. |
| 2026-11-28 | Third-party skill packs (36 skills + a rules file) were auto-installed without being asked and reverted; minimal local Ponytail rules were kept instead (see 2026-12-01). | Avoided unrequested skill bloat, extra agent quota cost, and review overhead (`55566c4`). |
| 2026-12-01 | Visual design direction is still undecided | Deferring visual overhaul (`AMPM-024`) until core features stabilize avoids redoing UI work. |
| 2026-12-01 | Ponytail skills and `AGENTS.md` are kept on disk for local use, gitignored and untracked. Other skills are installed only when the owner asks, one at a time. | Keeps repo history free of local agent tooling while preserving the local workflow and avoiding skill bloat. |
| 2026-12-02 | Home screen widget uses a native `AppWidgetProvider` + `MethodChannel` + `SharedPreferences` bridge instead of `home_widget` | `home_widget` 0.10.0 pulls in WorkManager/Glance, merging 3 disallowed permissions (`ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `FOREGROUND_SERVICE`) and a Flutter KGP deprecation warning; the native bridge adds zero dependencies and zero permissions. |
| 2026-12-02 | Product principles adopted: offline-first with no accounts; advanced modules optional so the core checklist stays fast; skin observations are descriptive, never medical; no guilt-based streak resets or shaming copy; shelf suggestions only point out routine gaps, never push purchases. | Keeps the expanded roadmap aligned with privacy, speed, safety, and non-commercial boundaries (recorded in [Requirements](docs/REQUIREMENTS.md)). |
| 2026-12-02 | Routine notification **Done** and **Snooze 15 min** reuse `routine:morning`/`routine:night` payloads, assign snooze IDs `2147483100`/`2147483101`, hand off to the live UI isolate via `IsolateNameServer` (with headless Hive fallback when killed), and re-arm the single weekly ID after **Done** dismisses it. | Preserves `1.4.1` notification compatibility, avoids new permissions/dependencies, keeps notification visible if Hive write fails, and works around `flutter_local_notifications` `cancel(id)` wiping next week's recurring alarm. |
| 2026-12-02 | Move `com.example.am_pm/widget` `MethodChannel` into local Android path plugin `packages/am_pm_widget_bridge` and coordinate live/headless notification actions through pure-Dart `NotificationActionCoordinator` (immediate sync ack, 5 s timeout, FIFO UI queue). | `GeneratedPluginRegistrant` attaches the widget channel to every Flutter engine (including `ActionBroadcastReceiver`'s headless engine) with zero pub.dev dependencies or permissions, while ack-first handoff and FIFO queuing prevent dual-Hive opens and duplicate writes. |
| 2026-12-02 | Single-day overrides (`AMPM-004`) live in a separate date-keyed Hive map (`am_pm_day_overrides`, pruned at 60 days) resolved at read time via `DayOverrideResolver` + `RoutineEngine.buildPmSteps`, leaving `RoutinePlan` and `RoutineConfig` immutable and using `delayFirstFire: true` to skip today's reminder while preserving weekly alarms. | Keeps the weekly schedule untouched, reuses every layering and Retinol/AHA separation rule without duplicating engine logic, avoids new permissions or dependencies, and stays backwards compatible in `schemaVersion: 1` backups. |
| 2026-12-02 | Keep weekly routine alarms (`2147483002..2147483015`) strictly on planned text and route today-only swaps (`swap_*`) and active skips (`skip_active`) through non-repeating override one-shots (`2147483102` Morning / `2147483103` Night) decided by pure `RoutineNotificationActions.decideSlotSchedule`. | Eliminates the `1.6.0` stale-text hazard where a swapped or active-skipped notification repeated next week if the app was not opened, while preserving **Done** / **Snooze 15 min** actions and adding zero permissions or dependencies. |
| 2026-12-03 | Layer `IrritationModeResolver` (`am_pm_irritation_mode`) before `DayOverrideResolver` without mutating `RoutineEngine`/`RoutinePlan`, cap 7-day gentle restart chronologically at 1st Retinol + 1st AHA night, and emit bounded mode one-shots (`2147483200..2147483273`, `<= 34` UI / `<= 48` max) only on affected strong-active occurrences. | Keeps the weekly plan intact on the Routine tab, respects existing single-day overrides, keeps total AlarmManager alarms far under Android OEM limits with zero new permissions/dependencies, and avoids touching `RoutineEngine`. |
| 2026-12-06 | Keep experience level (`AMPM-037`) derived via `experienceLevelFor(RoutineConfig)` with no new storage key, and apply optional retinol buffering (`AMPM-040`) through a single wrapper `RoutinePlanner` around `RoutineEngine.generate` / `RoutineEngine.buildPmSteps`. | Avoids schema bloat for presets while guaranteeing Routine, Today, swaps, date preview, widget, reminders, and weekly share text always see the exact same step order without modifying `RoutineEngine` internals. |
| 2026-12-06 | Keep `am_pm_minimal_mode` (`AMPM-049`) out of `schemaVersion: 1` backups as a UI-only preference (like hint flags) and keep `AMPM-055` to a single optional 1–5 `rating` reusing the existing 80-char `note` field. | `schemaVersion: 1` has no generic `settings` object, and both choices keep the backup schema and data model minimal without breaking backwards compatibility. |
| 2026-12-06 | Keep `AMPM-051` step wait timers strictly in-app (`StepTimerController` + `AmPmWidgetBridgePlugin.vibrateOnce` using existing `VIBRATE`), `AMPM-056` to a display-only `testing` boolean chip, and `AMPM-062` to 6 fixed descriptive tags on `DailyLogRecord`. | Delivers the core user workflows with zero new permissions, zero alarm/notification/engine churn, and backwards-compatible optional fields in `schemaVersion: 1` backups. |

## Release status

- **Current version:** `1.14.0` (`1.14.0+23`)
- **Files in `dist/`** (git-ignored):
  - `dist/AM-PM-1.14.0-arm64.apk` — **install this on your arm64 phone** (`19,935,234` bytes; `1.13.0` APK deleted)
  - `dist/AM-PM-1.14.0-x86_64.apk` — signed `x86_64` APK copied via `-Emulator` (`21,318,108` bytes; for emulator verification)
- **Signing certificate SHA-256** (from [Release Guide](docs/RELEASE.md)):
  `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`
- **Install / upgrade command** (preserves local Hive data):
  ```powershell
  adb install -r dist\AM-PM-1.14.0-arm64.apk
  ```
- Full build and signature verification steps live in [docs/RELEASE.md](docs/RELEASE.md).

## How to update this board

- [ ] When a feature is finished, move its row to **Done** (under the target version) with the short commit hash and `YYYY-MM-DD` date.
- [ ] Update **Last updated**, **Current version**, **Current focus**, and the counts in **Status at a glance**.
- [ ] Add new ideas to **Backlog** using the next unused `AMPM-NNN` ID (never reuse an ID).
- [ ] Record any significant architectural, product, or process decision in the **Decisions log**.
