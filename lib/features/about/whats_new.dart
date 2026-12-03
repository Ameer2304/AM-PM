/// Short What's New bullets per semantic version (`x.y.z`), shown on the About screen.
/// Checked by `tool/release.ps1` and `test/features/about/about_test.dart`.
const Map<String, List<String>> kWhatsNewByVersion = {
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
