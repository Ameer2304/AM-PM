# AM/PM

Offline, Android-only personal skincare routine app that turns your product shelf into a weekly AM/PM plan, daily checklist, and local reminders with no accounts or internet.

- **Last updated:** 2026-12-02
- **Current version:** `1.4.1` (`1.4.1+10`)
- **Current focus:** Hardened release signing (`AMPM-031`), cleaned up stale pause docs, and removed local paths from tracked files on `1.4.1+10`; ready to pick the next item from Backlog.
- **Docs:** [Requirements](docs/REQUIREMENTS.md) · [Routine Rules](docs/ROUTINE_RULES.md) · [Data Dictionary](docs/DATA_DICTIONARY.md) · [Backup Format](docs/BACKUP_FORMAT.md) · [Privacy](docs/PRIVACY.md) · [Risks](docs/RISKS.md) · [Test Report](docs/TEST_REPORT.md) · [Architecture](docs/ARCHITECTURE.md)

## Status at a glance

| Status | Count |
|---|---:|
| Done | 47 |
| In progress | 0 |
| Next up | 0 |
| Backlog | 33 |
| Not planned | 3 |

## In progress

Nothing in progress.

## Next up

Nothing queued yet — pick the next item from **Backlog**.

## Backlog

### Bugs and reliability

| ID | Priority | Item | Notes |
|---|---|---|---|
| `AMPM-033` | Medium | Allow accessibility text scaling (remove `0.85..0.99` `textScaler` clamp) | Remove the `textScaler` clamp in `lib/app/am_pm_app.dart` (related to `AMPM-011`). |
| `AMPM-035` | Low | Remove dead code, unused dependency/assets, and old APKs in `dist/` | Remove `lib/cores/shared/app_bar.dart`, unused helpers in `app_router.dart`, unused `Button` constructors, unused `AmPmTheme.theme` getter, `cupertino_icons`, unused Poppins weights (see `AMPM-026`), and old APKs in `dist/`. |
| `AMPM-036` | Low | Fix the `material.dart` deprecation analyzer `info` in `lib/cores/cores.dart` | Resolve when the replacement package (`material_ui`) is acceptable (see `AMPM-012`). |

### Medium

| ID | Item | Notes |
|---|---|---|
| `AMPM-004` | Skip tonight or swap tonight's active for one day | Single-day override without editing the weekly schedule. |
| `AMPM-005` | Irritation mode (pause retinol and AHA for N days, then resume) | Keep gentle steps running while strong actives rest. |
| `AMPM-006` | Reminder snooze and a "Done" button on the notification | Notification actions so routine steps can be snoozed or marked done from the shade. |
| `AMPM-007` | Retinol ramp-up (start 1 night a week and raise gradually) | Schedule progression for users starting retinol. |
| `AMPM-008` | Opened date plus period-after-opening (PAO) for automatic expiry | Compute expiry date automatically from `openedDate` + PAO months (e.g. `6M`, `12M`). |
| `AMPM-009` | More actives with block/caution/tip levels per rule | Add azelaic acid, vitamin C, BHA, benzoyl peroxide, and tranexamic acid. |
| `AMPM-010` | Suggestions for gaps in the shelf | Surface actionable tips when essentials (e.g. moisturizer) are missing. |
| `AMPM-011` | Malay language support and accessibility checks | Bahasa Melayu localization plus large-font scaling and TalkBack verification. |
| `AMPM-012` | Dependency updates plus widget and integration tests | Keep packages current (including the `material_ui` analyzer notice) and expand test coverage beyond domain unit tests. |
| `AMPM-037` | Experience level setting for default weekly retinol and AHA nights | Sets default weekly nights for retinol and AHA based on experience level. |
| `AMPM-038` | Paste an ingredient list to auto-tick actives | Offline rule-based matching; no AI. |
| `AMPM-039` | Optional step notes on Routine and Today | Switchable off in Settings. |
| `AMPM-040` | Optional buffering setting for retinol nights | Configure retinol buffering guidance on retinol nights. |
| `AMPM-041` | Offline ingredient guide screen | Reuses `docs/ROUTINE_RULES.md` wording. |

### High

| ID | Item | Notes |
|---|---|---|
| `AMPM-013` | Skin diary with weekly photos and notes | Local-only photo timeline and notes stored on device. |
| `AMPM-014` | Replace Hive JSON strings with a typed database (Drift) | Schema-typed local SQLite with a safe one-time migration from `am_pm_local_cache`. |
| `AMPM-015` | Pair-by-pair conflict engine from a verified rules file | Data-driven compatibility matrix replacing hardcoded active rules. |
| `AMPM-016` | Routine templates | Presets such as minimal 3-step, barrier repair, and scar-focused routines. |
| `AMPM-017` | Product photos and an "empty product" counter | Attach local product images and track empties / repurchase history. |
| `AMPM-042` | Camera ingredient label scan with on-device text recognition | Local on-device OCR for scanning ingredient labels offline. |
| `AMPM-043` | Bundled offline product list for name autocomplete | Use an open dataset for offline autocomplete; check the license first. |

### XHigh

| ID | Item | Notes |
|---|---|---|
| `AMPM-018` | Gemini-assisted features (ingredient-label scan, plain-language explanations) | Needs API key handling or a small proxy, plus rule-engine validation of any output. |
| `AMPM-019` | Online product and ingredient lookup | Optional catalog lookup to prefill product details. |
| `AMPM-020` | Cloud sync and accounts | Cross-device sync; major shift from the current offline-only model. |
| `AMPM-021` | Weather/UV-based adjustments | Adjust AM/PM guidance based on local humidity or UV index. |
| `AMPM-022` | Google Play publishing | Store listing, Play Console account, policy compliance, and Play App Signing. |
| `AMPM-023` | iOS version | Re-add iOS host project, notifications, signing, and Apple developer setup. |

### Design and polish

| ID | Item | Notes |
|---|---|---|
| `AMPM-024` | Decide the visual design direction | Not decided yet; settle palette, typography, and component style before heavy polish. |
| `AMPM-025` | Motion and animation polish after the features settle | Respect Android's remove-animations setting and test on a real phone. |
| `AMPM-026` | Remove the 5 declared but unused Poppins font weights | Drop `Thin`, `ExtraLight`, `Light`, `ExtraBold`, and `Black` from `pubspec.yaml` and `assets/fonts/Poppins/`. |

## Not planned

| Item | Reason |
|---|---|
| Create or edit Samsung Modes & Routines from the app | No public way for an app to create routines was found; the home screen widget and the app's own notifications cover this need. |
| Warnings for shellfish-derived skincare ingredients | Declined by the owner. |
| AI detection of skin conditions from photos | Out of scope; accuracy and safety cannot be guaranteed. |

## Done

### Unreleased (tooling & docs)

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

- **Single analyzer `info` (`material_ui`):** `flutter analyze` reports one `info` in `lib/cores/cores.dart:3:1` recommending `package:material_ui/material_ui.dart`, which is not bundled in the Flutter SDK (tracked in `AMPM-012`).
- **5 unused Poppins font weights:** `Thin` (100), `ExtraLight` (200), `Light` (300), `ExtraBold` (800), and `Black` (900) are declared in `pubspec.yaml` and bundled in the APK though only weights `400`–`700` are used (see [Cleanup Report](docs/reports/CLEANUP_REPORT.md); tracked in `AMPM-026`).
- **Android only:** iOS, web, and desktop targets have been removed (tracked in `AMPM-023`).
- **On-device storage only (manual backups):** All data stays in local Hive storage with no automatic cloud sync; export a JSON backup from Settings before uninstalling or switching devices (see [README](README.md) and [Backup Format](docs/BACKUP_FORMAT.md)).
- **Old APKs in `dist/`:** `dist/` is git-ignored and accumulates previous builds; delete older APKs by hand.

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
| 2026-11-28 | Third-party AI-agent skill packs were tried and removed | They added 36 skills and a rules file, which cost too much agent quota and review effort; replaced with minimal local Ponytail rules (`55566c4`). |
| 2026-12-01 | Visual design direction is still undecided | Deferring visual overhaul (`AMPM-024`) until core features stabilize avoids redoing UI work. |
| 2026-12-01 | Ponytail skills and `AGENTS.md` are kept on disk for local use, gitignored and untracked. Other skills are installed only when the owner asks, one at a time. | Keeps repo history free of local agent tooling while preserving the local workflow and avoiding skill bloat. |
| 2026-12-02 | Home screen widget uses a native `AppWidgetProvider` + `MethodChannel` + `SharedPreferences` bridge instead of `home_widget` | `home_widget` 0.10.0 pulls in WorkManager/Glance, merging 3 disallowed permissions (`ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `FOREGROUND_SERVICE`) and a Flutter KGP deprecation warning; the native bridge adds zero dependencies and zero permissions. |

## Release status

- **Current version:** `1.4.1` (`1.4.1+10`)
- **Files in `dist/`** (git-ignored):
  - `dist/AM-PM-1.4.1-arm64.apk` — **install this on your arm64 phone**
  - `dist/AM-PM-1.1.2-arm64.apk` — old release (delete by hand)
  - `dist/AM-PM-1.1.1-arm64.apk` — old release (delete by hand)
  - `dist/AM-PM-1.1.0-arm64.apk` — old release (delete by hand)
  - `dist/AM-PM-1.0.1-arm64.apk` — old release (delete by hand)
  - `dist/AM-PM-1.0.1-x86_64.apk` — old emulator build (delete by hand)
  - `dist/AM-PM-1.0.0.apk` — old release (delete by hand)
- **Signing certificate SHA-256** (from [Release Guide](docs/RELEASE.md)):
  `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`
- **Install / upgrade command** (preserves local Hive data):
  ```powershell
  adb install -r dist\AM-PM-1.4.1-arm64.apk
  ```
- Full build and signature verification steps live in [docs/RELEASE.md](docs/RELEASE.md).

## How to update this board

- [ ] When a feature is finished, move its row to **Done** (under the target version) with the short commit hash and `YYYY-MM-DD` date.
- [ ] Update **Last updated**, **Current version**, **Current focus**, and the counts in **Status at a glance**.
- [ ] Add new ideas to **Backlog** using the next unused `AMPM-NNN` ID (never reuse an ID).
- [ ] Record any significant architectural, product, or process decision in the **Decisions log**.
