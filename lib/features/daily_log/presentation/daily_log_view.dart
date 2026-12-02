import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/history_view.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/nav_bar/nav_bar_notifier.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/reminders/presentation/views/reminders_view.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

class DailyLogView extends ConsumerStatefulWidget {
  const DailyLogView({super.key});

  @override
  ConsumerState<DailyLogView> createState() => _DailyLogViewState();
}

const String _todayHintDismissedKey = 'am_pm_hint_today_dismissed';

class _DailyLogViewState extends ConsumerState<DailyLogView>
    with WidgetsBindingObserver {
  late DateTime _today;
  Timer? _midnightTimer;
  bool _showHint = false;

  static DateTime _calendarDate(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _today = _calendarDate(DateTime.now());
    final dismissed =
        ref.read(sessionManagerProvider).getBool(_todayHintDismissedKey) ??
            false;
    _showHint = !dismissed;
    _scheduleMidnightRefresh();
  }

  Future<void> _dismissHint() async {
    setState(() {
      _showHint = false;
    });
    await ref
        .read(sessionManagerProvider)
        .storeBool(_todayHintDismissedKey, true);
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshTodayIfNeeded();
      _scheduleMidnightRefresh();
    }
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    final delay = nextMidnight.difference(now);
    _midnightTimer = Timer(delay.isNegative ? const Duration(seconds: 1) : delay, () {
      if (!mounted) return;
      _refreshTodayIfNeeded();
      _scheduleMidnightRefresh();
    });
  }

  void _refreshTodayIfNeeded() {
    ref.read(reminderSettingsProvider.notifier).clearExpiredPauseIfNeeded();
    final nowDate = _calendarDate(DateTime.now());
    if (nowDate != _today) {
      setState(() {
        _today = nowDate;
      });
      ref.invalidate(routinePlanProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(navNotifier, (_, next) {
      if (next == 0) {
        _refreshTodayIfNeeded();
      }
    });

    final products = ref.watch(skinCareProductProvider);
    final plan = ref.watch(routinePlanProvider);
    final logs = ref.watch(dailyLogProvider);
    final reminderSettings = ref.watch(reminderSettingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final formattedDate = DateFormat('EEEE, d MMM yyyy').format(_today);
    final dayRoutine = plan.forDate(_today);
    final todayKey = StreakCalculator.dateKey(_today);
    final record = logs[todayKey] ?? const DailyLogRecord();

    final amPlanIds = dayRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = dayRoutine.pm.map((step) => step.product.id).toSet();
    final checkedAmIds = record.amCheckedIds.intersection(amPlanIds);
    final checkedPmIds = record.pmCheckedIds.intersection(pmPlanIds);

    final doneDates = {
      for (final entry in logs.entries)
        if (entry.value.done) entry.key,
    };
    final streak = StreakCalculator.current(
      doneDates,
      _today,
      skippedDates: reminderSettings.pausedDates,
    );
    final streakText = 'Streak: $streak ${streak == 1 ? 'day' : 'days'}';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextWidget(
              'Today',
              fontSize: kfsExtraLarge,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            2.h.verticalSpace,
            TextWidget(
              formattedDate,
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: Palette.text1,
            ),
          ],
        ),
        centerTitle: false,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'History',
            icon: Icon(
              Icons.calendar_month_outlined,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HistoryView(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: Icon(
              Icons.settings_outlined,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RemindersView(),
                ),
              );
            },
          ),
        ],
      ),
      body: products.isEmpty
          ? Column(
              children: [
                if (_showHint)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kGlobalPadding,
                    ).copyWith(top: 8.h),
                    child: HintTipCard(
                      message:
                          'Check off each step as you do it to build your streak',
                      onDismiss: _dismissHint,
                    ),
                  ),
                const Expanded(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: kGlobalPadding),
                      child: TextWidget(
                        'Add products on the Shelf tab to build your routine.',
                        fontSize: kfsTiny,
                        fontWeight: w500,
                        textAlign: TextAlign.center,
                        textColor: Palette.text1,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                kGlobalPadding,
                8.h,
                kGlobalPadding,
                24.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_showHint) ...[
                    HintTipCard(
                      message:
                          'Check off each step as you do it to build your streak',
                      onDismiss: _dismissHint,
                    ),
                    12.h.verticalSpace,
                  ],
                  _StreakLine(
                    streak: streak,
                    label: streakText,
                    isDark: isDark,
                  ),
                  14.h.verticalSpace,
                  _ChecklistSectionCard(
                    title: 'Morning',
                    icon: Icons.wb_sunny_outlined,
                    steps: dayRoutine.am,
                    checkedIds: checkedAmIds,
                    isDark: isDark,
                    onToggle: (productId) async {
                      final ok =
                          await ref.read(dailyLogProvider.notifier).toggleStep(
                                date: _today,
                                isMorning: true,
                                productId: productId,
                                dayRoutine: dayRoutine,
                              );
                      if (!ok) {
                        Toast.showSaveErrorToast();
                      }
                    },
                  ),
                  14.h.verticalSpace,
                  _ChecklistSectionCard(
                    title: 'Night',
                    icon: Icons.nightlight_outlined,
                    badgeLabel: dayRoutine.pmLabel,
                    steps: dayRoutine.pm,
                    checkedIds: checkedPmIds,
                    isDark: isDark,
                    onToggle: (productId) async {
                      final ok =
                          await ref.read(dailyLogProvider.notifier).toggleStep(
                                date: _today,
                                isMorning: false,
                                productId: productId,
                                dayRoutine: dayRoutine,
                              );
                      if (!ok) {
                        Toast.showSaveErrorToast();
                      }
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

class _StreakLine extends StatelessWidget {
  final int streak;
  final String label;
  final bool isDark;

  const _StreakLine({
    required this.streak,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bool active = streak > 0;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: active
            ? Palette.primaryColor.withValues(alpha: isDark ? 0.22 : 0.10)
            : (isDark ? Palette.text2 : Palette.white),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? Palette.primaryColor.withValues(alpha: isDark ? 0.55 : 0.35)
              : (isDark ? Palette.darkGrey : Palette.borderColor),
        ),
      ),
      child: Row(
        children: [
          Icon(
            active
                ? Icons.local_fire_department_rounded
                : Icons.local_fire_department_outlined,
            size: 20,
            color: active ? Palette.primaryColor : Palette.text1,
          ),
          8.w.horizontalSpace,
          TextWidget(
            label,
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
        ],
      ),
    );
  }
}

class _ChecklistSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? badgeLabel;
  final List<RoutineStep> steps;
  final Set<int> checkedIds;
  final bool isDark;
  final ValueChanged<int> onToggle;

  const _ChecklistSectionCard({
    required this.title,
    required this.icon,
    required this.steps,
    required this.checkedIds,
    required this.isDark,
    required this.onToggle,
    this.badgeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final checkedCount = steps
        .where((step) => checkedIds.contains(step.product.id))
        .length;
    final allChecked = steps.isNotEmpty && checkedCount == steps.length;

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
              Icon(
                icon,
                size: 20,
                color: Palette.primaryColor,
              ),
              8.w.horizontalSpace,
              TextWidget(
                title,
                fontSize: kfsMedium,
                fontWeight: w600,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              if (badgeLabel != null) ...[
                8.w.horizontalSpace,
                _PmLabelChip(
                  label: badgeLabel!,
                  isDark: isDark,
                ),
              ],
              const Spacer(),
              if (steps.isNotEmpty)
                TextWidget(
                  '$checkedCount/${steps.length}',
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: allChecked
                      ? Palette.primaryColor
                      : Palette.text1,
                ),
            ],
          ),
          10.h.verticalSpace,
          if (steps.isEmpty)
            const TextWidget(
              'Nothing scheduled',
              fontSize: kfsTiny,
              fontWeight: w400,
              textColor: Palette.text1,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0) 4.h.verticalSpace,
                  _ChecklistStepRow(
                    step: steps[i],
                    isChecked: checkedIds.contains(steps[i].product.id),
                    isDark: isDark,
                    onToggle: () => onToggle(steps[i].product.id),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _ChecklistStepRow extends StatelessWidget {
  final RoutineStep step;
  final bool isChecked;
  final bool isDark;
  final VoidCallback onToggle;

  const _ChecklistStepRow({
    required this.step,
    required this.isChecked,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final nameColor = isChecked
        ? (isDark ? Colors.white38 : Palette.text1)
        : (isDark ? Colors.white : Palette.text2);
    final typeColor = isChecked
        ? (isDark ? Colors.white24 : Palette.text1.withValues(alpha: 0.7))
        : Palette.text1;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 2.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: isChecked,
                onChanged: (_) => onToggle(),
                activeColor: Palette.primaryColor,
                checkColor: Colors.white,
                side: BorderSide(
                  color: isDark ? Colors.white54 : Palette.text1,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              10.w.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      step.product.name,
                      fontSize: kfsTiny,
                      fontWeight: w500,
                      textColor: nameColor,
                    ),
                    TextWidget(
                      step.type.label,
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: typeColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PmLabelChip extends StatelessWidget {
  final String label;
  final bool isDark;

  const _PmLabelChip({
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bool isRest = label == 'Rest night';
    final Color accent = isRest ? Palette.text1 : Palette.primaryColor;
    final Color bgColor = isRest
        ? (isDark
            ? Palette.darkGrey.withValues(alpha: 0.30)
            : Palette.borderColor)
        : Palette.primaryColor.withValues(alpha: isDark ? 0.28 : 0.15);
    final Color textColor =
        isRest ? (isDark ? Colors.white70 : Palette.text2) : accent;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextWidget(
        label,
        fontSize: kfsVeryTiny,
        fontWeight: w600,
        textColor: textColor,
      ),
    );
  }
}
