import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/about/about_view.dart';
import 'package:am_pm/features/gemini/presentation/widgets/gemini_settings_section.dart';
import 'package:am_pm/features/weather/presentation/widgets/weather_settings_section.dart';
import 'package:am_pm/features/onboarding/domain/demo_data.dart';
import 'package:am_pm/features/onboarding/presentation/onboarding_wizard_view.dart';
import 'package:am_pm/features/backup/backup.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/retinol_ramp_up.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/minimal_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/retinol_ramp_up_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/routine/presentation/views/routine_templates_view.dart';
import 'package:am_pm/features/routine/presentation/views/travel_mode_view.dart';
import 'package:am_pm/features/routine/presentation/widgets/irritation_mode_sheet.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/currency_label_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/avoid_list_view.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/ingredient_guide_view.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';

class RemindersView extends ConsumerStatefulWidget {
  const RemindersView({super.key});

  @override
  ConsumerState<RemindersView> createState() => _RemindersViewState();
}

class _RemindersViewState extends ConsumerState<RemindersView> {
  bool _backupBusy = false;

  Future<void> _pickTime({
    required BuildContext context,
    required ReminderTime initial,
    required Future<bool> Function(ReminderTime) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked != null) {
      final ok = await onPicked(
        ReminderTime(hour: picked.hour, minute: picked.minute),
      );
      if (!ok) {
        Toast.showSaveErrorToast();
      }
    }
  }

  Future<void> _runSave(Future<bool> Function() action) async {
    final ok = await action();
    if (!ok) {
      Toast.showSaveErrorToast();
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showPermissionDeniedMessage(BuildContext context) {
    _showSnackBar('Notification permission is required to enable reminders.');
  }

  Future<void> _onExportBackup() async {
    if (_backupBusy) return;
    final isDemo = ref
            .read(sessionManagerProvider)
            .getBool(demoModeActiveStorageKey) ??
        false;
    if (isDemo) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const TextWidget(
            'Demo data is active',
            fontWeight: w600,
            fontSize: kfsMedium,
          ),
          content: const TextWidget(
            'Your shelf currently includes sample demo products. Export them into this backup anyway?',
            fontSize: kfsTiny,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Export anyway'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _backupBusy = true);
    try {
      await ref.read(backupServiceProvider).exportBackup();
    } catch (e) {
      AppLogger.logError('Export backup failed: $e', tag: 'Backup');
      _showSnackBar('Could not export backup');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _onExportHistoryCsv() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    try {
      final result = await ref.read(backupServiceProvider).exportHistoryCsv();
      if (result == null) {
        Toast.showWarningToast(message: 'No history to export yet.');
      }
    } catch (e) {
      AppLogger.logError('Export history CSV failed: $e', tag: 'Backup');
      Toast.showSaveErrorToast();
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _onOpenNotificationSettings() async {
    try {
      final openedChannel = await ref
          .read(homeWidgetServiceProvider)
          .openNotificationChannelSettings(
            channelId: LocalNotificationService.routineReminderChannelId,
            channelName: LocalNotificationService.routineReminderChannelName,
            channelDescription:
                LocalNotificationService.routineReminderChannelDescription,
          );
      if (openedChannel) return;
      final openedApp = await openAppSettings();
      if (!openedApp) {
        Toast.showWarningToast(
          message: 'Could not open notification settings.',
        );
      }
    } catch (e) {
      AppLogger.logWarning(
        'Failed to open notification settings: $e',
        tag: 'RemindersView',
      );
      Toast.showWarningToast(
        message: 'Could not open notification settings.',
      );
    }
  }

  Future<void> _onRestoreBackup() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    try {
      final result =
          await ref.read(backupServiceProvider).pickAndDecodeBackup();
      if (result == null || !mounted) return;

      switch (result) {
        case BackupDecodeError(:final failure):
          _showSnackBar(failure.userMessage);
          return;
        case BackupDecodeSuccess(:final data):
          final confirmed = await _confirmRestore(data);
          if (confirmed != true || !mounted) return;
          final status =
              await ref.read(backupServiceProvider).applyBackup(data);
          switch (status) {
            case BackupRestoreStatus.success:
              _showSnackBar('Backup restored');
            case BackupRestoreStatus.successNotificationsDenied:
              _showSnackBar(
                'Backup restored. Reminders will not appear until notifications are allowed.',
              );
            case BackupRestoreStatus.failedRolledBack:
              _showSnackBar('Restore failed. Your existing data was kept.');
          }
      }
    } catch (e) {
      AppLogger.logError('Restore backup failed: $e', tag: 'Backup');
      _showSnackBar('The file is damaged');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<bool?> _confirmRestore(BackupData data) {
    final productCount = data.products.length;
    final dayCount = data.dailyLogs.length;
    final remindersOn = data.reminderSettings.morningEnabled ||
        data.reminderSettings.nightEnabled;
    final summary =
        '$productCount ${productCount == 1 ? 'product' : 'products'}, '
        '$dayCount ${dayCount == 1 ? 'day' : 'days'} of history, '
        'reminders ${remindersOn ? 'on' : 'off'}';

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const TextWidget(
          'Restore backup?',
          fontWeight: w600,
          fontSize: kfsMedium,
        ),
        content: TextWidget(
          '$summary.\n\nThis will replace your current shelf, history, routine settings, reminder settings, and theme.',
          fontSize: kfsTiny,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
  }

  Future<void> _onEditCurrencyLabel(String currentLabel) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _CurrencyLabelDialog(initialValue: currentLabel),
    );
    if (result != null) {
      await _runSave(
        () => ref.read(currencyLabelProvider.notifier).setCurrencyLabel(result),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(reminderSettingsProvider);
    final notifier = ref.read(reminderSettingsProvider.notifier);
    final routineConfig = ref.watch(routineConfigProvider);
    final routineConfigNotifier = ref.read(routineConfigProvider.notifier);
    final minimalMode = ref.watch(minimalModeProvider);
    final minimalModeNotifier = ref.read(minimalModeProvider.notifier);
    final routinePlan = ref.watch(routinePlanProvider);
    final irritationMode = ref.watch(irritationModeProvider);
    final retinolRampUp = ref.watch(retinolRampUpProvider);
    final retinolRampUpNotifier = ref.read(retinolRampUpProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);
    final themeNotifier = ref.read(themeModeProvider.notifier);
    final themeOptions = ref.watch(themeOptionsProvider);
    final themeOptionsNotifier = ref.read(themeOptionsProvider.notifier);
    final onlineFeatures = ref.watch(onlineFeaturesProvider);
    final onlineFeaturesNotifier = ref.read(onlineFeaturesProvider.notifier);
    final currencyLabel = ref.watch(currencyLabelProvider);
    final avoidList = ref.watch(avoidListProvider);
    final lastBackup = ref.watch(lastBackupProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = IrritationMode.calendarDate(DateTime.now());

    final morningFormatted = TimeOfDay(
      hour: settings.morningTime.hour,
      minute: settings.morningTime.minute,
    ).format(context);
    final nightFormatted = TimeOfDay(
      hour: settings.nightTime.hour,
      minute: settings.nightTime.minute,
    ).format(context);
    final spfReapplyFormatted = TimeOfDay(
      hour: settings.sunscreenReapplyTime.hour,
      minute: settings.sunscreenReapplyTime.minute,
    ).format(context);
    final streakReminderFormatted = TimeOfDay(
      hour: settings.streakReminderTime.hour,
      minute: settings.streakReminderTime.minute,
    ).format(context);
    final weekendMorningFormatted = TimeOfDay(
      hour: settings.weekendMorningTime.hour,
      minute: settings.weekendMorningTime.minute,
    ).format(context);
    final weekendNightFormatted = TimeOfDay(
      hour: settings.weekendNightTime.hour,
      minute: settings.weekendNightTime.minute,
    ).format(context);
    final quietStartFormatted = TimeOfDay(
      hour: settings.quietHoursStart.hour,
      minute: settings.quietHoursStart.minute,
    ).format(context);
    final quietEndFormatted = TimeOfDay(
      hour: settings.quietHoursEnd.hour,
      minute: settings.quietHoursEnd.minute,
    ).format(context);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.white : Palette.text2,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: TextWidget(
          'Settings',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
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
              'Reminders',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            10.h.verticalSpace,
            _ReminderSlotCard(
              title: 'Morning',
              icon: Icons.wb_sunny_outlined,
              timeLabel: morningFormatted,
              enabled: settings.morningEnabled,
              isDark: isDark,
              onToggle: (value) async {
                final result = await notifier.setMorningEnabled(value);
                if (!context.mounted) return;
                switch (result) {
                  case ReminderToggleResult.saved:
                    break;
                  case ReminderToggleResult.permissionDenied:
                    _showPermissionDeniedMessage(context);
                  case ReminderToggleResult.saveFailed:
                    Toast.showSaveErrorToast();
                }
              },
              onTapTime: () => _pickTime(
                context: context,
                initial: settings.morningTime,
                onPicked: notifier.setMorningTime,
              ),
            ),
            14.h.verticalSpace,
            _ReminderSlotCard(
              title: 'Night',
              icon: Icons.nightlight_outlined,
              timeLabel: nightFormatted,
              enabled: settings.nightEnabled,
              isDark: isDark,
              onToggle: (value) async {
                final result = await notifier.setNightEnabled(value);
                if (!context.mounted) return;
                switch (result) {
                  case ReminderToggleResult.saved:
                    break;
                  case ReminderToggleResult.permissionDenied:
                    _showPermissionDeniedMessage(context);
                  case ReminderToggleResult.saveFailed:
                    Toast.showSaveErrorToast();
                }
              },
              onTapTime: () => _pickTime(
                context: context,
                initial: settings.nightTime,
                onPicked: notifier.setNightTime,
              ),
            ),
            14.h.verticalSpace,
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.h),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_paused_outlined,
                    size: 20,
                    color: Palette.primaryColor,
                  ),
                  8.w.horizontalSpace,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          'Follow-up nudge',
                          fontSize: kfsTiny,
                          fontWeight: w600,
                          textColor: isDark ? Colors.white : Palette.text2,
                        ),
                        2.h.verticalSpace,
                        TextWidget(
                          'Remind again 30 minutes later if a slot is still unchecked.',
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: isDark ? Colors.white70 : Palette.text1,
                        ),
                      ],
                    ),
                  ),
                  8.w.horizontalSpace,
                  Switch(
                    value: settings.followUpEnabled,
                    activeTrackColor: Palette.primaryColor,
                    onChanged: (value) =>
                        _runSave(() => notifier.setFollowUpEnabled(value)),
                  ),
                ],
              ),
            ),
            14.h.verticalSpace,
            _ReminderSlotCard(
              title: 'Sunscreen reapply',
              icon: Icons.wb_twilight_outlined,
              timeLabel: spfReapplyFormatted,
              enabled: settings.sunscreenReapplyEnabled,
              isDark: isDark,
              onToggle: (value) async {
                final result =
                    await notifier.setSunscreenReapplyEnabled(value);
                if (!context.mounted) return;
                switch (result) {
                  case ReminderToggleResult.saved:
                    break;
                  case ReminderToggleResult.permissionDenied:
                    _showPermissionDeniedMessage(context);
                  case ReminderToggleResult.saveFailed:
                    Toast.showSaveErrorToast();
                }
              },
              onTapTime: () => _pickTime(
                context: context,
                initial: settings.sunscreenReapplyTime,
                onPicked: notifier.setSunscreenReapplyTime,
              ),
            ),
            14.h.verticalSpace,
            _ReminderSlotCard(
              title: 'Evening streak check-in',
              icon: Icons.local_fire_department_outlined,
              timeLabel: streakReminderFormatted,
              enabled: settings.streakReminderEnabled,
              isDark: isDark,
              onToggle: (value) async {
                final result = await notifier.setStreakReminderEnabled(value);
                if (!context.mounted) return;
                switch (result) {
                  case ReminderToggleResult.saved:
                    break;
                  case ReminderToggleResult.permissionDenied:
                    _showPermissionDeniedMessage(context);
                  case ReminderToggleResult.saveFailed:
                    Toast.showSaveErrorToast();
                }
              },
              onTapTime: () => _pickTime(
                context: context,
                initial: settings.streakReminderTime,
                onPicked: notifier.setStreakReminderTime,
              ),
            ),
            14.h.verticalSpace,
            _DualTimeSwitchCard(
              icon: Icons.weekend_outlined,
              title: 'Weekend times',
              subtitle: 'Use separate Morning and Night times on Sat & Sun.',
              enabled: settings.weekendTimesEnabled,
              firstLabel: 'Morning',
              firstTimeLabel: weekendMorningFormatted,
              secondLabel: 'Night',
              secondTimeLabel: weekendNightFormatted,
              isDark: isDark,
              onToggle: (value) =>
                  _runSave(() => notifier.setWeekendTimesEnabled(value)),
              onTapFirstTime: () => _pickTime(
                context: context,
                initial: settings.weekendMorningTime,
                onPicked: notifier.setWeekendMorningTime,
              ),
              onTapSecondTime: () => _pickTime(
                context: context,
                initial: settings.weekendNightTime,
                onPicked: notifier.setWeekendNightTime,
              ),
            ),
            14.h.verticalSpace,
            _DualTimeSwitchCard(
              icon: Icons.bedtime_outlined,
              title: 'Quiet hours',
              subtitle: 'Defer reminders until quiet hours end.',
              enabled: settings.quietHoursEnabled,
              firstLabel: 'Start',
              firstTimeLabel: quietStartFormatted,
              secondLabel: 'End',
              secondTimeLabel: quietEndFormatted,
              isDark: isDark,
              onToggle: (value) =>
                  _runSave(() => notifier.setQuietHoursEnabled(value)),
              onTapFirstTime: () => _pickTime(
                context: context,
                initial: settings.quietHoursStart,
                onPicked: notifier.setQuietHoursStart,
              ),
              onTapSecondTime: () => _pickTime(
                context: context,
                initial: settings.quietHoursEnd,
                onPicked: notifier.setQuietHoursEnd,
              ),
            ),
            14.h.verticalSpace,
            _PauseRemindersCard(
              pausedUntil:
                  settings.isPausedOn(DateTime.now()) ? settings.pausedUntil : null,
              isDark: isDark,
              onPauseDays: (days) =>
                  _runSave(() => notifier.pauseForDays(days)),
              onResume: () => _runSave(notifier.resumeReminders),
            ),
            14.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.notifications_active_outlined,
              title: 'Notification sound and vibration',
              subtitle: 'Change alert sound or vibration in system settings',
              isDark: isDark,
              onTap: _onOpenNotificationSettings,
            ),
            14.h.verticalSpace,
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.h),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    "If reminders arrive late on Samsung phones, set this app's battery usage to Unrestricted.",
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  10.h.verticalSpace,
                  OutlinedButton(
                    onPressed: () {
                      openAppSettings();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Palette.primaryColor,
                      side: const BorderSide(color: Palette.primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Open app settings'),
                  ),
                ],
              ),
            ),
            24.h.verticalSpace,
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8.w,
                children: [
                  TextWidget(
                    'Routine',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  TextButton(
                    onPressed: (routineConfig.isDefault && !minimalMode)
                        ? null
                        : () => _runSave(() async {
                              final configOk =
                                  await routineConfigNotifier.resetToDefaults();
                              final minimalOk =
                                  await minimalModeNotifier.resetToDefault();
                              return configOk && minimalOk;
                            }),
                    style: TextButton.styleFrom(
                      foregroundColor: Palette.primaryColor,
                      padding: EdgeInsets.symmetric(horizontal: 8.w),
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Reset to defaults'),
                  ),
                ],
              ),
            ),
            10.h.verticalSpace,
            _RoutineConfigCard(
              config: routineConfig,
              plan: routinePlan,
              minimalMode: minimalMode,
              isDark: isDark,
              onSelectExperienceLevel: (level) => _runSave(
                () => routineConfigNotifier.applyExperienceLevel(level),
              ),
              onChangeRetinol: (v) =>
                  _runSave(() => routineConfigNotifier.setRetinolNights(v)),
              onChangeAha: (v) =>
                  _runSave(() => routineConfigNotifier.setAhaNights(v)),
              onChangeMask: (v) =>
                  _runSave(() => routineConfigNotifier.setMaskNights(v)),
              onToggleBufferRetinol: (v) =>
                  _runSave(() => routineConfigNotifier.setBufferRetinol(v)),
              onToggleMinimalMode: (v) =>
                  _runSave(() => minimalModeNotifier.setMinimalMode(v)),
            ),
            14.h.verticalSpace,
            _RetinolRampUpCard(
              rampUp: retinolRampUp,
              today: today,
              isDark: isDark,
              onStart: () async {
                final ok = await retinolRampUpNotifier.start(today);
                if (!ok) {
                  Toast.showSaveErrorToast();
                  return;
                }
                await _runSave(
                  () => routineConfigNotifier.setRetinolNights(
                    RetinolRampUp.minStepNights,
                  ),
                );
              },
              onConfirmStepUp: () async {
                final next = await retinolRampUpNotifier.confirmStepUp(today);
                if (next == null) {
                  Toast.showSaveErrorToast();
                  return;
                }
                await _runSave(
                  () => routineConfigNotifier.setRetinolNights(next),
                );
              },
              onStop: () => _runSave(retinolRampUpNotifier.stop),
            ),
            14.h.verticalSpace,
            _IrritationModeRowCard(
              mode: irritationMode,
              today: today,
              isDark: isDark,
              onStartOrChange: () => showIrritationModeSheet(
                context: context,
                ref: ref,
                today: today,
              ),
              onEndEarly: () => endIrritationModeWithUiEffects(
                ref: ref,
                today: today,
              ),
            ),
            24.h.verticalSpace,
            TextWidget(
              'Shelf',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            10.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.payments_outlined,
              title: 'Currency label',
              subtitle: 'Shown on Shelf prices: $currencyLabel',
              isDark: isDark,
              onTap: () => _onEditCurrencyLabel(currencyLabel),
            ),
            14.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.list_alt_outlined,
              title: 'Ingredients to avoid',
              subtitle: avoidList.isEmpty
                  ? 'Flag matching names or notes on product forms'
                  : '${avoidList.length} ${avoidList.length == 1 ? 'entry' : 'entries'} saved',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AvoidListView(),
                  ),
                );
              },
            ),
            24.h.verticalSpace,
            TextWidget(
              'Appearance',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            10.h.verticalSpace,
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.h),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Theme',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  10.h.verticalSpace,
                  _ThemeModeSelector(
                    selected: themeMode,
                    isDark: isDark,
                    onSelected: (mode) =>
                        _runSave(() => themeNotifier.toggleTheme(mode)),
                  ),
                  14.h.verticalSpace,
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              'Pure-black AMOLED dark mode',
                              fontSize: kfsTiny,
                              fontWeight: w500,
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                            2.h.verticalSpace,
                            TextWidget(
                              'Uses true black backgrounds when dark mode is active.',
                              fontSize: kfsVeryTiny,
                              fontWeight: w400,
                              textColor:
                                  isDark ? Colors.white70 : Palette.text1,
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: themeOptions.amoledDark,
                        activeTrackColor: themeOptions.accent.color,
                        onChanged: (enabled) => _runSave(
                          () => themeOptionsNotifier.setAmoledDark(enabled),
                        ),
                      ),
                    ],
                  ),
                  14.h.verticalSpace,
                  TextWidget(
                    'Accent color',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: [
                      for (final option in AccentPalette.values)
                        ChoiceChip(
                          avatar: CircleAvatar(
                            radius: 7,
                            backgroundColor: option.color,
                          ),
                          label: TextWidget(
                            option.label,
                            fontSize: kfsVeryTiny,
                            fontWeight: themeOptions.accent == option
                                ? w600
                                : w400,
                            textColor: themeOptions.accent == option
                                ? option.color
                                : (isDark ? Colors.white : Palette.text2),
                          ),
                          selected: themeOptions.accent == option,
                          showCheckmark: false,
                          selectedColor:
                              option.color.withValues(alpha: 0.16),
                          side: BorderSide(
                            color: themeOptions.accent == option
                                ? option.color
                                : Colors.transparent,
                          ),
                          onSelected: (_) => _runSave(
                            () => themeOptionsNotifier.setAccent(option),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            24.h.verticalSpace,
            TextWidget(
              'Online features',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            10.h.verticalSpace,
            _OnlineFeaturesCard(
              enabled: onlineFeatures,
              isDark: isDark,
              onToggle: (v) =>
                  _runSave(() => onlineFeaturesNotifier.setEnabled(v)),
            ),
            12.h.verticalSpace,
            GeminiSettingsSection(isDark: isDark),
            12.h.verticalSpace,
            WeatherSettingsSection(isDark: isDark),
            24.h.verticalSpace,
            TextWidget(
              'Backup',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            10.h.verticalSpace,
            _BackupCard(
              lastBackup: lastBackup,
              busy: _backupBusy,
              isDark: isDark,
              onExport: _onExportBackup,
              onRestore: _onRestoreBackup,
              onExportCsv: _onExportHistoryCsv,
            ),
            24.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.menu_book_outlined,
              title: 'Ingredient guide',
              subtitle: 'Offline routine rules and your personal notes',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const IngredientGuideView(),
                  ),
                );
              },
            ),
            12.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.layers_outlined,
              title: 'Routine templates',
              subtitle: 'Apply presets or save and duplicate your own schedules',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RoutineTemplatesView(),
                  ),
                );
              },
            ),
            12.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.luggage_outlined,
              title: 'Travel mode',
              subtitle: 'Lighter essential routine and carry-on volume check',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TravelModeView(),
                  ),
                );
              },
            ),
            12.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.auto_fix_high_outlined,
              title: 'Setup wizard & demo data',
              subtitle: 'Pick experience level, reminder times, or sample shelf',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const OnboardingWizardView(),
                  ),
                );
              },
            ),
            14.h.verticalSpace,
            _SettingsNavRowCard(
              icon: Icons.info_outline,
              title: 'About',
              subtitle: 'Version $kAppVersion, privacy summary, and what\'s new',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AboutView(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsNavRowCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;
  final VoidCallback onTap;

  const _SettingsNavRowCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? Palette.text2 : Palette.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Palette.darkGrey : Palette.borderColor,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: Palette.primaryColor,
              ),
              10.w.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      title,
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    2.h.verticalSpace,
                    TextWidget(
                      subtitle,
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: isDark ? Colors.white70 : Palette.text1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackupCard extends StatelessWidget {
  final DateTime? lastBackup;
  final bool busy;
  final bool isDark;
  final VoidCallback onExport;
  final VoidCallback onRestore;
  final VoidCallback onExportCsv;

  const _BackupCard({
    required this.lastBackup,
    required this.busy,
    required this.isDark,
    required this.onExport,
    required this.onRestore,
    required this.onExportCsv,
  });

  @override
  Widget build(BuildContext context) {
    final lastBackupLabel = lastBackup == null
        ? 'Never'
        : '${DateFormat('d MMM yyyy').format(lastBackup!)}, '
            '${TimeOfDay.fromDateTime(lastBackup!).format(context)}';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: busy ? null : onExport,
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: const Text('Export backup'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Palette.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.symmetric(vertical: 12.h),
              ),
            ),
          ),
          10.h.verticalSpace,
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: busy ? null : onRestore,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Restore from backup'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Palette.primaryColor,
                side: const BorderSide(color: Palette.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.symmetric(vertical: 12.h),
              ),
            ),
          ),
          10.h.verticalSpace,
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: busy ? null : onExportCsv,
              icon: const Icon(Icons.table_chart_outlined, size: 18),
              label: const Text('Export history as CSV'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Palette.primaryColor,
                side: const BorderSide(color: Palette.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.symmetric(vertical: 12.h),
              ),
            ),
          ),
          10.h.verticalSpace,
          TextWidget(
            'Last backup: $lastBackupLabel',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
          6.h.verticalSpace,
          TextWidget(
            'Android Auto Backup is disabled. To move phones, export a JSON backup here (photos are not included in backups).',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
        ],
      ),
    );
  }
}

class _ThemeModeSelector extends StatelessWidget {
  final ThemeMode selected;
  final bool isDark;
  final ValueChanged<ThemeMode> onSelected;

  const _ThemeModeSelector({
    required this.selected,
    required this.isDark,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    const options = [
      (ThemeMode.system, 'System'),
      (ThemeMode.light, 'Light'),
      (ThemeMode.dark, 'Dark'),
    ];

    return Row(
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) 8.w.horizontalSpace,
          Expanded(
            child: _ThemeOptionButton(
              label: options[i].$2,
              selected: selected == options[i].$1,
              isDark: isDark,
              onTap: () => onSelected(options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemeOptionButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeOptionButton({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Palette.primaryColor
          : (isDark ? Palette.grey : Palette.backgroundColor),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 4.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? Palette.primaryColor
                  : (isDark ? Palette.darkGrey : Palette.borderColor),
            ),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: TextWidget(
              label,
              fontSize: kfsTiny,
              fontWeight: selected ? w600 : w500,
              textColor: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : Palette.text2),
              maxLines: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReminderSlotCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String timeLabel;
  final bool enabled;
  final bool isDark;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTapTime;

  const _ReminderSlotCard({
    required this.title,
    required this.icon,
    required this.timeLabel,
    required this.enabled,
    required this.isDark,
    required this.onToggle,
    required this.onTapTime,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 22,
            color: Palette.primaryColor,
          ),
          12.w.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(
                  title,
                  fontSize: kfsMedium,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
                4.h.verticalSpace,
                InkWell(
                  onTap: onTapTime,
                  borderRadius: BorderRadius.circular(6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 4.h),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: TextWidget(
                              timeLabel,
                              fontSize: kfsTiny,
                              fontWeight: w500,
                              textColor: Palette.primaryColor,
                            ),
                          ),
                          4.w.horizontalSpace,
                          const Icon(
                            Icons.schedule,
                            size: 16,
                            color: Palette.primaryColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: enabled,
            onChanged: onToggle,
            activeTrackColor: Palette.primaryColor,
            activeThumbColor: Colors.white,
          ),
        ],
      ),
    );
  }
}

class _PauseRemindersCard extends StatelessWidget {
  final DateTime? pausedUntil;
  final bool isDark;
  final ValueChanged<int> onPauseDays;
  final VoidCallback onResume;

  static const List<int> _dayChoices = [1, 3, 7, 14];

  const _PauseRemindersCard({
    required this.pausedUntil,
    required this.isDark,
    required this.onPauseDays,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    final isPaused = pausedUntil != null;
    final pausedUntilLabel = isPaused
        ? 'Paused until ${DateFormat('d MMM yyyy').format(pausedUntil!)}'
        : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPaused
              ? Palette.primaryColor.withValues(alpha: isDark ? 0.6 : 0.45)
              : (isDark ? Palette.darkGrey : Palette.borderColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pause_circle_outline,
                size: 20,
                color: Palette.primaryColor,
              ),
              8.w.horizontalSpace,
              Expanded(
                child: TextWidget(
                  'Pause reminders',
                  fontSize: kfsMedium,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
              ),
            ],
          ),
          8.h.verticalSpace,
          if (isPaused) ...[
            TextWidget(
              pausedUntilLabel!,
              fontSize: kfsTiny,
              fontWeight: w500,
              textColor: isDark ? Colors.white70 : Palette.text2,
            ),
            10.h.verticalSpace,
            OutlinedButton(
              onPressed: onResume,
              style: OutlinedButton.styleFrom(
                foregroundColor: Palette.primaryColor,
                side: const BorderSide(color: Palette.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Resume'),
            ),
          ] else ...[
            TextWidget(
              'Skip reminders for a few days without breaking your streak.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
            10.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final days in _dayChoices)
                  OutlinedButton(
                    onPressed: () => onPauseDays(days),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          isDark ? Colors.white : Palette.text2,
                      side: BorderSide(
                        color: isDark ? Palette.darkGrey : Palette.borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 8.h,
                      ),
                    ),
                    child: Text('$days ${days == 1 ? 'day' : 'days'}'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RoutineConfigCard extends StatelessWidget {
  final RoutineConfig config;
  final RoutinePlan plan;
  final bool minimalMode;
  final bool isDark;
  final ValueChanged<ExperienceLevel> onSelectExperienceLevel;
  final ValueChanged<int> onChangeRetinol;
  final ValueChanged<int> onChangeAha;
  final ValueChanged<int> onChangeMask;
  final ValueChanged<bool> onToggleBufferRetinol;
  final ValueChanged<bool> onToggleMinimalMode;

  const _RoutineConfigCard({
    required this.config,
    required this.plan,
    required this.minimalMode,
    required this.isDark,
    required this.onSelectExperienceLevel,
    required this.onChangeRetinol,
    required this.onChangeAha,
    required this.onChangeMask,
    required this.onToggleBufferRetinol,
    required this.onToggleMinimalMode,
  });

  @override
  Widget build(BuildContext context) {
    final level = experienceLevelFor(config);
    final retinolPlanned =
        plan.days.values.where((d) => d.pmLabel == 'Retinol night').length;
    final ahaPlanned =
        plan.days.values.where((d) => d.pmLabel == 'AHA night').length;
    final maskPlanned =
        plan.days.values.where((d) => d.pmLabel == 'Mask night').length;
    final strongPlanned = retinolPlanned + ahaPlanned;
    final strongPart = strongPlanned == 0
        ? '0 strong nights/week'
        : '$strongPlanned strong '
            '${strongPlanned == 1 ? 'night' : 'nights'}/week '
            '($retinolPlanned retinol, $ahaPlanned AHA)';
    final maskPart = '$maskPlanned mask ${maskPlanned == 1 ? 'night' : 'nights'}';
    final previewText = 'Plan: $strongPart, $maskPart';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              for (final preset in const [
                ExperienceLevel.beginner,
                ExperienceLevel.intermediate,
                ExperienceLevel.advanced,
              ])
                ChoiceChip(
                  label: Text(preset.label),
                  selected: level == preset,
                  showCheckmark: false,
                  selectedColor: Palette.primaryColor,
                  backgroundColor:
                      isDark ? Palette.grey : Palette.backgroundColor,
                  labelStyle: TextStyle(
                    color: level == preset
                        ? Colors.white
                        : (isDark ? Colors.white70 : Palette.text2),
                    fontWeight: level == preset ? w600 : w500,
                  ),
                  side: BorderSide(
                    color: level == preset
                        ? Palette.primaryColor
                        : (isDark ? Palette.darkGrey : Palette.borderColor),
                  ),
                  onSelected: (_) => onSelectExperienceLevel(preset),
                ),
              if (level == ExperienceLevel.custom)
                ChoiceChip(
                  label: Text(ExperienceLevel.custom.label),
                  selected: true,
                  showCheckmark: false,
                  onSelected: null,
                  disabledColor:
                      isDark ? Palette.grey : Palette.backgroundColor,
                  labelStyle: TextStyle(
                    color: isDark ? Colors.white70 : Palette.text2,
                    fontWeight: w600,
                  ),
                  side: BorderSide(
                    color: isDark ? Palette.darkGrey : Palette.borderColor,
                  ),
                ),
            ],
          ),
          6.h.verticalSpace,
          TextWidget(
            'Presets are app conventions to start from, not medical advice.',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
          Divider(
            height: 20.h,
            color: isDark ? Palette.darkGrey : Palette.borderColor,
          ),
          _NightStepperRow(
            label: 'Retinol nights per week',
            value: config.retinolNightsPerWeek,
            maxValue: RoutineConfig.maxRetinolNights,
            isDark: isDark,
            decrementTooltip: 'Decrease retinol nights',
            incrementTooltip: 'Increase retinol nights',
            onChanged: onChangeRetinol,
          ),
          Divider(
            height: 16.h,
            color: isDark ? Palette.darkGrey : Palette.borderColor,
          ),
          _NightStepperRow(
            label: 'AHA nights per week',
            value: config.ahaNightsPerWeek,
            maxValue: RoutineConfig.maxAhaNights,
            isDark: isDark,
            decrementTooltip: 'Decrease AHA nights',
            incrementTooltip: 'Increase AHA nights',
            onChanged: onChangeAha,
          ),
          Divider(
            height: 16.h,
            color: isDark ? Palette.darkGrey : Palette.borderColor,
          ),
          _NightStepperRow(
            label: 'Mask nights per week',
            value: config.maskNightsPerWeek,
            maxValue: config.maxMaskNightsAllowed,
            isDark: isDark,
            decrementTooltip: 'Decrease mask nights',
            incrementTooltip: 'Increase mask nights',
            onChanged: onChangeMask,
          ),
          Divider(
            height: 16.h,
            color: isDark ? Palette.darkGrey : Palette.borderColor,
          ),
          MergeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onToggleBufferRetinol(!config.bufferRetinol),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            'Buffer retinol with moisturizer',
                            fontSize: kfsTiny,
                            fontWeight: w500,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          4.h.verticalSpace,
                          TextWidget(
                            'On retinol nights, moisturizer goes on before the retinol. A common technique; optional.',
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor:
                                isDark ? Colors.white70 : Palette.text1,
                          ),
                        ],
                      ),
                    ),
                    8.w.horizontalSpace,
                    Switch(
                      value: config.bufferRetinol,
                      onChanged: onToggleBufferRetinol,
                      activeTrackColor: Palette.primaryColor,
                      activeThumbColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
          12.h.verticalSpace,
          TextWidget(
            previewText,
            fontSize: kfsVeryTiny,
            fontWeight: w500,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
          if (config.isAtMaxStrongFrequency) ...[
            8.h.verticalSpace,
            const TextWidget(
              '3 nights a week is the maximum. Higher frequency can irritate skin. Increase slowly.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: Palette.bg4,
            ),
          ],
          Divider(
            height: 20.h,
            color: isDark ? Palette.darkGrey : Palette.borderColor,
          ),
          MergeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onToggleMinimalMode(!minimalMode),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            'Minimal mode',
                            fontSize: kfsTiny,
                            fontWeight: w500,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          4.h.verticalSpace,
                          TextWidget(
                            'Today shows only the current routine with a big Done button. No data or reminders change.',
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor:
                                isDark ? Colors.white70 : Palette.text1,
                          ),
                        ],
                      ),
                    ),
                    8.w.horizontalSpace,
                    Switch(
                      value: minimalMode,
                      onChanged: onToggleMinimalMode,
                      activeTrackColor: Palette.primaryColor,
                      activeThumbColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NightStepperRow extends StatelessWidget {
  final String label;
  final int value;
  final int maxValue;
  final bool isDark;
  final String decrementTooltip;
  final String incrementTooltip;
  final ValueChanged<int> onChanged;

  const _NightStepperRow({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.isDark,
    required this.decrementTooltip,
    required this.incrementTooltip,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? Colors.white : Palette.text2;
    final disabledColor = isDark ? Colors.white24 : Palette.dividerColor;

    return Row(
      children: [
        Expanded(
          child: TextWidget(
            label,
            fontSize: kfsTiny,
            fontWeight: w500,
            textColor: textColor,
          ),
        ),
        IconButton(
          onPressed: value > RoutineConfig.minNights
              ? () => onChanged(value - 1)
              : null,
          tooltip: decrementTooltip,
          icon: Icon(
            Icons.remove_circle_outline,
            color: value > RoutineConfig.minNights
                ? Palette.primaryColor
                : disabledColor,
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: 28.w),
          child: TextWidget(
            '$value',
            fontSize: kfsMedium,
            fontWeight: w600,
            textAlign: TextAlign.center,
            textColor: textColor,
          ),
        ),
        IconButton(
          onPressed: value < maxValue ? () => onChanged(value + 1) : null,
          tooltip: incrementTooltip,
          icon: Icon(
            Icons.add_circle_outline,
            color: value < maxValue ? Palette.primaryColor : disabledColor,
          ),
        ),
      ],
    );
  }
}

class _IrritationModeRowCard extends StatelessWidget {
  final IrritationMode? mode;
  final DateTime today;
  final bool isDark;
  final VoidCallback onStartOrChange;
  final VoidCallback onEndEarly;

  const _IrritationModeRowCard({
    required this.mode,
    required this.today,
    required this.isDark,
    required this.onStartOrChange,
    required this.onEndEarly,
  });

  @override
  Widget build(BuildContext context) {
    final bannerText = irritationBannerText(mode: mode, date: today);
    final isEffective = bannerText != null;
    final isActive = mode?.isActiveOn(today) == true;

    return Material(
      color: isDark ? Palette.text2 : Palette.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onStartOrChange,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isEffective
                  ? Palette.primaryColor.withValues(alpha: isDark ? 0.6 : 0.45)
                  : (isDark ? Palette.darkGrey : Palette.borderColor),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.healing_outlined,
                size: 20,
                color: Palette.primaryColor,
              ),
              10.w.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      'Skin feels irritated',
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    2.h.verticalSpace,
                    TextWidget(
                      bannerText ?? 'Pause strong actives for a few days',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
              if (isEffective)
                TextButton(
                  onPressed: onEndEarly,
                  style: TextButton.styleFrom(
                    foregroundColor: Palette.primaryColor,
                    padding: EdgeInsets.symmetric(horizontal: 8.w),
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(isActive ? 'End early' : 'Turn off'),
                )
              else
                Icon(
                  Icons.chevron_right,
                  color: isDark ? Colors.white70 : Palette.text1,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrencyLabelDialog extends StatefulWidget {
  final String initialValue;

  const _CurrencyLabelDialog({required this.initialValue});

  @override
  State<_CurrencyLabelDialog> createState() => _CurrencyLabelDialogState();
}

class _CurrencyLabelDialogState extends State<_CurrencyLabelDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const TextWidget(
        'Currency label',
        fontWeight: w600,
        fontSize: kfsMedium,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFieldWidget(
            textController: _controller,
            hintText: defaultCurrencyLabel,
            maxLines: 1,
            maxLength: maxCurrencyLabelLength,
            textInputAction: TextInputAction.done,
          ),
          6.h.verticalSpace,
          const TextWidget(
            'Shown next to optional prices on your shelf. Defaults to RM if left blank.',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: Palette.text1,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _RetinolRampUpCard extends StatelessWidget {
  final RetinolRampUp? rampUp;
  final DateTime today;
  final bool isDark;
  final VoidCallback onStart;
  final VoidCallback onConfirmStepUp;
  final VoidCallback onStop;

  const _RetinolRampUpCard({
    required this.rampUp,
    required this.today,
    required this.isDark,
    required this.onStart,
    required this.onConfirmStepUp,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final current = rampUp;
    final nextNights = current?.nextNights;
    final days = current?.daysAtCurrentStep(today) ?? 0;
    final ready = current?.isReadyToStepUp(today) == true;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(
            'Retinol ramp-up',
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          4.h.verticalSpace,
          if (current == null) ...[
            TextWidget(
              'Start at 1 retinol night/week and step up only when you confirm.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
            10.h.verticalSpace,
            OutlinedButton(
              onPressed: onStart,
              style: OutlinedButton.styleFrom(
                foregroundColor: Palette.primaryColor,
                side: const BorderSide(color: Palette.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Start at 1 night / week'),
            ),
          ] else ...[
            TextWidget(
              'Current step: ${current.currentNights} ${current.currentNights == 1 ? 'night' : 'nights'}/week • Day ${days + 1}',
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            2.h.verticalSpace,
            TextWidget(
              nextNights == null
                  ? 'Reached the 3 nights/week ceiling. Step up never happens automatically.'
                  : ready
                      ? '2 weeks completed at this step. Confirm if your skin feels comfortable stepping up.'
                      : 'Suggested pace: at least ${RetinolRampUp.suggestedDaysPerStep} days before stepping up. You decide when to confirm.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
            10.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                if (nextNights != null)
                  OutlinedButton(
                    onPressed: onConfirmStepUp,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Palette.primaryColor,
                      side: const BorderSide(color: Palette.primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text('Confirm step up to $nextNights/wk'),
                  ),
                TextButton(
                  onPressed: onStop,
                  child: const Text('Stop ramp-up'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DualTimeSwitchCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final String firstLabel;
  final String firstTimeLabel;
  final String secondLabel;
  final String secondTimeLabel;
  final bool isDark;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTapFirstTime;
  final VoidCallback onTapSecondTime;

  const _DualTimeSwitchCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.firstLabel,
    required this.firstTimeLabel,
    required this.secondLabel,
    required this.secondTimeLabel,
    required this.isDark,
    required this.onToggle,
    required this.onTapFirstTime,
    required this.onTapSecondTime,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: Palette.primaryColor),
              8.w.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      title,
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    2.h.verticalSpace,
                    TextWidget(
                      subtitle,
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
              8.w.horizontalSpace,
              Switch(
                value: enabled,
                activeTrackColor: Palette.primaryColor,
                onChanged: onToggle,
              ),
            ],
          ),
          if (enabled) ...[
            10.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                OutlinedButton.icon(
                  onPressed: onTapFirstTime,
                  icon: const Icon(Icons.access_time, size: 16),
                  label: Text('$firstLabel: $firstTimeLabel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Palette.primaryColor,
                    side: const BorderSide(color: Palette.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onTapSecondTime,
                  icon: const Icon(Icons.access_time, size: 16),
                  label: Text('$secondLabel: $secondTimeLabel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Palette.primaryColor,
                    side: const BorderSide(color: Palette.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OnlineFeaturesCard extends StatelessWidget {
  final bool enabled;
  final bool isDark;
  final ValueChanged<bool> onToggle;

  const _OnlineFeaturesCard({
    required this.enabled,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.h),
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
          MergeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onToggle(!enabled),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            'Online features',
                            fontSize: kfsTiny,
                            fontWeight: w500,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          4.h.verticalSpace,
                          TextWidget(
                            'Only text you type into a lookup is sent, only when you tap Search. Nothing in the background, no analytics, no accounts.',
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: isDark ? Colors.white70 : Palette.text1,
                          ),
                        ],
                      ),
                    ),
                    8.w.horizontalSpace,
                    Switch(
                      value: enabled,
                      onChanged: onToggle,
                      activeTrackColor: Palette.primaryColor,
                      activeThumbColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!enabled) ...[
            8.h.verticalSpace,
            TextWidget(
              'Online lookup is hidden while this is off. All offline features keep working.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
        ],
      ),
    );
  }
}
