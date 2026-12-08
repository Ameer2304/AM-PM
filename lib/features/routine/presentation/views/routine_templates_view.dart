import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_template.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_templates_notifier.dart';

/// Built-in and custom routine templates screen (`AMPM-016`).
class RoutineTemplatesView extends ConsumerWidget {
  const RoutineTemplatesView({super.key});

  String _summaryFor(RoutineConfig c) =>
      'Retinol ${c.retinolNightsPerWeek}/wk · AHA ${c.ahaNightsPerWeek}/wk · Mask ${c.maskNightsPerWeek}/wk'
      '${c.bufferRetinol ? ' · Buffered' : ''}';

  Future<void> _saveCurrentDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const TextWidget(
          'Save current routine',
          fontWeight: w600,
          fontSize: kfsMedium,
        ),
        content: TextField(
          controller: controller,
          maxLength: RoutineTemplate.maxNameLength,
          decoration: const InputDecoration(
            labelText: 'Template name',
            hintText: 'e.g. Winter gentle plan',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final config = ref.read(routineConfigProvider);
    final ok = await ref
        .read(routineTemplatesProvider.notifier)
        .saveTemplate(name: name, config: config);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Template saved.' : 'Could not save template.'),
        ),
      );
    }
  }

  Future<void> _applyTemplate(
    BuildContext context,
    WidgetRef ref,
    RoutineTemplate template,
  ) async {
    final notifier = ref.read(routineConfigProvider.notifier);
    final ok = await notifier.applyConfig(template.config);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Applied "${template.name}".'
              : 'Could not apply template.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom = ref.watch(routineTemplatesProvider);
    final templatesNotifier = ref.read(routineTemplatesProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Routine templates',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        actions: [
          IconButton(
            tooltip: 'Save current routine as template',
            icon: Icon(
              Icons.add,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: () => _saveCurrentDialog(context, ref),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          28.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TextWidget(
              'Presets are app conventions to start from, not medical advice.',
              fontSize: kfsVeryTiny,
              textColor: Palette.text1,
            ),
            12.h.verticalSpace,
            TextWidget(
              'Presets',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            8.h.verticalSpace,
            for (final t in RoutineTemplate.builtIns)
              _TemplateCard(
                template: t,
                summary: _summaryFor(t.config),
                isDark: isDark,
                onApply: () => _applyTemplate(context, ref, t),
                onDuplicate: () => templatesNotifier.duplicateTemplate(t),
              ),
            16.h.verticalSpace,
            TextWidget(
              'My templates (${custom.length})',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            8.h.verticalSpace,
            if (custom.isEmpty)
              const TextWidget(
                'No custom templates yet. Tap + above to save your current routine.',
                fontSize: kfsTiny,
                textColor: Palette.text1,
              )
            else
              for (final t in custom)
                _TemplateCard(
                  template: t,
                  summary: _summaryFor(t.config),
                  isDark: isDark,
                  onApply: () => _applyTemplate(context, ref, t),
                  onDuplicate: () => templatesNotifier.duplicateTemplate(t),
                  onDelete: () => templatesNotifier.deleteTemplate(t.id),
                ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final RoutineTemplate template;
  final String summary;
  final bool isDark;
  final VoidCallback onApply;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  const _TemplateCard({
    required this.template,
    required this.summary,
    required this.isDark,
    required this.onApply,
    required this.onDuplicate,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(
            template.name,
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          if (template.description.isNotEmpty) ...[
            2.h.verticalSpace,
            TextWidget(
              template.description,
              fontSize: kfsVeryTiny,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
          4.h.verticalSpace,
          TextWidget(
            summary,
            fontSize: kfsVeryTiny,
            fontWeight: w500,
            textColor: Palette.primaryColor,
          ),
          8.h.verticalSpace,
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              OutlinedButton(
                onPressed: onApply,
                child: const Text('Apply'),
              ),
              TextButton(
                onPressed: onDuplicate,
                child: const Text('Duplicate'),
              ),
              if (onDelete != null)
                TextButton(
                  onPressed: onDelete,
                  child: const Text('Delete'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
