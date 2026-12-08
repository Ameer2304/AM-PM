import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_template.dart';

const String routineTemplatesStorageKey = 'am_pm_routine_templates';

final routineTemplatesProvider =
    StateNotifierProvider<RoutineTemplatesNotifier, List<RoutineTemplate>>(
        (ref) {
  return RoutineTemplatesNotifier(ref.read(sessionManagerProvider));
});

/// Persists user-created custom routine templates (`AMPM-016`).
/// Built-in presets live in [RoutineTemplate.builtIns] and are never mutated.
class RoutineTemplatesNotifier extends StateNotifier<List<RoutineTemplate>> {
  final SessionManager _sessionManager;

  RoutineTemplatesNotifier(this._sessionManager) : super(const []) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(routineTemplatesStorageKey);
    if (raw == null) return;
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! List) {
        _sessionManager.preserveCorruptValue(
          name: 'routine_templates',
          rawValue: raw,
        );
        return;
      }
      final parsed = <RoutineTemplate>[];
      for (final item in decoded) {
        final t = RoutineTemplate.tryFromJson(item);
        if (t != null) parsed.add(t);
      }
      state = List<RoutineTemplate>.unmodifiable(parsed);
    } catch (e) {
      AppLogger.logWarning(
        'Error loading routine templates: $e',
        tag: 'RoutineTemplatesNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'routine_templates',
        rawValue: raw,
      );
    }
  }

  Future<bool> _persist(List<RoutineTemplate> next) async {
    try {
      await _sessionManager.storeBuiltInType(
        routineTemplatesStorageKey,
        jsonEncode(next.map((t) => t.toJson()).toList()),
      );
      state = List<RoutineTemplate>.unmodifiable(next);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error saving routine templates: $e',
        tag: 'RoutineTemplatesNotifier',
      );
      return false;
    }
  }

  Future<bool> saveTemplate({
    required String name,
    required RoutineConfig config,
    String description = '',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || state.length >= RoutineTemplate.maxCustomTemplates) {
      return false;
    }
    final template = RoutineTemplate(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: trimmed.length > RoutineTemplate.maxNameLength
          ? trimmed.substring(0, RoutineTemplate.maxNameLength)
          : trimmed,
      description: description.trim(),
      config: config,
      isBuiltIn: false,
    );
    return _persist([template, ...state]);
  }

  Future<bool> duplicateTemplate(RoutineTemplate source) async {
    if (state.length >= RoutineTemplate.maxCustomTemplates) return false;
    final copy = source.duplicate(
      newId: DateTime.now().microsecondsSinceEpoch.toString(),
    );
    return _persist([copy, ...state]);
  }

  Future<bool> renameTemplate(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return false;
    final next = [
      for (final t in state)
        if (t.id == id)
          RoutineTemplate(
            id: t.id,
            name: trimmed.length > RoutineTemplate.maxNameLength
                ? trimmed.substring(0, RoutineTemplate.maxNameLength)
                : trimmed,
            description: t.description,
            config: t.config,
          )
        else
          t,
    ];
    return _persist(next);
  }

  Future<bool> deleteTemplate(String id) async {
    return _persist(state.where((t) => t.id != id).toList());
  }
}
