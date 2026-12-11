import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/step_timer.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/domain/tonight_decision.dart';
import 'package:am_pm/features/daily_log/presentation/history_view.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/nav_bar/nav_bar_notifier.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/reminders/presentation/views/reminders_view.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/product_alternatives.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/travel_mode.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/minimal_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/travel_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/routine/presentation/widgets/irritation_mode_sheet.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/weather/presentation/notifiers/weather_notifier.dart';
import 'package:am_pm/features/weather/presentation/widgets/today_weather_card.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

class DailyLogView extends ConsumerStatefulWidget {
  final DateTime Function()? now;
  final Future<void> Function()? onTimerFinished;

  const DailyLogView({super.key, this.now, this.onTimerFinished});

  @override
  ConsumerState<DailyLogView> createState() => _DailyLogViewState();
}

const String _todayHintDismissedKey = 'am_pm_hint_today_dismissed';

class _DailyLogViewState extends ConsumerState<DailyLogView>
    with WidgetsBindingObserver {
  late DateTime _today;
  Timer? _midnightTimer;
  late final StepTimerController _stepTimer;
  bool _showHint = false;
  final Set<WidgetSlot> _dismissedSkipReasonSlots = {};

  static DateTime _calendarDate(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _today = _calendarDate(_now());
    _stepTimer = StepTimerController(
      onChanged: () {
        if (mounted) setState(() {});
      },
      onFinish: () {
        final callback =
            widget.onTimerFinished ?? HomeWidgetService.instance.vibrateOnce;
        return callback();
      },
    );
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
    _stepTimer.dispose();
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
    final now = _now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    final delay = nextMidnight.difference(now);
    _midnightTimer = Timer(
      delay.isNegative ? const Duration(seconds: 1) : delay,
      () {
        if (!mounted) return;
        _refreshTodayIfNeeded();
        _scheduleMidnightRefresh();
      },
    );
  }

  void _refreshTodayIfNeeded() {
    ref.read(reminderSettingsProvider.notifier).clearExpiredPauseIfNeeded();
    ref.read(irritationModeProvider.notifier).clearExpiredIfNeeded();
    final nowDate = _calendarDate(_now());
    if (nowDate != _today) {
      setState(() {
        _today = nowDate;
      });
      ref.invalidate(routinePlanProvider);
      ref.invalidate(dayOverridesProvider);
      ref.invalidate(irritationModeProvider);
    }
  }

  Future<void> _applySlotOverride({
    required WidgetSlot slot,
    required SlotOverride? override,
    required RoutinePlan plan,
    required IrritationMode? irritationMode,
    required List<SkinCareProduct> products,
    bool isUndo = false,
  }) async {
    final saved = await ref.read(dayOverridesProvider.notifier).setSlotOverride(
          date: _today,
          slot: slot,
          override: override,
        );
    if (!saved) {
      Toast.showSaveErrorToast();
      return;
    }

    if (override == SlotOverride.skipSlot) {
      setState(() {
        _dismissedSkipReasonSlots.remove(slot);
      });
    } else if (isUndo || override == null) {
      setState(() {
        _dismissedSkipReasonSlots.remove(slot);
      });
    }

    final updatedOverride =
        ref.read(dayOverridesProvider)[StreakCalculator.dateKey(_today)];
    final hasAnySkippedSlot = updatedOverride?.isMorningSkipped == true ||
        updatedOverride?.isNightSkipped == true;
    final effectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: _today,
      mode: irritationMode,
      dayOverride: updatedOverride,
      config: ref.read(routineConfigProvider),
    );
    final logOk =
        await ref.read(dailyLogProvider.notifier).recomputeDoneForDate(
              date: _today,
              effectiveRoutine: effectiveRoutine,
              pruneToEffective: isUndo,
              clearSkipReason: !hasAnySkippedSlot,
            );
    if (!logOk) {
      Toast.showSaveErrorToast();
    }
  }

  Future<void> _setSkipReason({
    required WidgetSlot slot,
    required String? reason,
  }) async {
    final todayOverride =
        ref.read(dayOverridesProvider)[StreakCalculator.dateKey(_today)];
    final isSkipped = todayOverride?.isSlotSkipped(slot) == true;
    final ok = await ref.read(dailyLogProvider.notifier).setSkipReason(
          date: _today,
          reason: reason,
          isSkipped: isSkipped,
        );
    if (!ok) {
      Toast.showSaveErrorToast();
    }
  }

  void _showAdjustSheet({
    required BuildContext context,
    required WidgetSlot slot,
    required DayRoutine modeBaselineDayRoutine,
    required DayRoutine effectiveDayRoutine,
    required RoutinePlan plan,
    required IrritationMode? irritationMode,
    required List<SkinCareProduct> products,
    required bool isDark,
  }) {
    final isMorning = slot == WidgetSlot.morning;
    final currentSteps = isMorning ? effectiveDayRoutine.am : effectiveDayRoutine.pm;
    final canSkipActive =
        DayOverrideResolver.hasRemovableActiveOrMask(currentSteps);
    final isIrritationActive =
        irritationMode != null && irritationMode.isActiveOn(_today);
    final availableSwaps = isMorning
        ? const <NightSwapType>[]
        : DayOverrideResolver.availableNightSwaps(
            products: products,
            date: _today,
            allowStrongActives: !isIrritationActive,
          );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? Palette.text2 : Palette.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
            ),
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
                  TextWidget(
                    isMorning ? 'Adjust Morning' : 'Adjust Night',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  4.h.verticalSpace,
                  const TextWidget(
                    'Today only. Your weekly schedule stays the same.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: Palette.text1,
                  ),
                  14.h.verticalSpace,
                  if (canSkipActive) ...[
                    _AdjustOptionTile(
                      icon: Icons.spa_outlined,
                      title: isMorning
                          ? "Skip today's active"
                          : "Skip tonight's active",
                      subtitle:
                          'Removes strong actives and masks today. Gentle steps stay.',
                      isDark: isDark,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _applySlotOverride(
                          slot: slot,
                          override: SlotOverride.skipActive,
                          plan: plan,
                          irritationMode: irritationMode,
                          products: products,
                        );
                      },
                    ),
                    8.h.verticalSpace,
                  ],
                  _AdjustOptionTile(
                    icon: Icons.pause_circle_outline,
                    title: 'Skip this routine',
                    subtitle:
                        'Excused for today and neutral for your streak.',
                    isDark: isDark,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _applySlotOverride(
                        slot: slot,
                        override: SlotOverride.skipSlot,
                        plan: plan,
                        irritationMode: irritationMode,
                        products: products,
                      );
                    },
                  ),
                  if (!isMorning && availableSwaps.isNotEmpty) ...[
                    8.h.verticalSpace,
                    _AdjustOptionTile(
                      icon: Icons.swap_horiz_rounded,
                      title: 'Swap tonight',
                      subtitle:
                          'Switch tonight to another night type from your shelf.',
                      isDark: isDark,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _showSwapNightSheet(
                          context: context,
                          modeBaselineDayRoutine: modeBaselineDayRoutine,
                          effectiveDayRoutine: effectiveDayRoutine,
                          plan: plan,
                          irritationMode: irritationMode,
                          products: products,
                          availableSwaps: availableSwaps,
                          isDark: isDark,
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSwapNightSheet({
    required BuildContext context,
    required DayRoutine modeBaselineDayRoutine,
    required DayRoutine effectiveDayRoutine,
    required RoutinePlan plan,
    required IrritationMode? irritationMode,
    required List<SkinCareProduct> products,
    required List<NightSwapType> availableSwaps,
    required bool isDark,
  }) {
    final swapWarnings = DayOverrideResolver.nightSwapWarnings(plan);
    final plannedSwapType =
        NightSwapType.fromPmLabel(modeBaselineDayRoutine.pmLabel);
    final currentSwapType =
        NightSwapType.fromPmLabel(effectiveDayRoutine.pmLabel);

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
                TextWidget(
                  'Swap tonight',
                  fontSize: kfsMedium,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
                4.h.verticalSpace,
                const TextWidget(
                  'Choose a night type from your shelf for tonight only.',
                  fontSize: kfsVeryTiny,
                  fontWeight: w400,
                  textColor: Palette.text1,
                ),
                if (swapWarnings.isNotEmpty) ...[
                  12.h.verticalSpace,
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(10.h),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Palette.darkGrey.withValues(alpha: 0.35)
                          : Palette.backgroundColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? Palette.darkGrey : Palette.borderColor,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < swapWarnings.length; i++) ...[
                          if (i > 0) 4.h.verticalSpace,
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.info_outline,
                                  size: 14,
                                  color: Palette.text1,
                                ),
                              ),
                              6.w.horizontalSpace,
                              Expanded(
                                child: TextWidget(
                                  swapWarnings[i].message,
                                  fontSize: kfsVeryTiny,
                                  fontWeight: w400,
                                  textColor: isDark
                                      ? Colors.white70
                                      : Palette.text1,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                14.h.verticalSpace,
                for (var i = 0; i < availableSwaps.length; i++) ...[
                  if (i > 0) 8.h.verticalSpace,
                  Builder(
                    builder: (_) {
                      final type = availableSwaps[i];
                      final preview = DayOverrideResolver.apply(
                        planned: modeBaselineDayRoutine,
                        products: products,
                        date: _today,
                        override: DaySlotOverrides(night: type.override),
                        config: ref.read(routineConfigProvider),
                      );
                      final previewText = preview.pm.isEmpty
                          ? 'No night steps'
                          : preview.pm
                              .map((s) => s.product.name)
                              .join(' > ');
                      final isCurrent = currentSwapType == type;
                      final isPlanned = plannedSwapType == type;

                      return _AdjustOptionTile(
                        icon: isCurrent
                            ? Icons.check_circle_outline
                            : Icons.nightlight_outlined,
                        title: isPlanned
                            ? '${type.pmLabel} (planned)'
                            : type.pmLabel,
                        subtitle: previewText,
                        trailingLabel: isCurrent ? 'Current' : null,
                        isDark: isDark,
                        onTap: isCurrent
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                _applySlotOverride(
                                  slot: WidgetSlot.night,
                                  override: isPlanned ? null : type.override,
                                  plan: plan,
                                  irritationMode: irritationMode,
                                  products: products,
                                  isUndo: isPlanned,
                                );
                              },
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(navNotifier, (_, next) {
      if (next == 0) {
        _refreshTodayIfNeeded();
      }
    });

    final products = ref.watch(skinCareProductProvider);
    final config = ref.watch(routineConfigProvider);
    final minimalMode = ref.watch(minimalModeProvider);
    final plan = ref.watch(routinePlanProvider);
    final logs = ref.watch(dailyLogProvider);
    final reminderSettings = ref.watch(reminderSettingsProvider);
    final overrides = ref.watch(dayOverridesProvider);
    final irritationMode = ref.watch(irritationModeProvider);
    final travelMode = ref.watch(travelModeProvider);
    final onlineFeatures = ref.watch(onlineFeaturesProvider);
    final weatherSettings = ref.watch(weatherProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final formattedDate = DateFormat('EEEE, d MMM yyyy').format(_today);
    final plannedDayRoutine = plan.forDate(_today);
    final modeBaselineDayRoutine = IrritationModeResolver.applyToDay(
      planned: plannedDayRoutine,
      plan: plan,
      date: _today,
      mode: irritationMode,
    );
    final todayKey = StreakCalculator.dateKey(_today);
    final todayOverride = overrides[todayKey];
    final resolvedDayRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: _today,
      mode: irritationMode,
      dayOverride: todayOverride,
      config: config,
    );
    final isTravelActive = travelMode != null && travelMode.isActiveOn(_today);
    final dayRoutine = isTravelActive
        ? TravelMode.buildLighterRoutine(resolvedDayRoutine)
        : resolvedDayRoutine;
    final record = logs[todayKey] ?? const DailyLogRecord();

    final isIrritationActive =
        irritationMode != null && irritationMode.isActiveOn(_today);
    final isIrritationEffective =
        irritationMode != null && irritationMode.isEffectiveOn(_today);
    final hasStrongActives = IrritationModeResolver.hasStrongActiveProducts(
      products,
      date: _today,
    );

    final amPlanIds = dayRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = dayRoutine.pm.map((step) => step.product.id).toSet();
    final checkedAmIds = record.amCheckedIds.intersection(amPlanIds);
    final checkedPmIds = record.pmCheckedIds.intersection(pmPlanIds);

    final amDone =
        dayRoutine.am.isNotEmpty && checkedAmIds.length == dayRoutine.am.length;
    final pmDone =
        dayRoutine.pm.isNotEmpty && checkedPmIds.length == dayRoutine.pm.length;
    final canAdjustMorning = !amDone &&
        todayOverride?.isMorningSkipped != true &&
        modeBaselineDayRoutine.am.isNotEmpty;
    final canAdjustNight = !pmDone &&
        todayOverride?.isNightSkipped != true &&
        (modeBaselineDayRoutine.pm.isNotEmpty ||
            DayOverrideResolver.availableNightSwaps(
              products: products,
              date: _today,
              allowStrongActives: !isIrritationActive,
            ).length >
                1);

    final doneDates = {
      for (final entry in logs.entries)
        if (entry.value.done) entry.key,
    };
    final excusedDates = reminderSettings.pausedDates.union(
      DayOverrideCodec.fullySkippedDates(overrides),
    );
    final streak = StreakCalculator.current(
      doneDates,
      _today,
      skippedDates: excusedDates,
    );
    final streakText = 'Streak: $streak ${streak == 1 ? 'day' : 'days'}';
    // No label on an excused (paused / fully skipped) day, so nothing reads as a streak status then.
    final milestone = excusedDates.contains(StreakCalculator.dateKey(_today))
        ? null
        : StreakCalculator.milestoneFor(streak);

    final nightRecoveryNote = isIrritationActive &&
            todayOverride?.isNightSkipped != true &&
            dayRoutine.pmLabel == IrritationModeResolver.recoveryNightLabel
        ? (hasStrongActives
            ? 'Strong actives paused. Keeping gentle steps.'
            : 'No strong actives on shelf to pause. Keeping gentle steps.')
        : null;

    final dayAlternatives = ProductAlternativesFinder.findForDay(
      shelf: products,
      effectiveDay: dayRoutine,
      today: _today,
      isIrritationActive: isIrritationActive,
    );
    final morningAlternativesNote =
        TonightDecisionBuilder.morningAlternativesNote(dayAlternatives);
    final tonightDecision = TonightDecisionBuilder.build(
      plannedDay: plannedDayRoutine,
      effectiveDay: dayRoutine,
      shelf: products,
      today: _today,
      irritationMode: irritationMode,
      todayOverride: todayOverride,
      dayAlternatives: dayAlternatives,
    );

    final currentSlot = WidgetSummaryBuilder.slotForTime(_now());
    final isCurrentMorning = currentSlot == WidgetSlot.morning;
    final currentSteps = isCurrentMorning ? dayRoutine.am : dayRoutine.pm;
    final currentSlotDone = isCurrentMorning ? amDone : pmDone;
    final currentSlotSkipped = isCurrentMorning
        ? todayOverride?.isMorningSkipped == true
        : todayOverride?.isNightSkipped == true;

    Widget buildMorningCard() => _ChecklistSectionCard(
          slot: WidgetSlot.morning,
          title: 'Morning',
          icon: Icons.wb_sunny_outlined,
          noteText: minimalMode ? null : morningAlternativesNote,
          steps: dayRoutine.am,
          checkedIds: checkedAmIds,
          activeOverride: todayOverride?.morning,
          skipReason: record.skipReason,
          showSkipReasonChips: todayOverride?.isMorningSkipped == true &&
              !_dismissedSkipReasonSlots.contains(WidgetSlot.morning),
          showProductNotes: !minimalMode,
          activeTimerKey: _stepTimer.activeKey,
          timerRemainingSeconds: _stepTimer.remainingSeconds,
          onStartTimer: (key, minutes) =>
              _stepTimer.start(key, minutes: minutes),
          onCancelTimer: _stepTimer.cancel,
          isDark: isDark,
          onSelectSkipReason: (reason) => _setSkipReason(
            slot: WidgetSlot.morning,
            reason: reason,
          ),
          onDismissSkipReason: () {
            setState(() {
              _dismissedSkipReasonSlots.add(WidgetSlot.morning);
            });
          },
          onAdjust: canAdjustMorning
              ? () => _showAdjustSheet(
                    context: context,
                    slot: WidgetSlot.morning,
                    modeBaselineDayRoutine: modeBaselineDayRoutine,
                    effectiveDayRoutine: dayRoutine,
                    plan: plan,
                    irritationMode: irritationMode,
                    products: products,
                    isDark: isDark,
                  )
              : null,
          onUndoOverride: todayOverride?.morning != null
              ? () => _applySlotOverride(
                    slot: WidgetSlot.morning,
                    override: null,
                    plan: plan,
                    irritationMode: irritationMode,
                    products: products,
                    isUndo: true,
                  )
              : null,
          onToggle: (productId) async {
            final ok = await ref.read(dailyLogProvider.notifier).toggleStep(
                  date: _today,
                  isMorning: true,
                  productId: productId,
                  dayRoutine: dayRoutine,
                );
            if (!ok) {
              Toast.showSaveErrorToast();
            }
          },
        );

    Widget buildNightCard() => _ChecklistSectionCard(
          slot: WidgetSlot.night,
          title: 'Night',
          icon: Icons.nightlight_outlined,
          badgeLabel: todayOverride?.isNightSkipped == true
              ? null
              : dayRoutine.pmLabel,
          noteText: minimalMode ? null : nightRecoveryNote,
          steps: dayRoutine.pm,
          checkedIds: checkedPmIds,
          activeOverride: todayOverride?.night,
          skipReason: record.skipReason,
          showSkipReasonChips: todayOverride?.isNightSkipped == true &&
              !_dismissedSkipReasonSlots.contains(WidgetSlot.night),
          showProductNotes: !minimalMode,
          activeTimerKey: _stepTimer.activeKey,
          timerRemainingSeconds: _stepTimer.remainingSeconds,
          onStartTimer: (key, minutes) =>
              _stepTimer.start(key, minutes: minutes),
          onCancelTimer: _stepTimer.cancel,
          isDark: isDark,
          onSelectSkipReason: (reason) => _setSkipReason(
            slot: WidgetSlot.night,
            reason: reason,
          ),
          onDismissSkipReason: () {
            setState(() {
              _dismissedSkipReasonSlots.add(WidgetSlot.night);
            });
          },
          onAdjust: canAdjustNight
              ? () => _showAdjustSheet(
                    context: context,
                    slot: WidgetSlot.night,
                    modeBaselineDayRoutine: modeBaselineDayRoutine,
                    effectiveDayRoutine: dayRoutine,
                    plan: plan,
                    irritationMode: irritationMode,
                    products: products,
                    isDark: isDark,
                  )
              : null,
          onUndoOverride: todayOverride?.night != null
              ? () => _applySlotOverride(
                    slot: WidgetSlot.night,
                    override: null,
                    plan: plan,
                    irritationMode: irritationMode,
                    products: products,
                    isUndo: true,
                  )
              : null,
          onToggle: (productId) async {
            final ok = await ref.read(dailyLogProvider.notifier).toggleStep(
                  date: _today,
                  isMorning: false,
                  productId: productId,
                  dayRoutine: dayRoutine,
                );
            if (!ok) {
              Toast.showSaveErrorToast();
            }
          },
        );

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 72 + 44 * (textScale - 1.0).clamp(0.0, 1.5),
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
                if (_showHint && !minimalMode)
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
                children: minimalMode
                    ? [
                        isCurrentMorning ? buildMorningCard() : buildNightCard(),
                        if (!currentSlotSkipped && currentSteps.isNotEmpty) ...[
                          16.h.verticalSpace,
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: currentSlotDone
                                  ? null
                                  : () async {
                                      final ok = await ref
                                          .read(dailyLogProvider.notifier)
                                          .markSlotDone(
                                            date: _today,
                                            slot: currentSlot,
                                            dayRoutine: dayRoutine,
                                          );
                                      if (!ok) {
                                        Toast.showSaveErrorToast();
                                      }
                                    },
                              icon: Icon(
                                currentSlotDone
                                    ? Icons.check_circle_outline
                                    : Icons.check_rounded,
                                size: 22,
                              ),
                              label: Text(
                                currentSlotDone
                                    ? '${currentSlot.displayName} done'
                                    : 'Done',
                                textAlign: TextAlign.center,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Palette.primaryColor,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: Palette.primaryColor
                                    .withValues(alpha: isDark ? 0.30 : 0.18),
                                disabledForegroundColor: isDark
                                    ? Colors.white70
                                    : Palette.primaryColor,
                                minimumSize: const Size(double.infinity, 56),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 14.h,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ]
                    : [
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
                          milestone: milestone,
                          isDark: isDark,
                        ),
                        if (isIrritationEffective) ...[
                          12.h.verticalSpace,
                          IrritationStatusBanner(
                            mode: irritationMode,
                            today: _today,
                            isDark: isDark,
                            onEndEarly: () => endIrritationModeWithUiEffects(
                              ref: ref,
                              today: _today,
                            ),
                          ),
                        ],
                        if (onlineFeatures &&
                            weatherSettings.enabled &&
                            weatherSettings.location != null) ...[
                          12.h.verticalSpace,
                          TodayWeatherCard(
                            effectiveDay: dayRoutine,
                            config: config,
                            isIrritationActive: isIrritationActive,
                            isDark: isDark,
                          ),
                        ],
                        14.h.verticalSpace,
                        buildMorningCard(),
                        14.h.verticalSpace,
                        _TonightDecisionCard(
                          decision: tonightDecision,
                          isDark: isDark,
                        ),
                        14.h.verticalSpace,
                        buildNightCard(),
                        14.h.verticalSpace,
                        _SkinCheckInCard(
                          selectedTags: record.skinCheckIn,
                          isDark: isDark,
                          onToggleTag: (tag) async {
                            final ok = await ref
                                .read(dailyLogProvider.notifier)
                                .toggleSkinCheckInTag(
                                  date: _today,
                                  tag: tag,
                                );
                            if (!ok) {
                              Toast.showSaveErrorToast();
                            }
                          },
                          onClear: () async {
                            final ok = await ref
                                .read(dailyLogProvider.notifier)
                                .clearSkinCheckIn(date: _today);
                            if (!ok) {
                              Toast.showSaveErrorToast();
                            }
                          },
                        ),
                        if (!isIrritationEffective) ...[
                          14.h.verticalSpace,
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => showIrritationModeSheet(
                                context: context,
                                ref: ref,
                                today: _today,
                              ),
                              icon:
                                  const Icon(Icons.healing_outlined, size: 18),
                              label: const Text(
                                'Skin feels irritated',
                                textAlign: TextAlign.center,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Palette.primaryColor,
                                side: BorderSide(
                                  color: isDark
                                      ? Palette.darkGrey
                                      : Palette.borderColor,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 12.h),
                              ),
                            ),
                          ),
                        ],
                      ],
              ),
            ),
    );
  }
}

class _AdjustOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailingLabel;
  final bool isDark;
  final VoidCallback? onTap;

  const _AdjustOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.onTap,
    this.trailingLabel,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Material(
      color: isDark
          ? Palette.grey.withValues(alpha: 0.6)
          : Palette.backgroundColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: disabled
                  ? Palette.primaryColor.withValues(alpha: 0.45)
                  : (isDark ? Palette.darkGrey : Palette.borderColor),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  icon,
                  size: 18,
                  color: Palette.primaryColor,
                ),
              ),
              10.w.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.w,
                      runSpacing: 2.h,
                      children: [
                        TextWidget(
                          title,
                          fontSize: kfsTiny,
                          fontWeight: w600,
                          textColor: isDark ? Colors.white : Palette.text2,
                        ),
                        if (trailingLabel != null)
                          TextWidget(
                            trailingLabel!,
                            fontSize: kfsVeryTiny,
                            fontWeight: w600,
                            textColor: Palette.primaryColor,
                          ),
                      ],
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
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakLine extends StatelessWidget {
  final int streak;
  final String label;
  final int? milestone;
  final bool isDark;

  const _StreakLine({
    required this.streak,
    required this.label,
    required this.isDark,
    this.milestone,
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(
                  label,
                  fontSize: kfsTiny,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
                if (milestone != null) ...[
                  2.h.verticalSpace,
                  TextWidget(
                    '$milestone-day streak',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: Palette.primaryColor,
                  ),
                  TextWidget(
                    'Nice and steady.',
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

class _OverrideBanner extends StatelessWidget {
  final SlotOverride slotOverride;
  final bool isDark;
  final VoidCallback onUndo;

  const _OverrideBanner({
    required this.slotOverride,
    required this.isDark,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.18 : 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.35 : 0.25),
        ),
      ),
      child: Row(
        children: [
          Icon(
            slotOverride.isSwap
                ? Icons.swap_horiz_rounded
                : Icons.pause_circle_outline,
            size: 16,
            color: accent,
          ),
          8.w.horizontalSpace,
          Expanded(
            child: TextWidget(
              slotOverride.bannerText,
              fontSize: kfsVeryTiny,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
          ),
          Tooltip(
            message: 'Undo',
            child: TextButton(
              onPressed: onUndo,
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: TextWidget(
                'Undo',
                fontSize: kfsVeryTiny,
                fontWeight: w600,
                textColor: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistSectionCard extends StatelessWidget {
  final WidgetSlot slot;
  final String title;
  final IconData icon;
  final String? badgeLabel;
  final String? noteText;
  final List<RoutineStep> steps;
  final Set<int> checkedIds;
  final SlotOverride? activeOverride;
  final String? skipReason;
  final bool showSkipReasonChips;
  final bool showProductNotes;
  final String? activeTimerKey;
  final int timerRemainingSeconds;
  final void Function(String key, int minutes) onStartTimer;
  final VoidCallback onCancelTimer;
  final bool isDark;
  final ValueChanged<String?>? onSelectSkipReason;
  final VoidCallback? onDismissSkipReason;
  final VoidCallback? onAdjust;
  final VoidCallback? onUndoOverride;
  final ValueChanged<int> onToggle;

  const _ChecklistSectionCard({
    required this.slot,
    required this.title,
    required this.icon,
    required this.steps,
    required this.checkedIds,
    required this.activeTimerKey,
    required this.timerRemainingSeconds,
    required this.onStartTimer,
    required this.onCancelTimer,
    required this.isDark,
    required this.onToggle,
    this.badgeLabel,
    this.noteText,
    this.activeOverride,
    this.skipReason,
    this.showSkipReasonChips = false,
    this.showProductNotes = true,
    this.onSelectSkipReason,
    this.onDismissSkipReason,
    this.onAdjust,
    this.onUndoOverride,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isSkipped = activeOverride == SlotOverride.skipSlot;
    final checkedCount = steps
        .where((step) => checkedIds.contains(step.product.id))
        .length;
    final allChecked = steps.isNotEmpty && checkedCount == steps.length;

    return AnimatedContainer(
      duration: AmPmMotion.duration(context),
      curve: AmPmMotion.emphasized,
      width: double.infinity,
      padding: EdgeInsets.all(16.h),
      decoration: BoxDecoration(
        color: allChecked
            ? cs.secondaryContainer.withValues(alpha: 0.42)
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: allChecked
              ? cs.primary.withValues(alpha: 0.35)
              : cs.outlineVariant.withValues(alpha: 0.5),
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
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8.w,
                  runSpacing: 4.h,
                  children: [
                    TextWidget(
                      title,
                      fontSize: kfsMedium,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    if (badgeLabel != null)
                      _PmLabelChip(
                        label: badgeLabel!,
                        isDark: isDark,
                      ),
                  ],
                ),
              ),
              if (!isSkipped && steps.isNotEmpty) ...[
                8.w.horizontalSpace,
                TextWidget(
                  '$checkedCount/${steps.length}',
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: allChecked
                      ? Palette.primaryColor
                      : Palette.text1,
                ),
              ],
              if (onAdjust != null)
                IconButton(
                  tooltip: 'Adjust $title',
                  icon: Icon(
                    Icons.more_horiz,
                    size: 20,
                    color: isDark ? Colors.white70 : Palette.text1,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: onAdjust,
                ),
            ],
          ),
          if (noteText != null) ...[
            6.h.verticalSpace,
            TextWidget(
              noteText!,
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
          if (activeOverride != null && onUndoOverride != null) ...[
            10.h.verticalSpace,
            _OverrideBanner(
              slotOverride: activeOverride!,
              isDark: isDark,
              onUndo: onUndoOverride!,
            ),
          ],
          if (isSkipped && showSkipReasonChips && onSelectSkipReason != null) ...[
            10.h.verticalSpace,
            _SkipReasonChips(
              selectedReason: skipReason,
              isDark: isDark,
              onSelect: onSelectSkipReason!,
              onDismiss: onDismissSkipReason,
            ),
          ] else if (isSkipped && skipReason != null) ...[
            8.h.verticalSpace,
            TextWidget(
              'Reason: $skipReason',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
          if (!isSkipped) ...[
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
                    Builder(
                      builder: (_) {
                        final step = steps[i];
                        final timerKey =
                            '${slot.name}:${step.product.id}:$i';
                        final isTimerRunning = activeTimerKey == timerKey &&
                            timerRemainingSeconds > 0;
                        return _ChecklistStepRow(
                          step: step,
                          isChecked: checkedIds.contains(step.product.id),
                          showNote: showProductNotes,
                          isTimerRunning: isTimerRunning,
                          timerRemainingSeconds:
                              isTimerRunning ? timerRemainingSeconds : 0,
                          onStartTimer: step.product.waitMinutes > 0
                              ? () => onStartTimer(
                                    timerKey,
                                    step.product.waitMinutes,
                                  )
                              : null,
                          onCancelTimer: onCancelTimer,
                          isDark: isDark,
                          onToggle: () => onToggle(step.product.id),
                        );
                      },
                    ),
                  ],
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _SkipReasonChips extends StatelessWidget {
  final String? selectedReason;
  final bool isDark;
  final ValueChanged<String?> onSelect;
  final VoidCallback? onDismiss;

  const _SkipReasonChips({
    required this.selectedReason,
    required this.isDark,
    required this.onSelect,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final chipBg =
        isDark ? Palette.darkGrey.withValues(alpha: 0.25) : Palette.backgroundColor;
    final selectedBg = Palette.primaryColor.withValues(alpha: 0.18);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextWidget(
                'Reason (optional)',
                fontSize: kfsVeryTiny,
                fontWeight: w500,
                textColor: isDark ? Colors.white70 : Palette.text1,
              ),
            ),
            if (onDismiss != null)
              IconButton(
                tooltip: 'Dismiss reason',
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: isDark ? Colors.white70 : Palette.text1,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                onPressed: onDismiss,
              ),
          ],
        ),
        4.h.verticalSpace,
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: [
            for (final reason in kSkipReasons)
              ChoiceChip(
                label: TextWidget(
                  reason,
                  fontSize: kfsVeryTiny,
                  fontWeight: selectedReason == reason ? w600 : w400,
                  textColor: selectedReason == reason
                      ? Palette.primaryColor
                      : (isDark ? Colors.white : Palette.text2),
                ),
                selected: selectedReason == reason,
                showCheckmark: false,
                backgroundColor: chipBg,
                selectedColor: selectedBg,
                side: BorderSide(
                  color: selectedReason == reason
                      ? Palette.primaryColor
                      : (isDark ? Palette.darkGrey : Palette.borderColor),
                ),
                onSelected: (_) {
                  onSelect(selectedReason == reason ? null : reason);
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _ChecklistStepRow extends StatelessWidget {
  final RoutineStep step;
  final bool isChecked;
  final bool showNote;
  final bool isTimerRunning;
  final int timerRemainingSeconds;
  final VoidCallback? onStartTimer;
  final VoidCallback? onCancelTimer;
  final bool isDark;
  final VoidCallback onToggle;

  const _ChecklistStepRow({
    required this.step,
    required this.isChecked,
    required this.isDark,
    required this.onToggle,
    this.showNote = true,
    this.isTimerRunning = false,
    this.timerRemainingSeconds = 0,
    this.onStartTimer,
    this.onCancelTimer,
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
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
                      if (showNote && step.product.note != null) ...[
                        2.h.verticalSpace,
                        TextWidget(
                          step.product.note!,
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: typeColor,
                        ),
                      ],
                      if (showNote)
                        TextWidget(
                          step.detailLabel,
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: typeColor,
                        ),
                      if (step.product.waitMinutes > 0) ...[
                        6.h.verticalSpace,
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8.w,
                          runSpacing: 4.h,
                          children: isTimerRunning
                              ? [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.timer_outlined,
                                        size: 16,
                                        color: Palette.primaryColor,
                                      ),
                                      4.w.horizontalSpace,
                                      TextWidget(
                                        StepTimerController.formatDuration(
                                          timerRemainingSeconds,
                                        ),
                                        fontSize: kfsVeryTiny,
                                        fontWeight: w600,
                                        textColor: Palette.primaryColor,
                                      ),
                                    ],
                                  ),
                                  OutlinedButton(
                                    onPressed: onCancelTimer,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark
                                          ? Colors.white70
                                          : Palette.text2,
                                      side: BorderSide(
                                        color: isDark
                                            ? Palette.darkGrey
                                            : Palette.borderColor,
                                      ),
                                      minimumSize: const Size(48, 36),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10.w,
                                        vertical: 4.h,
                                      ),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Cancel'),
                                  ),
                                ]
                              : [
                                  OutlinedButton.icon(
                                    onPressed: onStartTimer,
                                    icon: const Icon(
                                      Icons.timer_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Start timer'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Palette.primaryColor,
                                      side: BorderSide(
                                        color: Palette.primaryColor
                                            .withValues(alpha: 0.45),
                                      ),
                                      minimumSize: const Size(48, 36),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10.w,
                                        vertical: 4.h,
                                      ),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                  TextWidget(
                                    '${step.product.waitMinutes} min',
                                    fontSize: kfsVeryTiny,
                                    fontWeight: w400,
                                    textColor: typeColor,
                                  ),
                                ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkinCheckInCard extends StatelessWidget {
  final Set<String> selectedTags;
  final bool isDark;
  final ValueChanged<String> onToggleTag;
  final VoidCallback onClear;

  const _SkinCheckInCard({
    required this.selectedTags,
    required this.isDark,
    required this.onToggleTag,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chipBg = cs.surfaceContainerHigh;
    final selectedBg = cs.secondaryContainer;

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
          Row(
            children: [
              Expanded(
                child: TextWidget(
                  'How is your skin today?',
                  fontSize: kfsTiny,
                  fontWeight: w600,
                  textColor: cs.onSurface,
                ),
              ),
              if (selectedTags.isNotEmpty)
                TextButton(
                  onPressed: onClear,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.symmetric(horizontal: 8.w),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Clear'),
                ),
            ],
          ),
          6.h.verticalSpace,
          Wrap(
            spacing: 6.w,
            runSpacing: 6.h,
            children: [
              for (final tag in kSkinCheckInTags)
                FilterChip(
                  label: TextWidget(
                    tag,
                    fontSize: kfsVeryTiny,
                    fontWeight: selectedTags.contains(tag) ? w600 : w400,
                    textColor: selectedTags.contains(tag)
                        ? cs.onSecondaryContainer
                        : cs.onSurface,
                  ),
                  selected: selectedTags.contains(tag),
                  checkmarkColor: cs.onSecondaryContainer,
                  backgroundColor: chipBg,
                  selectedColor: selectedBg,
                  side: BorderSide(
                    color: selectedTags.contains(tag)
                        ? cs.primary.withValues(alpha: 0.4)
                        : cs.outlineVariant,
                  ),
                  onSelected: (_) => onToggleTag(tag),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TonightDecisionCard extends StatelessWidget {
  final TonightDecision decision;
  final bool isDark;

  const _TonightDecisionCard({
    required this.decision,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.h),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.55),
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: cs.onPrimaryContainer,
              ),
              8.w.horizontalSpace,
              Expanded(
                child: TextWidget(
                  decision.headline,
                  fontSize: kfsTiny,
                  fontWeight: w600,
                  textColor: cs.onPrimaryContainer,
                ),
              ),
            ],
          ),
          6.h.verticalSpace,
          TextWidget(
            decision.summary,
            fontSize: kfsVeryTiny,
            fontWeight: w500,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          for (final reason in decision.reasons) ...[
            6.h.verticalSpace,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline,
                    size: 14,
                    color: Palette.primaryColor,
                  ),
                ),
                6.w.horizontalSpace,
                Expanded(
                  child: TextWidget(
                    reason,
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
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
