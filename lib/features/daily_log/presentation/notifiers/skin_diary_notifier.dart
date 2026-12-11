import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';

const String skinDiaryStorageKey = 'am_pm_skin_diary';

final skinDiaryProvider =
    StateNotifierProvider<SkinDiaryNotifier, List<SkinDiaryEntry>>((ref) {
  return SkinDiaryNotifier(
    ref.read(sessionManagerProvider),
    photoStorage: ref.read(photoStorageServiceProvider),
  );
});

/// Persists local-only skin diary entries (`AMPM-013`) in Hive.
class SkinDiaryNotifier extends StateNotifier<List<SkinDiaryEntry>> {
  final SessionManager _sessionManager;
  final PhotoStorageService _photoStorage;

  SkinDiaryNotifier(
    this._sessionManager, {
    PhotoStorageService? photoStorage,
  })  : _photoStorage = photoStorage ?? PhotoStorageService(),
        super(const []) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(skinDiaryStorageKey);
    if (raw == null) return;
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! List) {
        _sessionManager.preserveCorruptValue(name: 'skin_diary', rawValue: raw);
        return;
      }
      final items = <SkinDiaryEntry>[];
      for (final entry in decoded) {
        final parsed = SkinDiaryEntry.tryFromJson(entry);
        if (parsed != null) items.add(parsed);
      }
      items.sort((a, b) => b.date.compareTo(a.date));
      state = List<SkinDiaryEntry>.unmodifiable(items);
    } catch (e) {
      AppLogger.logWarning(
        'Error loading skin diary: $e',
        tag: 'SkinDiaryNotifier',
      );
      _sessionManager.preserveCorruptValue(name: 'skin_diary', rawValue: raw);
    }
  }

  Future<bool> _persist(List<SkinDiaryEntry> next) async {
    final sorted = [...next]..sort((a, b) => b.date.compareTo(a.date));
    try {
      await _sessionManager.storeBuiltInType(
        skinDiaryStorageKey,
        jsonEncode(sorted.map((e) => e.toJson()).toList()),
      );
      state = List<SkinDiaryEntry>.unmodifiable(sorted);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error saving skin diary: $e',
        tag: 'SkinDiaryNotifier',
      );
      return false;
    }
  }

  Future<bool> addEntry(SkinDiaryEntry entry) async {
    if (state.length >= SkinDiaryEntry.maxEntries) return false;
    return _persist([entry, ...state]);
  }

  Future<bool> deleteEntry(String id) async {
    SkinDiaryEntry? removed;
    for (final entry in state) {
      if (entry.id == id) {
        removed = entry;
        break;
      }
    }
    final next = state.where((e) => e.id != id).toList();
    final saved = await _persist(next);
    if (saved && removed?.photoPath != null) {
      await _photoStorage.deleteIfManaged(
        removed!.photoPath,
        stillReferenced: next.map((e) => e.photoPath),
      );
    }
    return saved;
  }

  /// Atomically updates migrated `photoPath` values on matching diary entries,
  /// preserving state if Hive persistence fails.
  Future<bool> applyPhotoMigration(Map<String, String?> photoUpdates) async {
    if (photoUpdates.isEmpty) return true;
    final next = [
      for (final entry in state)
        if (photoUpdates.containsKey(entry.id))
          SkinDiaryEntry(
            id: entry.id,
            date: entry.date,
            photoPath: photoUpdates[entry.id],
            zones: entry.zones,
            note: entry.note,
          )
        else
          entry,
    ];
    return _persist(next);
  }
}
