import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/ingredient_guide.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/ingredient_notes_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool failWrites = false;

  _FakeStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (failWrites) throw StateError('Simulated write failure');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    if (failWrites) throw StateError('Simulated delete failure');
    data.remove(key);
  }
}

void main() {
  group('IngredientGuideRules', () {
    test('contains all 5 tracked actives plus sunscreen and masks', () {
      expect(
        kIngredientGuideIds,
        containsAll([
          'retinol',
          'aha',
          'niacinamide',
          'alphaArbutin',
          'centella',
          'sunscreen',
          'masks',
        ]),
      );
    });

    test('search matches title, keywords, rule text, and user notes', () {
      expect(
        IngredientGuideRules.search('').length,
        kIngredientGuideEntries.length,
      );
      expect(
        IngredientGuideRules.search('retinoid').map((e) => e.id).toList(),
        ['retinol'],
      );
      expect(
        IngredientGuideRules.search('SPF').map((e) => e.id).toList(),
        ['sunscreen'],
      );
      expect(
        IngredientGuideRules.search(
          'pea-sized',
          userNotes: const {'retinol': 'Use pea-sized amount on dry skin'},
        ).map((e) => e.id).toList(),
        ['retinol'],
      );
      expect(IngredientGuideRules.search('nonexistent-xyz'), isEmpty);
    });

    test('normalizeNote trims, treats empty as null, and caps at 200 chars',
        () {
      expect(IngredientGuideRules.normalizeNote(null), isNull);
      expect(IngredientGuideRules.normalizeNote('   '), isNull);
      expect(IngredientGuideRules.normalizeNote('  gentle  '), 'gentle');
      expect(
        () => IngredientGuideRules.normalizeNote(
          'a' * (maxIngredientNoteLength + 1),
        ),
        throwsArgumentError,
      );
    });
  });

  group('IngredientNotesNotifier', () {
    test('persists, updates, and clears notes and deletes key when empty',
        () async {
      final store = _FakeStore();
      final notifier = IngredientNotesNotifier(SessionManager(store: store));
      expect(notifier.state, isEmpty);

      expect(await notifier.setNote('retinol', '  Start slow  '), isTrue);
      expect(notifier.state, {'retinol': 'Start slow'});
      expect(store.data.containsKey(ingredientNotesStorageKey), isTrue);

      // Reload from storage.
      final reloaded = IngredientNotesNotifier(SessionManager(store: store));
      expect(reloaded.state, {'retinol': 'Start slow'});

      // Clear deletes storage key.
      expect(await notifier.setNote('retinol', '   '), isTrue);
      expect(notifier.state, isEmpty);
      expect(store.data.containsKey(ingredientNotesStorageKey), isFalse);
    });

    test('rejects unknown entry ID or over-length note without mutating',
        () async {
      final store = _FakeStore();
      final notifier = IngredientNotesNotifier(SessionManager(store: store));
      expect(await notifier.setNote('unknown_id', 'hello'), isFalse);
      expect(
        await notifier.setNote('retinol', 'x' * (maxIngredientNoteLength + 1)),
        isFalse,
      );
      expect(notifier.state, isEmpty);
    });

    test('preserves corrupt payload on load and rolls back on write failure',
        () async {
      final store = _FakeStore({ingredientNotesStorageKey: 'not-json'});
      final notifier = IngredientNotesNotifier(SessionManager(store: store));
      expect(notifier.state, isEmpty);
      expect(
        store.data.keys.any((k) => k.startsWith('am_pm_corrupt_ingredient_notes_')),
        isTrue,
      );

      store.failWrites = true;
      expect(await notifier.setNote('aha', 'Once a week'), isFalse);
      expect(notifier.state, isEmpty);
    });
  });
}
