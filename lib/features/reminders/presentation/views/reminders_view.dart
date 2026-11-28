import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';

class RemindersView extends ConsumerWidget {
  const RemindersView({super.key});

  static const String route = '/reminders';

  Future<void> _pickTime({
    required BuildContext context,
    required ReminderTime initial,
    required ValueChanged<ReminderTime> onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked != null) {
      onPicked(ReminderTime(hour: picked.hour, minute: picked.minute));
    }
  }

  void _showPermissionDeniedMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Notification permission is required to enable reminders.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(reminderSettingsProvider);
    final notifier = ref.read(reminderSettingsProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final morningFormatted = TimeOfDay(
      hour: settings.morningTime.hour,
      minute: settings.morningTime.minute,
    ).format(context);
    final nightFormatted = TimeOfDay(
      hour: settings.nightTime.hour,
      minute: settings.nightTime.minute,
    ).format(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.white : Palette.text2,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: TextWidget(
          'Reminders',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          24.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ReminderSlotCard(
              title: 'Morning',
              icon: Icons.wb_sunny_outlined,
              timeLabel: morningFormatted,
              enabled: settings.morningEnabled,
              isDark: isDark,
              onToggle: (value) async {
                final ok = await notifier.setMorningEnabled(value);
                if (!ok && context.mounted) {
                  _showPermissionDeniedMessage(context);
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
                final ok = await notifier.setNightEnabled(value);
                if (!ok && context.mounted) {
                  _showPermissionDeniedMessage(context);
                }
              },
              onTapTime: () => _pickTime(
                context: context,
                initial: settings.nightTime,
                onPicked: notifier.setNightTime,
              ),
            ),
            const Spacer(),
            Container(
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
          ],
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
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 2.h),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextWidget(
                          timeLabel,
                          fontSize: kfsTiny,
                          fontWeight: w500,
                          textColor: Palette.primaryColor,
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
