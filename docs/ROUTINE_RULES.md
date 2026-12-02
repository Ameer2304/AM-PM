# Routine Rules

`RoutineEngine.generate` (`lib/features/routine/domain/routine_engine.dart`) is pure Dart logic (no Flutter imports) that converts the current shelf (`List<SkinCareProduct>`) into a deterministic Monday–Sunday `RoutinePlan` on demand. Plans are never saved to disk; they are recomputed whenever the shelf changes.

> **General guidelines notice:** These rules reflect common, conservative skincare layering and active-separation guidelines for personal organization. They are not medical or dermatological advice.

## Configuration Knobs & Limits (`RoutineConfig`)

Users can adjust weekly counts in **Settings -> Routine** (persisted under `am_pm_routine_config`, with a **Reset to defaults** action). The Settings steppers and `RoutineEngine` enforce the following rules and limits:

| Parameter | Default | Settings Range | Effective Engine Limit | Meaning |
|---|---|---|---|---|
| `retinolNightsPerWeek` (`retinolNights`) | `2` | `0..7` | `0..3` (or `0` if no retinol products) | Number of PM routines per week assigned to a retinol product. |
| `ahaNightsPerWeek` (`ahaNights`) | `1` | `0..7` | `0..3` (or `0` if no AHA products) | Number of PM routines per week assigned to an AHA product. |
| `maskNightsPerWeek` (`maskNights`) | `1` | `0..7` | `0..restWeekdays.length` (or `0` if no mask products) | Number of non-strong-active nights assigned to masks. |

- **Combined strong-night limit (blocked in Settings & Backup):** Because Retinol and AHA never share a night, `retinolNights + ahaNights <= 7`. Increments that would exceed 7 are blocked with an inline message.
- **Soft irritation note (non-blocking):** Settings shows a soft note when `retinolNights > 4` or `ahaNights > 3`: *"Higher frequency can irritate skin. Start low and increase slowly."*
- **Existing `RoutineEngine` clamp:** `RoutineEngine.generate` currently clamps both `retinolNightsPerWeek` and `ahaNightsPerWeek` to `0..3` (at most 6 strong nights per week total) and clamps `maskNightsPerWeek` to the remaining rest nights (`7 - actualRetinolNights - actualAhaNights`). The one-line live preview in Settings reads directly from the generated `RoutinePlan`, so it always reflects the actual scheduled nights.

## Rules Applied by `RoutineEngine`

1. **Deterministic ordering:** All input products are sorted by `product.id` ascending before processing. Within any layering slot that has multiple products, order is also by `product.id` ascending.
2. **Expired products excluded:** If a product has an `expiryDate` whose local calendar day is strictly before `today`'s calendar day, it is left out of every AM and PM routine and emits a `RoutineWarningCode.expiredProduct` warning. Products expiring *on* `today` are still included.
3. **Layering order:**
   - **Morning (AM):** `Cleanser` -> `Toner` -> `Serum` -> `Treatment` -> `Moisturizer` -> `Sunscreen`
   - **Night (PM):** `Cleanser` -> `Mask` -> `Toner` -> `Serum` -> `Treatment` -> `Moisturizer`
4. **Sunscreen is AM-only and always last:** Any product with `ProductType.sunscreen` is always placed in the AM routine (at the end) and never appears in PM, regardless of its `useTime`.
5. **Strong actives (Retinol and AHA) are PM-only:**
   - Any product whose `actives` set contains `ActiveIngredient.retinol` or `ActiveIngredient.aha` is never placed in AM.
   - If its `useTime` is `UseTime.am` or `UseTime.both`, it is moved to PM-only and emits `RoutineWarningCode.strongActiveMovedToNight`.
   - If a single product contains **both** Retinol and AHA, it is treated as a Retinol product and emits `RoutineWarningCode.retinolAndAhaInSameProduct`.
   - On its scheduled night, the strong-active product is placed in the **Treatment** layering slot (after Serums, before Moisturizer) regardless of its declared `ProductType` (for example, an AHA Toner is placed in the Treatment position on AHA nights).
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
10. **Mask nights:** Products with `ProductType.mask` (and no Retinol/AHA) are PM-only and scheduled on the first `maskNightsPerWeek` **rest nights** (weekdays without Retinol or AHA), placed directly after Cleanser.
11. **Night labels (`pmLabel`):**
    - `"Retinol night"` — weekday has a Retinol product scheduled.
    - `"AHA night"` — weekday has an AHA product scheduled.
    - `"Mask night"` — weekday is a rest night assigned to masks.
    - `"Rest night"` — all other nights.

## Warnings (`RoutineWarningCode`)

| Code | Trigger Condition | Message |
|---|---|---|
| `expiredProduct` | `expiryDate` calendar day is before `today`. | `<name> is expired and was excluded from your routine.` |
| `retinolAndAhaInSameProduct` | A valid product lists both `retinol` and `aha`. | `<name> contains both Retinol and AHA; treating it as a Retinol product.` |
| `strongActiveMovedToNight` | A valid Retinol or AHA product has `useTime` set to `am` or `both`. | `<name> contains a strong active and was moved to PM only.` |
| `multipleSunscreens` | More than 1 non-expired sunscreen in AM. | `Multiple sunscreens are scheduled in the AM routine.` |
| `multipleCleansers` | More than 1 non-expired cleanser in AM, PM, or both. | `Multiple cleansers are scheduled in the AM [and PM / PM] routine(s).` |
| `missingSunscreen` | 0 non-expired sunscreens scheduled in AM. | `Add a sunscreen: it matters for dark marks` |
| `missingCleanser` | 0 non-expired cleansers on the shelf. | `No cleanser on your shelf.` |
| `missingMoisturizer` | 0 non-expired moisturizers on the shelf. | `No moisturizer on your shelf.` |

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
