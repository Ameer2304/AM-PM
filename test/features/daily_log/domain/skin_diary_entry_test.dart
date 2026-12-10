import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data = {};
  bool throwOnWrite = false;

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) throw StateError('Disk full');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

void main() {
  group('SkinDiaryEntry & SkinDiaryNotifier (AMPM-013)', () {
    test('normalizes date, trims/clamps note, filters zones, and round-trips JSON', () {
      final longNote = 'x' * (SkinDiaryEntry.maxNoteLength + 20);
      final entry = SkinDiaryEntry(
        id: 'd1',
        date: DateTime(2026, 12, 9, 21, 30),
        photoPath: '   ',
        zones: ['Chin', 'Unknown', 'Forehead'],
        note: '  $longNote  ',
      );

      expect(entry.date, DateTime(2026, 12, 9));
      expect(entry.photoPath, isNull);
      expect(entry.sortedZones, ['Forehead', 'Chin']);
      expect(entry.note.length, SkinDiaryEntry.maxNoteLength);

      final json = entry.toJson();
      expect(json.containsKey('photoPath'), isFalse);
      final parsed = SkinDiaryEntry.tryFromJson(json);
      expect(parsed, isNotNull);
      expect(parsed!.id, 'd1');
      expect(parsed.sortedZones, ['Forehead', 'Chin']);

      expect(SkinDiaryEntry.tryFromJson('bad'), isNull);
      expect(SkinDiaryEntry.tryFromJson({'id': '', 'date': 10}), isNull);
      expect(SkinDiaryEntry.tryFromJson({'id': 'x'}), isNull);
    });

    test('notifier adds, sorts newest first, deletes, and rolls back on write error', () async {
      final store = _FakeStore();
      final notifier = SkinDiaryNotifier(SessionManager(store: store));

      expect(
        await notifier.addEntry(
          SkinDiaryEntry(
            id: 'old',
            date: DateTime(2026, 12, 1),
            note: 'Day 1',
          ),
        ),
        isTrue,
      );
      expect(
        await notifier.addEntry(
          SkinDiaryEntry(
            id: 'new',
            date: DateTime(2026, 12, 9),
            note: 'Day 9',
          ),
        ),
        isTrue,
      );
      expect(notifier.state.map((e) => e.id).toList(), ['new', 'old']);
      expect(jsonDecode(store.data[skinDiaryStorageKey] as String), hasLength(2));

      store.throwOnWrite = true;
      expect(
        await notifier.deleteEntry('new'),
        isFalse,
      );
      expect(notifier.state.map((e) => e.id).toList(), ['new', 'old']);

      store.throwOnWrite = false;
      expect(await notifier.deleteEntry('new'), isTrue);
      expect(notifier.state.map((e) => e.id).toList(), ['old']);
    });
  });
}
