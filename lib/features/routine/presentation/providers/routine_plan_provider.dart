import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

final routinePlanProvider = Provider<RoutinePlan>((ref) {
  final products = ref.watch(skinCareProductProvider);
  final config = ref.watch(routineConfigProvider);
  return RoutinePlanner.generate(
    products,
    today: DateTime.now(),
    config: config,
  );
});
