# Routine Rules

`RoutineEngine.generate` (`lib/features/routine/domain/routine_engine.dart`) is pure Dart logic (no Flutter imports) that converts the current shelf (`List<SkinCareProduct>`) and `RoutineConfig` into a deterministic Monday–Sunday `RoutinePlan` on demand. Plans are never saved to disk; `routinePlanProvider` recomputes them whenever the shelf or `RoutineConfig` changes, and when invalidated at local midnight.

> **General guidelines notice:** These rules reflect common, conservative skincare layering and active-separation guidelines for personal organization. They are not medical or dermatological advice.

## Configuration Knobs & Limits (`RoutineConfig`)

Users can adjust weekly counts in **Settings -> Routine** (persisted under `am_pm_routine_config`, with a **Reset to defaults** action). Settings, `RoutineConfig` validation, `BackupCodec`, and `RoutineEngine` all share the same limits defined on `RoutineConfig`:

| Parameter | Default | Allowed Range | Effective Engine Behavior | Meaning |
|---|---|---|---|---|
| `retinolNightsPerWeek` (`retinolNights`) | `2` | `0..3` | `0..3` (or `0` if no retinol products) | Number of PM routines per week assigned to a retinol product. |
| `ahaNightsPerWeek` (`ahaNights`) | `1` | `0..3` | `0..3` (or `0` if no AHA products) | Number of PM routines per week assigned to an AHA product. |
| `maskNightsPerWeek` (`maskNights`) | `1` | `0..(7 - retinol - AHA)` | `0..restWeekdays.length` (or `0` if no mask products) | Number of non-strong-active nights assigned to masks. |

- **Dynamic mask ceiling:** Masks only schedule on rest nights (`7 - retinolNights - ahaNights`). Raising retinol or AHA automatically shrinks the Mask stepper ceiling and clamps the stored mask value down if needed.
- **Soft irritation note (non-blocking):** When retinol or AHA is set to `3`, Settings shows: *"3 nights a week is the maximum. Higher frequency can irritate skin. Increase slowly."*
- **Live preview:** The preview line in Settings reads directly from the generated `RoutinePlan` (`routinePlanProvider`), showing scheduled strong nights (retinol + AHA) and mask nights.

## Rules Applied by `RoutineEngine`

1. **Deterministic ordering:** All input products are sorted by `product.id` ascending before processing. Within any layering slot that has multiple products, order is also by `product.id` ascending.
2. **Expired products excluded:** If a product has an `expiryDate` whose local calendar day is strictly before `today`'s calendar day, it is left out of every AM and PM routine and emits a `RoutineWarningCode.expiredProduct` warning. Products expiring *on* `today` are still included.
3. **Layering order:**
   - **Morning (AM):** `Cleanser` -> `Toner` -> `Serum` -> `Treatment` -> `Moisturizer` -> `Sunscreen`
   - **Night (PM):** `Cleanser` -> `Mask` -> `Toner` -> `Serum` -> `Treatment` -> `Moisturizer`
4. **Sunscreen is AM-only and always last:** Any product with `ProductType.sunscreen` is always placed in the AM routine (at the end) and never appears in PM, regardless of its `useTime`. This check runs before strong-active classification, so a sunscreen stays AM-only even if strong actives are ticked.
5. **Strong actives (Retinol and AHA) are PM-only:**
   - Any non-sunscreen product whose `actives` set contains `ActiveIngredient.retinol` or `ActiveIngredient.aha` is never placed in AM. This check runs before `ProductType.mask`, so a mask containing Retinol or AHA is scheduled as a strong active in the Treatment slot rather than as a rest-night mask.
   - If its `useTime` is `UseTime.am` or `UseTime.both`, it is moved to PM-only and emits `RoutineWarningCode.strongActiveMovedToNight`.
   - If a single product contains **both** Retinol and AHA, it is treated as a Retinol product and emits `RoutineWarningCode.retinolAndAhaInSameProduct`.
   - On its scheduled night, the strong-active product is placed in the **Treatment** layering slot (after Serums, before Moisturizer) regardless of its declared `ProductType` (for example, an AHA Toner is placed in the Treatment position on AHA nights). If a non-strong Treatment product is also in PM, both are ordered by `product.id` ascending.
6. **Never Retinol and AHA on the same night:** Each strong-active night gets at most one strong-active ingredient—either Retinol or AHA, never both.
7. **Even spreading across the week (`(k * 7) ~/ S`):**
   - Let `S = retinolNights + ahaNights` (where `retinolNights` and `ahaNights` are each clamped to `0..3` when their pools are non-empty).
   - For `k = 0 .. S - 1`, the assigned weekday (1 = Mon .. 7 = Sun) is:
     ```dart
     weekday = ((k * 7) ~/ S) + 1;
     ```
   - Slots alternate between Retinol and AHA starting with Retinol (falling back to whichever pool still has remaining nights).
   - For the default config (`retinolNights = 2`, `ahaNights = 1`, `S = 3`):
     - `k = 0` -> `((0 * 7) ~/ 3) + 1 = 1` (Monday: **Retinol night**)
     - `k = 1` -> `((1 * 7) ~/ 3) + 1 = 3` (Wednesday: **AHA night**)
     - `k = 2` -> `((2 * 7) ~/ 3) + 1 = 5` (Friday: **Retinol night**)
8. **Rotation of multiple strong-active products:** If the shelf contains more than one Retinol product (or more than one AHA product), they rotate round-robin in `id` order across that active's scheduled nights (`products[index % products.length]`).
9. **Daily non-strong products:** Products without Retinol/AHA (including `Niacinamide`, `Alpha arbutin`, `Centella`, or no actives) that are not sunscreens or masks appear every day according to `useTime` (`am`, `pm`, or `both`).
10. **Mask nights:** Products with `ProductType.mask` (and no Retinol/AHA) are PM-only and scheduled on the first `maskNightsPerWeek` **rest nights** (weekdays without Retinol or AHA), placed directly after Cleanser. If the shelf has multiple non-strong masks, all of them are scheduled together on each mask night in `product.id` ascending order (masks do not rotate round-robin).
11. **Night labels (`pmLabel`):**
    - `"Retinol night"` — weekday has a Retinol product scheduled.
    - `"AHA night"` — weekday has an AHA product scheduled.
    - `"Mask night"` — weekday is a rest night assigned to masks.
    - `"Rest night"` — all other nights.

## Warnings Decision Table (`RoutineWarningCode`)

`RoutineEngine.generate` collects non-fatal `RoutineWarning` items in the table below. On an empty shelf, the engine still emits the three `missing*` warnings, but the Routine tab hides the warning card while `products.isEmpty` and shows the empty-shelf prompt instead.

| Warning (`RoutineWarningCode`) | Trigger | Exact Message | Shown Where |
|---|---|---|---|
| `expiredProduct` | `expiryDate` local calendar day is strictly before `today`. | `<name> is expired and was excluded from your routine.` | Routine tab top warning card (also shown as an `Expired` chip on Shelf product cards) |
| `retinolAndAhaInSameProduct` | A valid non-sunscreen product lists both `retinol` and `aha`. | `<name> contains both Retinol and AHA; treating it as a Retinol product.` | Routine tab top warning card |
| `strongActiveMovedToNight` | A valid non-sunscreen Retinol or AHA product has `useTime` set to `am` or `both`. | `<name> contains a strong active and was moved to PM only.` | Routine tab top warning card |
| `multipleSunscreens` | More than 1 non-expired sunscreen in AM. | `Multiple sunscreens are scheduled in the AM routine.` | Routine tab top warning card |
| `multipleCleansers` | More than 1 non-expired, non-strong cleanser in AM, PM, or both. | `Multiple cleansers are scheduled in the AM [and PM / PM] routine(s).` | Routine tab top warning card |
| `missingSunscreen` | 0 non-expired sunscreens scheduled in AM. | `Add a sunscreen: it matters for dark marks` | Routine tab top warning card |
| `missingCleanser` | 0 non-expired cleansers on the shelf (including strong-active cleansers). | `No cleanser on your shelf.` | Routine tab top warning card |
| `missingMoisturizer` | 0 non-expired moisturizers on the shelf (including strong-active moisturizers). | `No moisturizer on your shelf.` | Routine tab top warning card |

Related non-engine notices shown elsewhere in the UI:
- **Shelf (`Expires soon` chip):** Shown on a product card when `expiryDate` is `0..30` calendar days from today (`lib/features/track_product/presentation/ui/views/track_product_view.dart`).
- **Settings (max frequency note):** Shown inline under the Routine steppers when `retinolNightsPerWeek == 3` or `ahaNightsPerWeek == 3` (`lib/features/reminders/presentation/views/reminders_view.dart`).

## Single-Day Overrides (AMPM-004)

`DayOverrideResolver` (`lib/features/routine/domain/day_override.dart`) applies per-date, per-slot (`morning` or `night`) overrides for **today only** without changing `RoutinePlan` or `RoutineConfig`:

- **Skip today's / tonight's active (`skip_active`):** Removes strong actives (Retinol/AHA) and non-strong masks for that slot today while keeping all gentle daily steps in normal layering order; for Night, `pmLabel` becomes `"Rest night"`. Only offered when the planned slot contains a removable active or mask.
- **Skip this routine (`skip_slot`):** Clears that slot's effective steps for today. Skipped slots are neutral (never break streaks, recorded as `"Skipped by you"` in History) and suppress today's reminder for that slot.
- **Swap tonight (`swap_rest`, `swap_retinol`, `swap_aha`, `swap_mask`):** Night-only; rebuilds today's PM steps directly via `RoutineEngine.buildPmSteps` so every engine rule stays enforced (expired products excluded, Retinol and AHA never combined, PM layering order preserved, applicable PM warnings kept). Swapping to the planned night type clears the override; if a swapped strong-active or mask product is later removed or expires, the resolver safely falls back to `"Rest night"`.
- **Undo:** Removes the slot override immediately and restores the planned weekly routine (and today's reminder if its time has not passed). Overrides are pruned automatically after 60 days on load.

## Irritation Mode & Gentle Restart (AMPM-005)

`IrritationModeResolver` (`lib/features/routine/domain/irritation_mode.dart`) filters the planned `DayRoutine` for a persisted `IrritationMode` window without changing `RoutineEngine` rules, `RoutineConfig`, or the weekly `RoutinePlan` (which remains visible on the Routine tab):

- **Active recovery phase (`startDate..endDate`, inclusive):**
  - Removes all Retinol and AHA steps (including cleansers, toners, serums, treatments, or masks with `retinol` or `aha`) from both AM and PM while keeping all gentle daily steps in the engine's exact layering order.
  - Morning (`AM`) always keeps `ProductType.sunscreen` (even if strong actives were ticked on it).
  - Night (`PM`) shows as **`"Recovery night"`**.
  - Strong-night swaps (`swap_retinol`, `swap_aha`) are omitted from Swap tonight and dropped when starting Irritation Mode.
- **7-day gentle restart (`endDate + 1 .. endDate + 7`, default ON):**
  - Scans the 7-day window chronologically and keeps at most the **first** planned Retinol night and **first** planned AHA night in that week.
  - Every subsequent Retinol or AHA night in that 7-day window is capped to **`"Rest night"`** (retaining gentle steps in normal layering order), without shifting any other weekday.
- **Precedence (`IrritationModeResolver.resolveEffectiveDay`):** Applies `IrritationModeResolver.applyToDay` first and `DayOverrideResolver.apply` second (suppressing strong swaps while active), so skipping a slot or swapping to `Mask night` / `Rest night` still works during recovery or gentle restart.
- **End early / Expiry:** Ending early sets `endedEarly = true`, immediately restoring planned routines and reminders; after `effectiveEndDate`, the mode becomes inactive and is cleared automatically on reload or midnight refresh.

## Future-Date Preview (AMPM-076)

`previewRoutineFor` (`lib/features/routine/domain/routine_date_preview.dart`) computes a read-only preview for any date in `today..today+60 days` (`clampPreviewDate`) without modifying the live schedule, storage, reminders, or widget:

- **Fresh engine pass for target date:** Calls `RoutineEngine.generate(shelf, today: previewDate, config: config)`, so products expiring strictly before `previewDate` are excluded on that date.
- **Expiry notices:** Collects `"<Name> expires before this date"` (or `"<Name> expires on this date"`) for any shelf product with `expiryDate <= previewDate`.
- **Irritation mode & gentle restart:** Resolves `IrritationModeResolver.resolveEffectiveDay` for `previewDate` and flags `irritationModeApplies` (`"Irritation mode applies on this date"`) whenever `previewDate` falls inside an active Irritation Mode or its 7-day gentle-restart window.
- **Today-only overrides:** Applies today's `DaySlotOverrides` only when `previewDate == today` (so previewing today matches the Today tab's effective routine); ignores today's overrides on all other dates.

## Sample 6-Product Shelf Example

Given the 6-product sample shelf:

| Product | Type | Use Time | Actives |
|---|---|---|---|
| Gentle Cleanser | Cleanser | Both | — |
| AHA Toner | Toner | PM | AHA |
| Retinol Night Treatment | Treatment | PM | Retinol |
| Niacinamide Serum | Serum | Both | Niacinamide |
| Centella Moisturizer | Moisturizer | Both | Centella |
| Daily Sunscreen | Sunscreen | AM | — |

With default `RoutineConfig` (`retinolNightsPerWeek = 2`, `ahaNightsPerWeek = 1`, `maskNightsPerWeek = 1`), `RoutineEngine.generate` produces **0 warnings** and:

| Day | Night Label | Morning (AM) | Night (PM) |
|---|---|---|---|
| **Mon** | Retinol night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Retinol Night Treatment -> Centella Moisturizer |
| **Tue** | Rest night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer |
| **Wed** | AHA night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> AHA Toner -> Centella Moisturizer |
| **Thu** | Rest night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer |
| **Fri** | Retinol night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Retinol Night Treatment -> Centella Moisturizer |
| **Sat** | Rest night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer |
| **Sun** | Rest night | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer -> Daily Sunscreen | Gentle Cleanser -> Niacinamide Serum -> Centella Moisturizer |

*(If a non-strong Mask product is also on the shelf, Tuesday becomes **Mask night** with the mask placed right after Gentle Cleanser.)*
