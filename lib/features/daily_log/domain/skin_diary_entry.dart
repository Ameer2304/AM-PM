/// Fixed zone tags for local skin diary entries (`AMPM-013`).
const List<String> kSkinDiaryZones = [
  'Full face',
  'Forehead',
  'Cheeks',
  'Chin',
  'Nose',
  'Neck & chest',
];

/// Local-only skin diary entry storing an optional on-device photo path,
/// zone tags, and notes (`AMPM-013`). Never uploaded anywhere.
class SkinDiaryEntry {
  static const int maxEntries = 200;
  static const int maxNoteLength = 300;

  final String id;
  final DateTime date;
  final String? photoPath;
  final Set<String> zones;
  final String note;

  SkinDiaryEntry({
    required this.id,
    required DateTime date,
    String? photoPath,
    Iterable<String>? zones,
    String note = '',
  })  : date = DateTime(date.year, date.month, date.day),
        photoPath = (photoPath != null && photoPath.trim().isNotEmpty)
            ? photoPath.trim()
            : null,
        zones = Set<String>.unmodifiable(
          (zones ?? const <String>[]).where(kSkinDiaryZones.contains),
        ),
        note = _clampNote(note);

  static String _clampNote(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxNoteLength) return trimmed;
    return trimmed.substring(0, maxNoteLength);
  }

  List<String> get sortedZones => [
        for (final z in kSkinDiaryZones)
          if (zones.contains(z)) z,
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.millisecondsSinceEpoch,
        if (photoPath != null) 'photoPath': photoPath,
        if (zones.isNotEmpty) 'zones': sortedZones,
        if (note.isNotEmpty) 'note': note,
      };

  static SkinDiaryEntry? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final rawDate = raw['date'];
    if (id is! String || id.isEmpty || rawDate is! int) return null;
    final rawPhoto = raw['photoPath'];
    final rawZones = raw['zones'];
    final parsedZones = <String>[];
    if (rawZones is List) {
      for (final z in rawZones) {
        if (z is String && kSkinDiaryZones.contains(z)) parsedZones.add(z);
      }
    }
    final rawNote = raw['note'];
    return SkinDiaryEntry(
      id: id,
      date: DateTime.fromMillisecondsSinceEpoch(rawDate),
      photoPath: rawPhoto is String ? rawPhoto : null,
      zones: parsedZones,
      note: rawNote is String ? rawNote : '',
    );
  }
}
