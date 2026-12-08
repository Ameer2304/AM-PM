import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/backup.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/monthly_report.dart';
import 'package:am_pm/features/daily_log/domain/skin_correlation.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/skin_diary_view.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

class HistoryView extends ConsumerStatefulWidget {
  const HistoryView({super.key});

  static const String route = '/history';

  @override
  ConsumerState<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends ConsumerState<HistoryView> {
  static const List<String> _weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  late DateTime _displayedMonth;
  bool _exportingCsv = false;
  bool _reportExpanded = false;
  bool _correlationsExpanded = false;
  int _correlationLookbackDays = 2;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  Future<void> _onExportHistoryCsv() async {
    if (_exportingCsv) return;
    setState(() => _exportingCsv = true);
    try {
      final result = await ref.read(backupServiceProvider).exportHistoryCsv();
      if (result == null) {
        Toast.showWarningToast(message: 'No history to export yet.');
      }
    } catch (e) {
      AppLogger.logError('Export history CSV failed: $e', tag: 'History');
      Toast.showSaveErrorToast();
    } finally {
      if (mounted) setState(() => _exportingCsv = false);
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  void _showDaySheet(
    BuildContext context, {
    required HistoryDayCell cell,
    required bool isDark,
    required DayRoutine? todayRoutine,
    required DaySlotOverrides? dayOverride,
    required IrritationMode? irritationMode,
  }) {
    final record = cell.record;
    final dateTitle = DateFormat('EEEE, d MMM yyyy').format(cell.date);
    final morningSkipped = dayOverride?.isMorningSkipped == true;
    final nightSkipped = dayOverride?.isNightSkipped == true;

    final String morningText;
    final String nightText;
    if (morningSkipped) {
      morningText = 'Skipped by you';
    } else if (cell.isToday && todayRoutine != null) {
      morningText = _todaySlotText(
        planIds: todayRoutine.am.map((s) => s.product.id).toSet(),
        checkedIds: record?.amCheckedIds ?? const {},
      );
    } else {
      // Historical plan step counts are not stored in DailyLogRecord, so only
      // report recorded check counts and overall completion status.
      morningText = _pastSlotText(
        record: record,
        checkedCount: record?.amCheckedIds.length ?? 0,
      );
    }

    if (nightSkipped) {
      nightText = 'Skipped by you';
    } else if (cell.isToday && todayRoutine != null) {
      nightText = _todaySlotText(
        planIds: todayRoutine.pm.map((s) => s.product.id).toSet(),
        checkedIds: record?.pmCheckedIds ?? const {},
      );
    } else {
      nightText = _pastSlotText(
        record: record,
        checkedCount: record?.pmCheckedIds.length ?? 0,
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? Palette.text2 : Palette.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              kGlobalPadding,
              16.h,
              kGlobalPadding,
              24.h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Palette.darkGrey : Palette.dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                14.h.verticalSpace,
                Row(
                  children: [
                    Expanded(
                      child: TextWidget(
                        dateTitle,
                        fontSize: kfsMedium,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                    ),
                    8.w.horizontalSpace,
                    _StatusBadge(status: cell.status, isDark: isDark),
                  ],
                ),
                if (cell.isSkippedByUser) ...[
                  8.h.verticalSpace,
                  Row(
                    children: [
                      Icon(
                        Icons.pause_circle_outline,
                        size: 16,
                        color: _pausedColor(isDark),
                      ),
                      6.w.horizontalSpace,
                      Expanded(
                        child: TextWidget(
                          'Skipped by you',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: _pausedColor(isDark),
                        ),
                      ),
                    ],
                  ),
                  if (record?.skipReason != null) ...[
                    4.h.verticalSpace,
                    TextWidget(
                      'Reason: ${record!.skipReason}',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ] else if (cell.isPaused) ...[
                  8.h.verticalSpace,
                  Row(
                    children: [
                      Icon(
                        Icons.pause_circle_outline,
                        size: 16,
                        color: _pausedColor(isDark),
                      ),
                      6.w.horizontalSpace,
                      Expanded(
                        child: TextWidget(
                          'Paused',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: _pausedColor(isDark),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!cell.isSkippedByUser &&
                    !morningSkipped &&
                    !nightSkipped &&
                    record?.skipReason != null) ...[
                  8.h.verticalSpace,
                  TextWidget(
                    'Reason: ${record!.skipReason}',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                ],
                if (irritationMode != null &&
                    irritationMode.isEffectiveOn(cell.date)) ...[
                  8.h.verticalSpace,
                  Row(
                    children: [
                      const Icon(
                        Icons.healing_outlined,
                        size: 16,
                        color: Palette.primaryColor,
                      ),
                      6.w.horizontalSpace,
                      Expanded(
                        child: TextWidget(
                          irritationMode.isActiveOn(cell.date)
                              ? 'Irritation mode'
                              : 'Easing back in',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: Palette.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
                if (record != null && record.skinCheckIn.isNotEmpty) ...[
                  8.h.verticalSpace,
                  TextWidget(
                    'Skin check-in: ${record.sortedSkinCheckIn.join(', ')}',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                ],
                16.h.verticalSpace,
                _SheetSlotRow(
                  icon: Icons.wb_sunny_outlined,
                  label: 'Morning',
                  statusText: morningText,
                  secondaryText: !cell.isSkippedByUser &&
                          morningSkipped &&
                          record?.skipReason != null
                      ? 'Reason: ${record!.skipReason}'
                      : null,
                  isDark: isDark,
                ),
                10.h.verticalSpace,
                _SheetSlotRow(
                  icon: Icons.nightlight_outlined,
                  label: 'Night',
                  statusText: nightText,
                  secondaryText: !cell.isSkippedByUser &&
                          nightSkipped &&
                          record?.skipReason != null
                      ? 'Reason: ${record!.skipReason}'
                      : null,
                  isDark: isDark,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _todaySlotText({
    required Set<int> planIds,
    required Set<int> checkedIds,
  }) {
    if (planIds.isEmpty) return 'Nothing scheduled';
    final completed = checkedIds.intersection(planIds).length;
    return '$completed of ${planIds.length} '
        '${planIds.length == 1 ? 'step' : 'steps'}';
  }

  static String _pastSlotText({
    required DailyLogRecord? record,
    required int checkedCount,
  }) {
    if (record != null && record.done) {
      if (checkedCount > 0) {
        return 'Done ($checkedCount ${checkedCount == 1 ? 'step' : 'steps'})';
      }
      return 'Done';
    }
    if (checkedCount > 0) {
      return '$checkedCount ${checkedCount == 1 ? 'step' : 'steps'} checked';
    }
    return 'Not completed';
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(dailyLogProvider);
    final reminderSettings = ref.watch(reminderSettingsProvider);
    final plan = ref.watch(routinePlanProvider);
    final products = ref.watch(skinCareProductProvider);
    final overrides = ref.watch(dayOverridesProvider);
    final irritationMode = ref.watch(irritationModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(today.year, today.month, 1);
    final isCurrentMonth = _displayedMonth.year == currentMonth.year &&
        _displayedMonth.month == currentMonth.month;
    final fullySkippedDates = DayOverrideCodec.fullySkippedDates(overrides);
    final anySkippedDates = DayOverrideCodec.anySkippedDates(overrides);
    final excusedDates = reminderSettings.pausedDates.union(fullySkippedDates);
    final hasHistory = HistoryCalendarBuilder.hasAnyHistory(
      logs,
      today,
      skippedDates: anySkippedDates,
    );

    final doneDates = {
      for (final entry in logs.entries)
        if (entry.value.done) entry.key,
    };
    final currentStreak = StreakCalculator.current(
      doneDates,
      today,
      skippedDates: excusedDates,
    );
    final bestStreak = StreakCalculator.longestStreak(
      doneDates,
      today,
      skippedDates: excusedDates,
    );
    final monthData = HistoryCalendarBuilder.buildMonth(
      year: _displayedMonth.year,
      month: _displayedMonth.month,
      logs: logs,
      pausedDates: reminderSettings.pausedDates,
      skippedDates: fullySkippedDates,
      today: today,
    );
    final skipSummary = HistoryCalendarBuilder.monthlySkipSummary(
      year: _displayedMonth.year,
      month: _displayedMonth.month,
      logs: logs,
      dayOverrides: overrides,
      today: today,
    );
    final todayEffectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: today,
      mode: irritationMode,
      dayOverride: overrides[StreakCalculator.dateKey(today)],
      config: ref.watch(routineConfigProvider),
    );

    final monthTitle = DateFormat('MMMM yyyy').format(_displayedMonth);
    final monthStatsPrefix = isCurrentMonth
        ? 'This month'
        : DateFormat('MMM yyyy').format(_displayedMonth);
    final monthStatsText =
        '$monthStatsPrefix: ${monthData.stats.doneDays} of '
        '${monthData.stats.totalDays} '
        '${monthData.stats.totalDays == 1 ? 'day' : 'days'} done';
    final skipSummaryText = skipSummary.totalSkips > 0
        ? skipSummary.format(
            prefix: isCurrentMonth
                ? 'Skips this month'
                : 'Skips in ${DateFormat('MMM yyyy').format(_displayedMonth)}',
          )
        : null;
    final monthlyReport = MonthlyReportBuilder.build(
      year: _displayedMonth.year,
      month: _displayedMonth.month,
      logs: logs,
      products: products,
      pausedDates: reminderSettings.pausedDates,
      dayOverrides: overrides,
      today: today,
    );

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
          'History',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: Icon(
              Icons.more_vert,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onSelected: (value) {
              if (value == 'export_csv') {
                _onExportHistoryCsv();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(
                value: 'export_csv',
                child: Text('Export history as CSV'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Skin diary',
            icon: Icon(
              Icons.photo_library_outlined,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SkinDiaryView(),
                ),
              );
            },
          ),
        ],
        centerTitle: false,
        elevation: 0,
      ),
      body: !hasHistory
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: kGlobalPadding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 44,
                      color: Palette.text1.withValues(alpha: 0.7),
                    ),
                    12.h.verticalSpace,
                    const TextWidget(
                      'Complete a routine on Today and your history will show up here.',
                      fontSize: kfsTiny,
                      fontWeight: w500,
                      textAlign: TextAlign.center,
                      textColor: Palette.text1,
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                kGlobalPadding,
                12.h,
                kGlobalPadding,
                24.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon: currentStreak > 0
                                ? Icons.local_fire_department_rounded
                                : Icons.local_fire_department_outlined,
                            iconColor: currentStreak > 0
                                ? Palette.primaryColor
                                : Palette.text1,
                            value:
                                '$currentStreak ${currentStreak == 1 ? 'day' : 'days'}',
                            label: 'Current streak',
                            isDark: isDark,
                          ),
                        ),
                        10.w.horizontalSpace,
                        Expanded(
                          child: _StatCard(
                            icon: Icons.emoji_events_outlined,
                            iconColor: bestStreak > 0
                                ? Palette.primaryColor
                                : Palette.text1,
                            value:
                                '$bestStreak ${bestStreak == 1 ? 'day' : 'days'}',
                            label: 'Best streak',
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  10.h.verticalSpace,
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 10.h,
                    ),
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
                            const Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: Palette.primaryColor,
                            ),
                            8.w.horizontalSpace,
                            Expanded(
                              child: TextWidget(
                                monthStatsText,
                                fontSize: kfsTiny,
                                fontWeight: w500,
                                textColor:
                                    isDark ? Colors.white : Palette.text2,
                              ),
                            ),
                          ],
                        ),
                        if (skipSummaryText != null) ...[
                          6.h.verticalSpace,
                          TextWidget(
                            skipSummaryText,
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor:
                                isDark ? Colors.white70 : Palette.text1,
                          ),
                        ],
                      ],
                    ),
                  ),
                  14.h.verticalSpace,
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
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Previous month',
                              icon: Icon(
                                Icons.chevron_left,
                                color: isDark ? Colors.white : Palette.text2,
                              ),
                              onPressed: () => _shiftMonth(-1),
                            ),
                            Expanded(
                              child: TextWidget(
                                monthTitle,
                                fontSize: kfsMedium,
                                fontWeight: w600,
                                textAlign: TextAlign.center,
                                textColor:
                                    isDark ? Colors.white : Palette.text2,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Next month',
                              icon: Icon(
                                Icons.chevron_right,
                                color: isCurrentMonth
                                    ? Palette.text1.withValues(alpha: 0.35)
                                    : (isDark ? Colors.white : Palette.text2),
                              ),
                              onPressed:
                                  isCurrentMonth ? null : () => _shiftMonth(1),
                            ),
                          ],
                        ),
                        8.h.verticalSpace,
                        Row(
                          children: [
                            for (final label in _weekdayLabels)
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: TextWidget(
                                    label,
                                    fontSize: kfsVeryTiny,
                                    fontWeight: w600,
                                    textAlign: TextAlign.center,
                                    textColor: Palette.text1,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        8.h.verticalSpace,
                        _MonthGrid(
                          monthData: monthData,
                          isDark: isDark,
                          onTapDay: (cell) => _showDaySheet(
                            context,
                            cell: cell,
                            isDark: isDark,
                            todayRoutine:
                                cell.isToday ? todayEffectiveRoutine : null,
                            dayOverride: overrides[cell.dateKey],
                            irritationMode: irritationMode,
                          ),
                        ),
                        14.h.verticalSpace,
                        Divider(
                          height: 1,
                          color: isDark ? Palette.darkGrey : Palette.borderColor,
                        ),
                        12.h.verticalSpace,
                        _CalendarLegend(isDark: isDark),
                      ],
                    ),
                  ),
                  14.h.verticalSpace,
                  _MonthlyReportCard(
                    report: monthlyReport,
                    monthTitle: monthTitle,
                    isDark: isDark,
                    expanded: _reportExpanded,
                    onToggle: () =>
                        setState(() => _reportExpanded = !_reportExpanded),
                  ),
                  14.h.verticalSpace,
                  _SkinCorrelationsCard(
                    summaries: SkinCorrelationAnalyzer.analyze(
                      logs: logs,
                      products: products,
                      lookbackDays: _correlationLookbackDays,
                    ),
                    lookbackDays: _correlationLookbackDays,
                    isDark: isDark,
                    expanded: _correlationsExpanded,
                    onToggle: () => setState(
                      () => _correlationsExpanded = !_correlationsExpanded,
                    ),
                    onLookbackChanged: (days) =>
                        setState(() => _correlationLookbackDays = days),
                  ),
                ],
              ),
            ),
    );
  }
}

Color _partialColor(bool isDark) =>
    isDark ? const Color(0xFFF59E0B) : const Color(0xFFB45309);

Color _missedColor(bool isDark) =>
    isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

Color _pausedColor(bool isDark) =>
    isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);

String _statusLabel(HistoryDayStatus status) {
  switch (status) {
    case HistoryDayStatus.done:
      return 'Done';
    case HistoryDayStatus.partial:
      return 'Partial';
    case HistoryDayStatus.missed:
      return 'Missed';
    case HistoryDayStatus.paused:
      return 'Paused';
    case HistoryDayStatus.empty:
      return 'No log';
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final bool isDark;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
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
              Icon(icon, size: 18, color: iconColor),
              6.w.horizontalSpace,
              Expanded(
                child: TextWidget(
                  value,
                  fontSize: kfsMedium,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
              ),
            ],
          ),
          4.h.verticalSpace,
          TextWidget(
            label,
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: Palette.text1,
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final HistoryMonthData monthData;
  final bool isDark;
  final ValueChanged<HistoryDayCell> onTapDay;

  const _MonthGrid({
    required this.monthData,
    required this.isDark,
    required this.onTapDay,
  });

  @override
  Widget build(BuildContext context) {
    final slots = <HistoryDayCell?>[
      for (var i = 0; i < monthData.leadingEmptyCells; i++) null,
      ...monthData.days,
    ];
    while (slots.length % 7 != 0) {
      slots.add(null);
    }

    final rowCount = slots.length ~/ 7;
    return Column(
      children: [
        for (var r = 0; r < rowCount; r++) ...[
          if (r > 0) 6.h.verticalSpace,
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: slots[r * 7 + c] == null
                      ? const SizedBox(height: 48)
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: _DayCellTile(
                            cell: slots[r * 7 + c]!,
                            isDark: isDark,
                            onTap: slots[r * 7 + c]!.isFuture
                                ? null
                                : () => onTapDay(slots[r * 7 + c]!),
                          ),
                        ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DayCellTile extends StatelessWidget {
  final HistoryDayCell cell;
  final bool isDark;
  final VoidCallback? onTap;

  const _DayCellTile({
    required this.cell,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    switch (cell.status) {
      case HistoryDayStatus.done:
        bgColor = Palette.primaryColor.withValues(alpha: isDark ? 0.28 : 0.14);
      case HistoryDayStatus.partial:
        bgColor = _partialColor(isDark).withValues(alpha: isDark ? 0.22 : 0.12);
      case HistoryDayStatus.missed:
        bgColor = _missedColor(isDark).withValues(alpha: isDark ? 0.14 : 0.08);
      case HistoryDayStatus.paused:
        bgColor = _pausedColor(isDark).withValues(alpha: isDark ? 0.22 : 0.12);
      case HistoryDayStatus.empty:
        bgColor = Colors.transparent;
    }

    final Color textColor;
    if (cell.isFuture) {
      textColor = Palette.text1.withValues(alpha: 0.35);
    } else if (cell.status == HistoryDayStatus.empty) {
      textColor = isDark ? Colors.white70 : Palette.text2;
    } else {
      textColor = isDark ? Colors.white : Palette.text2;
    }

    final semanticLabel = StringBuffer(
      '${DateFormat('d MMM yyyy').format(cell.date)}, '
      '${cell.isFuture ? 'Future' : _statusLabel(cell.status)}',
    );
    if (cell.isToday) semanticLabel.write(', Today');
    if (cell.isSkippedByUser) {
      semanticLabel.write(', Skipped by you');
    } else if (cell.isPaused && cell.status != HistoryDayStatus.paused) {
      semanticLabel.write(', Paused');
    }

    return Semantics(
      button: !cell.isFuture,
      enabled: !cell.isFuture,
      label: semanticLabel.toString(),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: cell.isToday
                  ? Border.all(color: Palette.primaryColor, width: 2)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextWidget(
                    '${cell.date.day}',
                    fontSize: kfsVeryTiny,
                    fontWeight:
                        cell.isToday || cell.status == HistoryDayStatus.done
                            ? w600
                            : w500,
                    textColor: textColor,
                    maxLines: 1,
                  ),
                ),
                2.h.verticalSpace,
                _StatusGlyph(status: cell.status, isDark: isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusGlyph extends StatelessWidget {
  final HistoryDayStatus status;
  final bool isDark;

  const _StatusGlyph({
    required this.status,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case HistoryDayStatus.done:
        return Container(
          width: 15,
          height: 15,
          decoration: const BoxDecoration(
            color: Palette.primaryColor,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, size: 11, color: Colors.white),
        );
      case HistoryDayStatus.partial:
        return Icon(
          Icons.contrast,
          size: 14,
          color: _partialColor(isDark),
        );
      case HistoryDayStatus.missed:
        return Icon(
          Icons.close,
          size: 13,
          color: _missedColor(isDark),
        );
      case HistoryDayStatus.paused:
        return Icon(
          Icons.pause,
          size: 14,
          color: _pausedColor(isDark),
        );
      case HistoryDayStatus.empty:
        return const SizedBox(height: 14);
    }
  }
}

class _CalendarLegend extends StatelessWidget {
  final bool isDark;

  const _CalendarLegend({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14.w,
      runSpacing: 8.h,
      alignment: WrapAlignment.center,
      children: [
        _LegendItem(
          glyph: _StatusGlyph(status: HistoryDayStatus.done, isDark: isDark),
          label: 'Done',
          isDark: isDark,
        ),
        _LegendItem(
          glyph: _StatusGlyph(status: HistoryDayStatus.partial, isDark: isDark),
          label: 'Partial',
          isDark: isDark,
        ),
        _LegendItem(
          glyph: _StatusGlyph(status: HistoryDayStatus.missed, isDark: isDark),
          label: 'Missed',
          isDark: isDark,
        ),
        _LegendItem(
          glyph: _StatusGlyph(status: HistoryDayStatus.paused, isDark: isDark),
          label: 'Paused',
          isDark: isDark,
        ),
        _LegendItem(
          glyph: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Palette.primaryColor, width: 2),
            ),
          ),
          label: 'Today',
          isDark: isDark,
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Widget glyph;
  final String label;
  final bool isDark;

  const _LegendItem({
    required this.glyph,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        glyph,
        5.w.horizontalSpace,
        TextWidget(
          label,
          fontSize: kfsVeryTiny,
          fontWeight: w400,
          textColor: isDark ? Colors.white70 : Palette.text1,
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final HistoryDayStatus status;
  final bool isDark;

  const _StatusBadge({
    required this.status,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent;
    switch (status) {
      case HistoryDayStatus.done:
        accent = Palette.primaryColor;
      case HistoryDayStatus.partial:
        accent = _partialColor(isDark);
      case HistoryDayStatus.missed:
        accent = _missedColor(isDark);
      case HistoryDayStatus.paused:
        accent = _pausedColor(isDark);
      case HistoryDayStatus.empty:
        accent = Palette.text1;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.25 : 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextWidget(
        _statusLabel(status),
        fontSize: kfsVeryTiny,
        fontWeight: w600,
        textColor: accent,
      ),
    );
  }
}

class _SheetSlotRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String statusText;
  final String? secondaryText;
  final bool isDark;

  const _SheetSlotRow({
    required this.icon,
    required this.label,
    required this.statusText,
    required this.isDark,
    this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: isDark
            ? Palette.grey.withValues(alpha: 0.6)
            : Palette.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: Palette.primaryColor),
          ),
          10.w.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8.w,
                  runSpacing: 2.h,
                  children: [
                    TextWidget(
                      label,
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    TextWidget(
                      statusText,
                      fontSize: kfsTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
                if (secondaryText != null) ...[
                  4.h.verticalSpace,
                  TextWidget(
                    secondaryText!,
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyReportCard extends StatelessWidget {
  final MonthlyAdherenceReport report;
  final String monthTitle;
  final bool isDark;
  final bool expanded;
  final VoidCallback onToggle;

  static const List<String> _weekdayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  const _MonthlyReportCard({
    required this.report,
    required this.monthTitle,
    required this.isDark,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? Colors.white : Palette.text2;
    final subColor = isDark ? Colors.white70 : Palette.text1;
    final borderColor = isDark ? Palette.darkGrey : Palette.borderColor;
    final chipBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Palette.primaryColor.withValues(alpha: 0.08);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onToggle,
            child: Padding(
              padding: EdgeInsets.all(14.h),
              child: Row(
                children: [
                  const Icon(
                    Icons.bar_chart_rounded,
                    size: 18,
                    color: Palette.primaryColor,
                  ),
                  8.w.horizontalSpace,
                  Expanded(
                    child: TextWidget(
                      'Monthly report ($monthTitle)',
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: textColor,
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: subColor,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: borderColor),
            Padding(
              padding: EdgeInsets.all(14.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Morning & Night',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: textColor,
                  ),
                  4.h.verticalSpace,
                  TextWidget(
                    'Morning: ${report.morningLoggedDays} '
                    '${report.morningLoggedDays == 1 ? 'day' : 'days'} · '
                    'Night: ${report.nightLoggedDays} '
                    '${report.nightLoggedDays == 1 ? 'day' : 'days'}',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: subColor,
                  ),
                  12.h.verticalSpace,
                  TextWidget(
                    'By weekday (done / tracked)',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: textColor,
                  ),
                  6.h.verticalSpace,
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      for (var w = 1; w <= 7; w++)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 4.h,
                          ),
                          decoration: BoxDecoration(
                            color: chipBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: TextWidget(
                            '${_weekdayShort[w - 1]} '
                            '${report.byWeekday[w]!.doneDays}/'
                            '${report.byWeekday[w]!.totalDays}',
                            fontSize: kfsVeryTiny,
                            fontWeight: w500,
                            textColor: textColor,
                          ),
                        ),
                    ],
                  ),
                  12.h.verticalSpace,
                  TextWidget(
                    'Most used products',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: textColor,
                  ),
                  4.h.verticalSpace,
                  if (report.mostUsed.isEmpty)
                    TextWidget(
                      'No product checks logged this month.',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: subColor,
                    )
                  else
                    for (final item in report.mostUsed)
                      Padding(
                        padding: EdgeInsets.only(bottom: 2.h),
                        child: TextWidget(
                          '${item.productName} (${item.count})',
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: subColor,
                        ),
                      ),
                  if (report.leastUsed.isNotEmpty) ...[
                    10.h.verticalSpace,
                    TextWidget(
                      'Least used on shelf',
                      fontSize: kfsVeryTiny,
                      fontWeight: w600,
                      textColor: textColor,
                    ),
                    4.h.verticalSpace,
                    for (final item in report.leastUsed)
                      Padding(
                        padding: EdgeInsets.only(bottom: 2.h),
                        child: TextWidget(
                          '${item.productName} (${item.count})',
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: subColor,
                        ),
                      ),
                  ],
                  12.h.verticalSpace,
                  TextWidget(
                    'Upcoming expiries (next 30 days)',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: textColor,
                  ),
                  4.h.verticalSpace,
                  if (report.upcomingExpiries.isEmpty)
                    TextWidget(
                      'None in the next 30 days.',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: subColor,
                    )
                  else
                    for (final item in report.upcomingExpiries)
                      Padding(
                        padding: EdgeInsets.only(bottom: 2.h),
                        child: TextWidget(
                          '${item.productName} — '
                          '${DateFormat('d MMM yyyy').format(item.expiryDate)} '
                          '(${item.daysRemaining == 0 ? 'today' : 'in ${item.daysRemaining}d'})',
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: subColor,
                        ),
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SkinCorrelationsCard extends StatelessWidget {
  final List<TagCorrelationSummary> summaries;
  final int lookbackDays;
  final bool isDark;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<int> onLookbackChanged;

  const _SkinCorrelationsCard({
    required this.summaries,
    required this.lookbackDays,
    required this.isDark,
    required this.expanded,
    required this.onToggle,
    required this.onLookbackChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textColor = cs.onSurface;
    final subColor = cs.onSurfaceVariant;
    final borderColor = cs.outlineVariant.withValues(alpha: 0.5);

    return AnimatedSize(
      duration: AmPmMotion.duration(context),
      curve: AmPmMotion.emphasized,
      alignment: Alignment.topCenter,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                child: Row(
                  children: [
                    Expanded(
                      child: TextWidget(
                        'Check-in patterns',
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: textColor,
                      ),
                    ),
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 20,
                      color: subColor,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              Divider(height: 1, color: borderColor),
              Padding(
                padding: EdgeInsets.all(14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      SkinCorrelationAnalyzer.disclaimer,
                      fontSize: 11,
                      fontWeight: w400,
                      textColor: subColor,
                    ),
                    10.h.verticalSpace,
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 6.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextWidget(
                          'Preceding window:',
                          fontSize: kfsVeryTiny,
                          fontWeight: w500,
                          textColor: subColor,
                        ),
                        for (final days in const [1, 2, 3])
                          ChoiceChip(
                            label: TextWidget(
                              '${days}d',
                              fontSize: 11,
                              fontWeight: lookbackDays == days ? w600 : w400,
                              textColor: lookbackDays == days
                                  ? cs.onSecondaryContainer
                                  : textColor,
                            ),
                            selected: lookbackDays == days,
                            showCheckmark: false,
                            onSelected: (_) => onLookbackChanged(days),
                          ),
                      ],
                    ),
                    12.h.verticalSpace,
                    if (summaries.isEmpty)
                      TextWidget(
                        'No skin check-in tags logged yet. Log tags on Today to see patterns here.',
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: subColor,
                      )
                    else
                      for (var i = 0; i < summaries.length; i++) ...[
                        if (i > 0) 10.h.verticalSpace,
                        TextWidget(
                          '${summaries[i].tag} (${summaries[i].taggedDays} '
                          '${summaries[i].taggedDays == 1 ? 'day' : 'days'})',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: textColor,
                        ),
                        4.h.verticalSpace,
                        if (summaries[i].topProducts.isEmpty)
                          TextWidget(
                            'No shelf products logged in the preceding ${lookbackDays}d.',
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: subColor,
                          )
                        else
                          for (final obs in summaries[i].topProducts)
                            Padding(
                              padding: EdgeInsets.only(bottom: 2.h),
                              child: TextWidget(
                                '${obs.productName} — ${obs.precedingCount}/${obs.totalTagDays} days',
                                fontSize: kfsVeryTiny,
                                fontWeight: w400,
                                textColor: subColor,
                              ),
                            ),
                      ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
