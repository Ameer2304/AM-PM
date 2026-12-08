import 'package:am_pm/features/routine/domain/routine_models.dart';

/// Built-in or user-saved routine schedule template (`AMPM-016`).
class RoutineTemplate {
  static const int maxCustomTemplates = 20;
  static const int maxNameLength = 40;

  final String id;
  final String name;
  final String description;
  final RoutineConfig config;
  final bool isBuiltIn;

  const RoutineTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.config,
    this.isBuiltIn = false,
  });

  static const List<RoutineTemplate> builtIns = [
    RoutineTemplate(
      id: 'preset_minimal',
      name: 'Minimal 3-step',
      description: 'Cleanser, moisturizer, and daily SPF with 0 active nights.',
      config: RoutineConfig(
        retinolNightsPerWeek: 0,
        ahaNightsPerWeek: 0,
        maskNightsPerWeek: 0,
        bufferRetinol: false,
      ),
      isBuiltIn: true,
    ),
    RoutineTemplate(
      id: 'preset_barrier',
      name: 'Barrier repair',
      description: 'Zero strong actives with 1 soothing mask night per week.',
      config: RoutineConfig(
        retinolNightsPerWeek: 0,
        ahaNightsPerWeek: 0,
        maskNightsPerWeek: 1,
        bufferRetinol: false,
      ),
      isBuiltIn: true,
    ),
    RoutineTemplate(
      id: 'preset_scar_focused',
      name: 'Scar & tone focused',
      description:
          '2 buffered retinol nights, 1 AHA night, and 1 mask night per week.',
      config: RoutineConfig(
        retinolNightsPerWeek: 2,
        ahaNightsPerWeek: 1,
        maskNightsPerWeek: 1,
        bufferRetinol: true,
      ),
      isBuiltIn: true,
    ),
  ];

  RoutineTemplate duplicate({required String newId, String? newName}) =>
      RoutineTemplate(
        id: newId,
        name: (newName ?? '$name (copy)').trim(),
        description: description,
        config: config,
        isBuiltIn: false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'config': config.toJson(),
      };

  static RoutineTemplate? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final description = raw['description'];
    final rawConfig = raw['config'];
    if (id is! String || id.isEmpty || name is! String || name.trim().isEmpty) {
      return null;
    }
    if (rawConfig is! Map) return null;
    final config = RoutineConfig.tryFromJson(
      Map<String, dynamic>.from(rawConfig),
    );
    if (config == null) return null;
    return RoutineTemplate(
      id: id,
      name: name.trim(),
      description: description is String ? description.trim() : '',
      config: config,
      isBuiltIn: false,
    );
  }
}
