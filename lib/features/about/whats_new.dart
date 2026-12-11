/// Short What's New bullets per semantic version (`x.y.z`), shown on the About screen.
/// Checked by `tool/release.ps1` and `test/features/about/about_test.dart`.
const Map<String, List<String>> kWhatsNewByVersion = {
  '1.20.1': [
    'Disabled Android Auto Backup and device-to-device transfer so all app data, keys, and photos stay strictly on-device.',
    'Moved picked product and skin diary photos into durable app storage (resized and EXIF-stripped) with automatic startup migration and missing-photo placeholders.',
    'Added thumbnail decoding caps across Shelf, Add product, and Skin diary to reduce memory use.',
    'Hardened backup validation caps, full-field equality checks, and safe boolean storage reads.',
  ],
  '1.20.0': [
    'Optional Weather & UV guidance on Today powered by Open-Meteo (CC BY 4.0) for a chosen city—no GPS or location permission required.',
    'Migrated core UI imports to official material_ui with zero flutter analyze issues.',
    'Updated file_picker, permission_handler, and flutter_lints while keeping the exact six APK permissions.',
    'Expanded interactive widget flow tests across Today, Shelf, Routine, History, and Settings.',
  ],
  '1.19.0': [
    'Optional Gemini assist in Settings > Online features using your own Google AI Studio API key (encrypted locally, excluded from backups).',
    'Explain ingredients: sends only your chosen INCI list after preview confirmation and shows plain-language one-line summaries.',
    'Scan label: resizes and JPEG re-encodes one chosen label photo (EXIF removed) after preview, then lets you review and tap Use to prefill the form.',
    'First-use consent dialog, Gemini assist off switch, and full offline core unchanged when no key is set or online features are off.',
  ],
  '1.18.0': [
    'Optional online product lookup ("Find online" in Add/Edit product) powered by Open Beauty Facts over HTTPS.',
    'Tapping a match prefills the product name and runs the same offline INCI active detection so you review before saving.',
    'New Settings > Online features toggle (default ON) lets you turn off online lookup anytime while keeping the full offline core working.',
    'Strict HTTPS-only networking (no cleartext traffic, 10 s timeout, 1 MB cap) with zero background requests, accounts, or analytics.',
  ],
  '1.17.1': [
    'Material Design 3 Expressive refresh with tonal palettes, rounded 20dp/28dp cards & sheets, pill buttons, and native M3 navigation bar.',
    'Reduced-motion support via AmPmMotion respecting Android "Remove animations" across navigation, Today checklist transitions, and expandable cards.',
    'Accessibility & layout polish: scrollable Empty quick-action sheet and cleaner 2.0× text scaling in Skin diary.',
    'Hardening pass expanding unit and 2.0× widget test coverage across 1.15–1.17 features.',
  ],
  '1.17.0': [
    'Smarter routines: pair-by-pair active compatibility matrix with evidence levels & sources, retinol ramp-up, routine templates, travel mode with carry-on volume checks, weekday pinning & step-order locks, and body/targeted zone routines (neck & chest, back, lips).',
    'Upgraded Shelf: offline product catalog autocomplete, paste-ingredients INCI parser, "What if I buy this?" checker & wishlist, routine gap analyzer, stored PAO months, local product photos, Empty quick actions & counter, and Add expiry to calendar.',
    'Today & History: Tonight decision card with owned shelf alternatives, descriptive Check-in patterns card, and a local-only Skin diary with photos, zone tags, notes, and before/after comparison slider.',
    'Reminders, widgets & appearance: Weekend times, quiet hours, follow-up nudges, sunscreen reapply & evening streak prompts, Streak & Expiring soon home widgets, Quick Settings tile & launcher shortcuts, onboarding wizard with demo mode, diagnostic logs, and pure-black AMOLED dark mode + accent color picker.',
  ],
  '1.16.0': [
    'Optional active concentration field (up to 20 chars, e.g. "0.5%", "10%") in Add/Edit product and Shelf cards (display-only; routine, widget, and reminders unchanged), saved and validated in offline JSON backups.',
    'Collapsible Monthly report card on History showing Morning vs. Night logged days, Mon–Sun completion breakdown, most and least used shelf products, and upcoming expiries in the next 30 days.',
    'New offline Settings > Ingredient guide screen with searchable routine rules (Retinol, AHA, Niacinamide, Alpha arbutin, Centella, Sunscreen, Masks) and your own personal notes per entry.',
  ],
  '1.15.0': [
    'Optional product lifecycle status (Active, Finished, Paused) in Add/Edit product with Shelf filter chips and status tags for non-Active items (display and filtering only; routine unchanged).',
    'Optional purchase price (with a customizable Currency label in Settings, default RM) and purchase date on products, shown small and secondary on Shelf cards.',
    'New Settings > Ingredients to avoid list (up to 20 entries, 40 chars each) with a neutral informational match note when adding or editing matching product names or notes, plus Clear avoid list confirmation.',
    'Offline JSON backups now save, validate, and restore product status, price, purchase date, and the avoid list while staying compatible with older backups.',
  ],
  '1.14.0': [
    'Optional per-product wait time (0 to 10 minutes) in Add/Edit product with an in-app Start timer countdown and one-shot vibration on Today.',
    'Optional "Trying this product" switch in Add/Edit product showing a display-only Testing chip on the Shelf card.',
    'Optional daily skin check-in tags (Calm, Oily, Dry, Irritated, Breakout, Dull) on Today (hidden in Minimal mode) and shown in History day detail.',
    'Offline JSON backups now save, validate, and restore wait times, testing flags, and daily skin check-ins while staying compatible with older backups.',
  ],
  '1.13.0': [
    'Optional skip reason tags (Tired, Irritated skin, Travelling, Out of product, Forgot, Other) on skipped routines in Today, shown in History day detail with a neutral monthly skip count.',
    'Optional 1 to 5 star rating per product on the Shelf card and Add/Edit form without changing routine order, widget text, or reminders.',
    'Optional Minimal mode switch in Settings > Routine to show only the current routine and a big Done button on Today, turned off by Reset to defaults.',
    'Offline JSON backups now save, validate, and restore skip reasons and product ratings while staying compatible with older backups.',
  ],
  '1.12.0': [
    'Optional short step notes (up to 80 characters) on products in the Add/Edit form, shown beneath each product name on Routine and Today.',
    'Step notes are display-only and keep routine order, step counts, home widget text, and reminder notifications unchanged.',
    'Offline JSON backups now save, validate, and restore product step notes while staying compatible with older backups.',
  ],
  '1.11.0': [
    'Experience level presets (Beginner, Intermediate, Advanced) in Settings > Routine to quickly set weekly Retinol, AHA, and Mask nights.',
    'Optional Retinol buffering switch in Settings > Routine to place Moisturizer before Retinol on retinol nights across Routine, Today, preview, widget, reminders, and shared plans.',
    'Offline JSON backups now save and restore the retinol buffering setting while staying compatible with older backups.',
  ],
  '1.10.0': [
    'Preview any date up to 60 days ahead from the Routine tab without changing your live schedule.',
    'Collapsible Actives overview on Shelf showing ingredient counts, duplicates, and weekly exposure.',
    'Added this About & What\'s New screen in Settings.',
  ],
};

/// Returns the What's New bullets for [version] (accepts `'x.y.z'` or `'x.y.z+n'`).
List<String> whatsNewForVersion(String version) {
  final semantic = version.split('+').first.trim();
  return kWhatsNewByVersion[semantic] ??
      kWhatsNewByVersion[version.trim()] ??
      const <String>[];
}
