import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

/// Starts Irritation Mode, drops any existing strong-active swap on today, and
/// recomputes today's completion flag against the new effective routine.
Future<bool> startIrritationModeWithUiEffects({
  required WidgetRef ref,
  required IrritationSeverity severity,
  required int days,
  required bool gentleRestart,
  DateTime? today,
}) async {
  final day = IrritationMode.calendarDate(today ?? DateTime.now());
  final saved = await ref.read(irritationModeProvider.notifier).start(
        severity: severity,
        days: days,
        gentleRestart: gentleRestart,
        now: day,
      );
  if (!saved) {
    Toast.showSaveErrorToast();
    return false;
  }

  final swapDropped = await ref
      .read(dayOverridesProvider.notifier)
      .dropStrongNightSwapForDate(day);
  if (!swapDropped) {
    Toast.showSaveErrorToast();
    return false;
  }

  final plan = ref.read(routinePlanProvider);
  final products = ref.read(skinCareProductProvider);
  final mode = ref.read(irritationModeProvider);
  final todayOverride =
      ref.read(dayOverridesProvider)[StreakCalculator.dateKey(day)];
  final effective = IrritationModeResolver.resolveEffectiveDay(
    plan: plan,
    products: products,
    date: day,
    mode: mode,
    dayOverride: todayOverride,
    config: ref.read(routineConfigProvider),
  );
  final logOk = await ref.read(dailyLogProvider.notifier).recomputeDoneForDate(
        date: day,
        effectiveRoutine: effective,
        pruneToEffective: false,
      );
  if (!logOk) {
    Toast.showSaveErrorToast();
  }
  return true;
}

/// Ends Irritation Mode (or its gentle restart window) early and recomputes
/// today's completion flag against the restored routine.
Future<bool> endIrritationModeWithUiEffects({
  required WidgetRef ref,
  DateTime? today,
}) async {
  final day = IrritationMode.calendarDate(today ?? DateTime.now());
  final saved = await ref.read(irritationModeProvider.notifier).endEarly();
  if (!saved) {
    Toast.showSaveErrorToast();
    return false;
  }

  final plan = ref.read(routinePlanProvider);
  final products = ref.read(skinCareProductProvider);
  final mode = ref.read(irritationModeProvider);
  final todayOverride =
      ref.read(dayOverridesProvider)[StreakCalculator.dateKey(day)];
  final effective = IrritationModeResolver.resolveEffectiveDay(
    plan: plan,
    products: products,
    date: day,
    mode: mode,
    dayOverride: todayOverride,
    config: ref.read(routineConfigProvider),
  );
  final logOk = await ref.read(dailyLogProvider.notifier).recomputeDoneForDate(
        date: day,
        effectiveRoutine: effective,
        pruneToEffective: false,
      );
  if (!logOk) {
    Toast.showSaveErrorToast();
  }
  return true;
}

/// Formats the status banner text for an active or gentle-restart
/// [IrritationMode], or returns `null` when inactive.
String? irritationBannerText({
  required IrritationMode? mode,
  required DateTime date,
}) {
  if (mode == null) return null;
  final phase = mode.phaseOn(date);
  switch (phase) {
    case IrritationPhase.active:
      final until = DateFormat('d MMM').format(mode.endDate);
      final dayNum = mode.dayNumberOn(date) ?? 1;
      return 'Irritation mode until $until (day $dayNum of ${mode.durationDays})';
    case IrritationPhase.gentleRestart:
      final until = DateFormat('d MMM').format(mode.restartEndDate);
      return 'Easing back in until $until';
    case IrritationPhase.inactive:
      return null;
  }
}

/// Shared status banner shown on Today and Routine tabs while Irritation Mode or
/// gentle restart is active.
class IrritationStatusBanner extends StatelessWidget {
  final IrritationMode mode;
  final DateTime today;
  final bool isDark;
  final VoidCallback onEndEarly;
  final String? extraLine;

  const IrritationStatusBanner({
    super.key,
    required this.mode,
    required this.today,
    required this.isDark,
    required this.onEndEarly,
    this.extraLine,
  });

  @override
  Widget build(BuildContext context) {
    final phase = mode.phaseOn(today);
    final label = irritationBannerText(mode: mode, date: today);
    if (label == null) return const SizedBox.shrink();

    final isActive = phase == IrritationPhase.active;
    final accent = isActive
        ? Palette.primaryColor
        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB));
    final actionText = isActive ? 'End early' : 'Turn off';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.45 : 0.30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isActive ? Icons.healing_outlined : Icons.trending_up_rounded,
                size: 18,
                color: accent,
              ),
              8.w.horizontalSpace,
              Expanded(
                child: TextWidget(
                  label,
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
              ),
              TextButton(
                onPressed: onEndEarly,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: TextWidget(
                  actionText,
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: accent,
                ),
              ),
            ],
          ),
          if (extraLine != null) ...[
            4.h.verticalSpace,
            TextWidget(
              extraLine!,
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

/// Bottom sheet allowing the user to start Irritation Mode from Today or
/// Settings.
Future<void> showIrritationModeSheet({
  required BuildContext context,
  required WidgetRef ref,
  DateTime? today,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final currentDate = IrritationMode.calendarDate(today ?? DateTime.now());
  final hasStrongActives = IrritationModeResolver.hasStrongActiveProducts(
    ref.read(skinCareProductProvider),
    date: currentDate,
  );
  final existingMode = ref.read(irritationModeProvider);
  final initialSeverity =
      existingMode != null && existingMode.isEffectiveOn(currentDate)
          ? existingMode.severity
          : IrritationSeverity.mild;
  final initialDays =
      existingMode != null && existingMode.isEffectiveOn(currentDate)
          ? (IrritationMode.durationChoices.contains(existingMode.durationDays)
              ? existingMode.durationDays
              : initialSeverity.suggestedDays)
          : initialSeverity.suggestedDays;
  final initialGentleRestart =
      existingMode != null && existingMode.isEffectiveOn(currentDate)
          ? existingMode.gentleRestart
          : true;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? Palette.text2 : Palette.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      var selectedSeverity = initialSeverity;
      var selectedDays = initialDays;
      var gentleRestart = initialGentleRestart;
      var saving = false;

      return StatefulBuilder(
        builder: (context, setModalState) {
          final endDate = DateTime(
            currentDate.year,
            currentDate.month,
            currentDate.day + selectedDays - 1,
          );
          final endFormatted = DateFormat('d MMM').format(endDate);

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
                    'Skin feels irritated',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  4.h.verticalSpace,
                  const TextWidget(
                    'Pause retinol and AHA while keeping gentle steps.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: Palette.text1,
                  ),
                  if (!hasStrongActives) ...[
                    10.h.verticalSpace,
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(10.h),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Palette.darkGrey.withValues(alpha: 0.35)
                            : Palette.backgroundColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? Palette.darkGrey
                              : Palette.borderColor,
                        ),
                      ),
                      child: TextWidget(
                        'Your shelf has no retinol or AHA right now. You can still turn this on as a gentle recovery reminder.',
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                    ),
                  ],
                  14.h.verticalSpace,
                  TextWidget(
                    'How strong is the irritation?',
                    fontSize: kfsTiny,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  8.h.verticalSpace,
                  Row(
                    children: [
                      for (var i = 0;
                          i < IrritationSeverity.values.length;
                          i++) ...[
                        if (i > 0) 8.w.horizontalSpace,
                        Expanded(
                          child: _ChoiceChipButton(
                            label: IrritationSeverity.values[i].label,
                            sublabel:
                                '${IrritationSeverity.values[i].suggestedDays}d',
                            selected:
                                selectedSeverity == IrritationSeverity.values[i],
                            isDark: isDark,
                            onTap: () {
                              final nextSeverity = IrritationSeverity.values[i];
                              setModalState(() {
                                selectedSeverity = nextSeverity;
                                selectedDays = nextSeverity.suggestedDays;
                              });
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  14.h.verticalSpace,
                  TextWidget(
                    'Length (until $endFormatted)',
                    fontSize: kfsTiny,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: [
                      for (final days in IrritationMode.durationChoices)
                        _DurationChipButton(
                          label: '$days days',
                          selected: selectedDays == days,
                          isDark: isDark,
                          onTap: () {
                            setModalState(() {
                              selectedDays = days;
                            });
                          },
                        ),
                    ],
                  ),
                  12.h.verticalSpace,
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              'Gentle restart afterwards',
                              fontSize: kfsTiny,
                              fontWeight: w600,
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                            2.h.verticalSpace,
                            const TextWidget(
                              'Cap retinol and AHA to 1 night each for 7 days after recovery.',
                              fontSize: kfsVeryTiny,
                              fontWeight: w400,
                              textColor: Palette.text1,
                            ),
                          ],
                        ),
                      ),
                      8.w.horizontalSpace,
                      Switch(
                        value: gentleRestart,
                        onChanged: (value) {
                          setModalState(() {
                            gentleRestart = value;
                          });
                        },
                        activeTrackColor: Palette.primaryColor,
                        activeThumbColor: Colors.white,
                      ),
                    ],
                  ),
                  12.h.verticalSpace,
                  TextWidget(
                    IrritationMode.neutralDisclaimer,
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  16.h.verticalSpace,
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setModalState(() => saving = true);
                              final ok = await startIrritationModeWithUiEffects(
                                ref: ref,
                                severity: selectedSeverity,
                                days: selectedDays,
                                gentleRestart: gentleRestart,
                                today: currentDate,
                              );
                              if (!sheetContext.mounted) return;
                              if (ok) {
                                Navigator.of(sheetContext).pop();
                              } else {
                                setModalState(() => saving = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Palette.primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: Text('Start ($selectedDays days)'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _ChoiceChipButton extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ChoiceChipButton({
    required this.label,
    required this.sublabel,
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
          padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 6.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? Palette.primaryColor
                  : (isDark ? Palette.darkGrey : Palette.borderColor),
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: TextWidget(
                  label,
                  fontSize: kfsTiny,
                  fontWeight: selected ? w600 : w500,
                  textColor: selected
                      ? Colors.white
                      : (isDark ? Colors.white : Palette.text2),
                  maxLines: 1,
                ),
              ),
              2.h.verticalSpace,
              TextWidget(
                sublabel,
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: selected
                    ? Colors.white.withValues(alpha: 0.85)
                    : Palette.text1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DurationChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _DurationChipButton({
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
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? Palette.primaryColor
                  : (isDark ? Palette.darkGrey : Palette.borderColor),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextWidget(
                label,
                fontSize: kfsVeryTiny,
                fontWeight: selected ? w600 : w500,
                textColor: selected
                    ? Colors.white
                    : (isDark ? Colors.white : Palette.text2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
