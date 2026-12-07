import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/ingredient_guide.dart';

const String ingredientNotesStorageKey = 'am_pm_ingredient_notes';

final ingredientNotesProvider =
    StateNotifierProvider<IngredientNotesNotifier, Map<String, String>>((ref) {
  return IngredientNotesNotifier(ref.read(sessionManagerProvider));
});

/// Persists optional user-written notes per [IngredientGuideEntry] in Hive
/// (`am_pm_ingredient_notes`), preserving corrupt payloads under
/// `am_pm_corrupt_ingredient_notes_<timestamp>`.
class IngredientNotesNotifier extends StateNotifier<Map<String, String>> {
  final SessionManager _sessionManager;

  IngredientNotesNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static Map<String, String> _loadInitial(SessionManager sessionManager) {
    final raw = sessionManager.getRaw(ingredientNotesStorageKey);
    if (raw == null) return const <String, String>{};
    try {
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final result = <String, String>{};
          for (final entry in decoded.entries) {
            final key = entry.key;
            final value = entry.value;
            if (key is! String || !kIngredientGuideIds.contains(key)) continue;
            if (value is! String) continue;
            final trimmed = value.trim();
            if (trimmed.isEmpty || trimmed.length > maxIngredientNoteLength) {
              continue;
            }
            result[key] = trimmed;
          }
          return Map<String, String>.unmodifiable(result);
        }
      }
      sessionManager.preserveCorruptValue(
        name: 'ingredient_notes',
        rawValue: raw,
      );
      return const <String, String>{};
    } catch (e) {
      AppLogger.logWarning(
        'Error loading ingredient notes: $e',
        tag: 'IngredientNotesNotifier',
      );
      sessionManager.preserveCorruptValue(
        name: 'ingredient_notes',
        rawValue: raw,
      );
      return const <String, String>{};
    }
  }

  Future<bool> setNote(String entryId, String raw) async {
    if (!kIngredientGuideIds.contains(entryId)) return false;
    final trimmed = raw.trim();
    if (trimmed.length > maxIngredientNoteLength) return false;
    final next = Map<String, String>.from(state);
    if (trimmed.isEmpty) {
      next.remove(entryId);
    } else {
      next[entryId] = trimmed;
    }
    try {
      if (next.isEmpty) {
        await _sessionManager.deleteStoredBuiltInType(ingredientNotesStorageKey);
      } else {
        await _sessionManager.storeBuiltInType(
          ingredientNotesStorageKey,
          jsonEncode(next),
        );
      }
      state = Map<String, String>.unmodifiable(next);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting ingredient notes: $e',
        tag: 'IngredientNotesNotifier',
      );
      return false;
    }
  }
}
