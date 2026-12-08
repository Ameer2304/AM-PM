import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/onboarding/domain/demo_data.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

/// First-run onboarding wizard (`AMPM-071`) letting users choose an experience
/// level preset (`AMPM-037`), optional reminder times, and either an empty
/// shelf or sample demo data.
class OnboardingWizardView extends ConsumerStatefulWidget {
  const OnboardingWizardView({super.key});

  @override
  ConsumerState<OnboardingWizardView> createState() =>
      _OnboardingWizardViewState();
}

class _OnboardingWizardViewState extends ConsumerState<OnboardingWizardView> {
  ExperienceLevel _level = ExperienceLevel.intermediate;
  bool _enableReminders = false;
  ReminderTime _morningTime = ReminderSettings.defaultMorningTime;
  ReminderTime _nightTime = ReminderSettings.defaultNightTime;
  bool _loadDemoData = false;
  bool _saving = false;

  Future<void> _pickTime({required bool isMorning}) async {
    final initial = isMorning ? _morningTime : _nightTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final next = ReminderTime(hour: picked.hour, minute: picked.minute);
      if (isMorning) {
        _morningTime = next;
      } else {
        _nightTime = next;
      }
    });
  }

  Future<void> _finish({bool skip = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final session = ref.read(sessionManagerProvider);
      if (!skip) {
        await ref
            .read(routineConfigProvider.notifier)
            .applyExperienceLevel(_level);
        final remNotifier = ref.read(reminderSettingsProvider.notifier);
        await remNotifier.setMorningTime(_morningTime);
        await remNotifier.setNightTime(_nightTime);
        if (_enableReminders) {
          await remNotifier.setMorningEnabled(true);
          await remNotifier.setNightEnabled(true);
        }
        if (_loadDemoData) {
          final productNotifier = ref.read(skinCareProductProvider.notifier);
          for (final item in buildDemoShelf()) {
            await productNotifier.addProduct(item);
          }
          await session.storeBool(demoModeActiveStorageKey, true);
        }
      }
      await session.storeBool(onboardingCompletedStorageKey, true);
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final morningLabel = TimeOfDay(
      hour: _morningTime.hour,
      minute: _morningTime.minute,
    ).format(context);
    final nightLabel = TimeOfDay(
      hour: _nightTime.hour,
      minute: _nightTime.minute,
    ).format(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Welcome to AM/PM',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => _finish(skip: true),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          24.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(
              '1. Experience level',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            6.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                for (final level in kExperienceLevelPresets.keys)
                  ChoiceChip(
                    label: Text(level.label),
                    selected: _level == level,
                    onSelected: (_) => setState(() => _level = level),
                  ),
              ],
            ),
            4.h.verticalSpace,
            const TextWidget(
              'Presets are app conventions to start from, not medical advice.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: Palette.text1,
            ),
            20.h.verticalSpace,
            TextWidget(
              '2. Daily reminders (optional)',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: TextWidget(
                'Enable Morning & Night reminders',
                fontSize: kfsTiny,
                fontWeight: w500,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              value: _enableReminders,
              activeTrackColor: Palette.primaryColor,
              onChanged: (v) => setState(() => _enableReminders = v),
            ),
            if (_enableReminders)
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickTime(isMorning: true),
                    icon: const Icon(Icons.wb_sunny_outlined, size: 16),
                    label: Text('Morning: $morningLabel'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickTime(isMorning: false),
                    icon: const Icon(Icons.nightlight_outlined, size: 16),
                    label: Text('Night: $nightLabel'),
                  ),
                ],
              ),
            20.h.verticalSpace,
            TextWidget(
              '3. Starting shelf',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: TextWidget(
                'Load sample demo shelf (6 products)',
                fontSize: kfsTiny,
                fontWeight: w500,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              subtitle: const TextWidget(
                'Try the app immediately. Demo data is flagged so it is never backed up without your confirmation.',
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: Palette.text1,
              ),
              value: _loadDemoData,
              activeTrackColor: Palette.primaryColor,
              onChanged: (v) => setState(() => _loadDemoData = v),
            ),
            24.h.verticalSpace,
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : () => _finish(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Palette.primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Get started'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
