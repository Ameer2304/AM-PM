import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/nav_bar/nav_bar_notifier.dart';
import 'package:am_pm/features/routine/domain/active_rules.dart';
import 'package:am_pm/features/routine/domain/zone_routine.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_date_preview.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/weekly_plan_formatter.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/routine/presentation/widgets/irritation_mode_sheet.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

class RoutineView extends ConsumerStatefulWidget {
  const RoutineView({super.key});

  @override
  ConsumerState<RoutineView> createState() => _RoutineViewState();
}

class _RoutineViewState extends ConsumerState<RoutineView> {
  static const List<String> _weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  late int _selectedWeekday;
  DateTime? _previewDate;

  @override
  void initState() {
    super.initState();
    _selectedWeekday = DateTime.now().weekday;
  }

  Future<void> _onPickPreviewDate(DateTime today) async {
    final firstDate = IrritationMode.calendarDate(today);
    final lastDate = DateTime(
      firstDate.year,
      firstDate.month,
      firstDate.day + RoutineDatePreview.maxPreviewDays,
    );
    final initialDate = (_previewDate != null &&
            !_previewDate!.isBefore(firstDate) &&
            !_previewDate!.isAfter(lastDate))
        ? _previewDate!
        : firstDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Preview a date',
    );
    if (picked != null && mounted) {
      setState(() {
        _previewDate = IrritationMode.calendarDate(picked);
      });
    }
  }

  Future<void> _onSharePlan() async {
    if (ref.read(skinCareProductProvider).isEmpty) {
      Toast.showWarningToast(message: 'Add products first.');
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: formatWeeklyPlan(ref.read(routinePlanProvider)),
          subject: 'AM/PM weekly plan',
        ),
      );
    } catch (e) {
      AppLogger.logError('Share weekly plan failed: $e', tag: 'Routine');
      Toast.showSaveErrorToast();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(navNotifier, (_, next) {
      if (next != 1 && _previewDate != null) {
        setState(() {
          _previewDate = null;
        });
      }
    });

    final products = ref.watch(skinCareProductProvider);
    final plan = ref.watch(routinePlanProvider);
    final config = ref.watch(routineConfigProvider);
    final dayOverrides = ref.watch(dayOverridesProvider);
    final irritationMode = ref.watch(irritationModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final today = IrritationMode.calendarDate(now);
    final todayWeekday = today.weekday;
    final preview = _previewDate != null
        ? previewRoutineFor(
            _previewDate!,
            products,
            config,
            irritationMode,
            today: today,
            dayOverrides: dayOverrides,
          )
        : null;
    final isIrritationEffective =
        irritationMode != null && irritationMode.isEffectiveOn(today);

    String? bannerExtraLine;
    String? nightRestartNote;
    if (isIrritationEffective && irritationMode.gentleRestart) {
      final restartWindow = IrritationModeResolver.analyzeRestartWindow(
        plan: plan,
        mode: irritationMode,
      );
      final cappedDays = restartWindow.where((d) => d.isCapped).toList();
      final isInRestart = irritationMode.isInGentleRestartOn(today);
      final rangeText =
          '${DateFormat('d MMM').format(irritationMode.restartStartDate)}–'
          '${DateFormat('d MMM').format(irritationMode.restartEndDate)}';
      if (cappedDays.isEmpty) {
        bannerExtraLine = isInRestart
            ? 'Max 1 Retinol night and 1 AHA night this week.'
            : 'Gentle restart ($rangeText): max 1 Retinol & 1 AHA night.';
      } else {
        final cappedText = cappedDays
            .map((d) => DateFormat('E d MMM').format(d.date))
            .join(', ');
        bannerExtraLine = isInRestart
            ? 'Max 1 Retinol & 1 AHA this week ($cappedText capped to Rest night).'
            : 'Gentle restart ($rangeText): max 1 Retinol & 1 AHA ($cappedText capped to Rest night).';
      }

      GentleRestartDayInfo? selectedRestartDay;
      for (final item in restartWindow) {
        if (item.date.weekday == _selectedWeekday) {
          selectedRestartDay = item;
          break;
        }
      }
      if (selectedRestartDay != null &&
          (selectedRestartDay.isCapped ||
              selectedRestartDay.plannedLabel == 'Retinol night' ||
              selectedRestartDay.plannedLabel == 'AHA night')) {
        final dateLabel = DateFormat('E d MMM').format(selectedRestartDay.date);
        final prefix = isInRestart ? 'Restart week' : 'Following week';
        nightRestartNote = selectedRestartDay.isCapped
            ? '$prefix ($dateLabel): Capped to Rest night during gentle restart.'
            : '$prefix ($dateLabel): Kept (${selectedRestartDay.plannedLabel}) during gentle restart.';
      }
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final shownWarnings =
        preview != null ? preview.plan.warnings : plan.warnings;
    final activeRuleNotices = ActiveRuleEvaluator.evaluatePlan(
      preview != null ? preview.plan : plan,
    );
    final zoneSummaries = ZoneRoutineAnalyzer.buildZoneSummaries(products);
    final crossZoneNotices =
        ZoneRoutineAnalyzer.evaluateCrossZoneActives(products);
    final morningSteps = preview != null
        ? preview.dayRoutine.am
        : plan.days[_selectedWeekday]!.am;
    final nightLabel = preview != null
        ? preview.dayRoutine.pmLabel
        : plan.days[_selectedWeekday]!.pmLabel;
    final nightSteps = preview != null
        ? preview.dayRoutine.pm
        : plan.days[_selectedWeekday]!.pm;

    return PopScope(
      canPop: preview == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _previewDate != null) {
          setState(() {
            _previewDate = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
          title: TextWidget(
            'Routine',
            fontSize: kfsExtraLarge,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          centerTitle: false,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Preview a date',
              onPressed: () => _onPickPreviewDate(today),
              icon: Icon(
                Icons.calendar_today_outlined,
                color: isDark ? Colors.white : Palette.text2,
              ),
            ),
            IconButton(
              tooltip: 'Share weekly plan',
              onPressed: _onSharePlan,
              icon: Icon(
                Icons.share_outlined,
                color: isDark ? Colors.white : Palette.text2,
              ),
            ),
          ],
        ),
        body: products.isEmpty
            ? SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  kGlobalPadding,
                  8.h,
                  kGlobalPadding,
                  24.h,
                ),
                child: Column(
                  children: [
                    if (preview != null) ...[
                      _DatePreviewBanner(
                        preview: preview,
                        isDark: isDark,
                        onBackToLive: () {
                          setState(() {
                            _previewDate = null;
                          });
                        },
                      ),
                      24.h.verticalSpace,
                    ],
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: TextWidget(
                          'Add products on the Shelf tab to build your routine.',
                          fontSize: kfsTiny,
                          fontWeight: w500,
                          textAlign: TextAlign.center,
                          textColor: Palette.text1,
                        ),
                      ),
                    ),
                  ],
                ),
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
                    if (preview != null) ...[
                      _DatePreviewBanner(
                        preview: preview,
                        isDark: isDark,
                        onBackToLive: () {
                          setState(() {
                            _previewDate = null;
                          });
                        },
                      ),
                      14.h.verticalSpace,
                    ] else ...[
                      if (isIrritationEffective) ...[
                        IrritationStatusBanner(
                          mode: irritationMode,
                          today: today,
                          isDark: isDark,
                          extraLine: bannerExtraLine,
                          onEndEarly: () => endIrritationModeWithUiEffects(
                            ref: ref,
                            today: today,
                          ),
                        ),
                        14.h.verticalSpace,
                      ],
                    ],
                    if (shownWarnings.isNotEmpty) ...[
                      _WarningsCard(
                        warnings: shownWarnings,
                        isDark: isDark,
                      ),
                      14.h.verticalSpace,
                    ],
                    if (activeRuleNotices.isNotEmpty) ...[
                      _ActiveRulesCard(
                        notices: activeRuleNotices,
                        isDark: isDark,
                      ),
                      14.h.verticalSpace,
                    ],
                    if (zoneSummaries.isNotEmpty) ...[
                      _BodyZonesCard(
                        summaries: zoneSummaries,
                        crossZoneNotices: crossZoneNotices,
                        isDark: isDark,
                      ),
                      14.h.verticalSpace,
                    ],
                    if (preview == null) ...[
                      _WeekdayBar(
                        labels: _weekdayLabels,
                        selectedWeekday: _selectedWeekday,
                        todayWeekday: todayWeekday,
                        isDark: isDark,
                        onSelect: (weekday) {
                          setState(() {
                            _selectedWeekday = weekday;
                          });
                        },
                      ),
                      16.h.verticalSpace,
                    ],
                    _RoutineSectionCard(
                      title: 'Morning',
                      icon: Icons.wb_sunny_outlined,
                      noteText: preview?.appliedDayOverride?.morning?.bannerText,
                      steps: morningSteps,
                      isDark: isDark,
                    ),
                    14.h.verticalSpace,
                    _RoutineSectionCard(
                      title: 'Night',
                      icon: Icons.nightlight_outlined,
                      badgeLabel: nightLabel,
                      noteText: preview != null
                          ? preview.appliedDayOverride?.night?.bannerText
                          : nightRestartNote,
                      steps: nightSteps,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _DatePreviewBanner extends StatelessWidget {
  final RoutineDatePreview preview;
  final bool isDark;
  final VoidCallback onBackToLive;

  const _DatePreviewBanner({
    required this.preview,
    required this.isDark,
    required this.onBackToLive,
  });

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('EEE, d MMM yyyy').format(preview.date);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.h),
      decoration: BoxDecoration(
        color: Palette.primaryColor.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Palette.primaryColor.withValues(alpha: isDark ? 0.50 : 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.event_note_outlined,
                  size: 18,
                  color: Palette.primaryColor,
                ),
              ),
              8.w.horizontalSpace,
              Expanded(
                child: TextWidget(
                  'Preview for $formattedDate - not your live schedule',
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: isDark ? Colors.white : Palette.text2,
                ),
              ),
            ],
          ),
          if (preview.irritationModeApplies) ...[
            6.h.verticalSpace,
            TextWidget(
              'Irritation mode applies on this date',
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: isDark ? Colors.white70 : Palette.text2,
            ),
          ],
          for (final note in preview.expiryNotes) ...[
            6.h.verticalSpace,
            TextWidget(
              note,
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: Palette.bg4,
            ),
          ],
          8.h.verticalSpace,
          TextButton.icon(
            onPressed: onBackToLive,
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('Back to live plan'),
            style: TextButton.styleFrom(
              foregroundColor: Palette.primaryColor,
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

class _WarningsCard extends StatelessWidget {
  final List<RoutineWarning> warnings;
  final bool isDark;

  const _WarningsCard({
    required this.warnings,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.h),
      decoration: BoxDecoration(
        color: Palette.bg4.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Palette.bg4.withValues(alpha: isDark ? 0.55 : 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < warnings.length; i++) ...[
            if (i > 0) 8.h.verticalSpace,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Palette.bg4,
                  ),
                ),
                8.w.horizontalSpace,
                Expanded(
                  child: TextWidget(
                    warnings[i].message,
                    fontSize: kfsVeryTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white : Palette.text2,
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

class _WeekdayBar extends StatelessWidget {
  final List<String> labels;
  final int selectedWeekday;
  final int todayWeekday;
  final bool isDark;
  final ValueChanged<int> onSelect;

  const _WeekdayBar({
    required this.labels,
    required this.selectedWeekday,
    required this.todayWeekday,
    required this.isDark,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(7, (index) {
        final weekday = index + 1;
        final isSelected = weekday == selectedWeekday;
        final isToday = weekday == todayWeekday;

        final backgroundColor = isSelected
            ? Palette.primaryColor
            : (isDark ? Palette.text2 : Palette.white);
        final borderColor = isSelected
            ? Palette.primaryColor
            : (isDark ? Palette.darkGrey : Palette.borderColor);
        final textColor = isSelected
            ? Colors.white
            : (isDark ? Colors.white : Palette.text2);
        final dotColor = isSelected ? Colors.white : Palette.primaryColor;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < 6 ? 6.w : 0),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: isToday ? '${labels[index]}, today' : labels[index],
              child: Material(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelect(weekday),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: TextWidget(
                            labels[index],
                            fontSize: kfsVeryTiny,
                            fontWeight: isSelected ? w600 : w500,
                            textColor: textColor,
                            maxLines: 1,
                          ),
                        ),
                        4.h.verticalSpace,
                        SizedBox(
                          height: 5,
                          child: isToday
                              ? Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: dotColor,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _RoutineSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? badgeLabel;
  final String? noteText;
  final List<RoutineStep> steps;
  final bool isDark;

  const _RoutineSectionCard({
    required this.title,
    required this.icon,
    required this.steps,
    required this.isDark,
    this.badgeLabel,
    this.noteText,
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
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8.w,
                  runSpacing: 6.h,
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
            ],
          ),
          if (noteText != null) ...[
            8.h.verticalSpace,
            TextWidget(
              noteText!,
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
            ),
          ],
          12.h.verticalSpace,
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
                  if (i > 0) 8.h.verticalSpace,
                  TextWidget(
                    '${i + 1}. ${steps[i].product.name}, ${steps[i].detailLabel}',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  if (steps[i].product.note != null) ...[
                    2.h.verticalSpace,
                    Padding(
                      padding: EdgeInsets.only(left: 16.w),
                      child: TextWidget(
                        steps[i].product.note!,
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                    ),
                  ],
                ],
              ],
            ),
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

class _ActiveRulesCard extends StatelessWidget {
  final List<ActiveRuleNotice> notices;
  final bool isDark;

  const _ActiveRulesCard({
    required this.notices,
    required this.isDark,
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
          TextWidget(
            'Active guidelines',
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          8.h.verticalSpace,
          for (var i = 0; i < notices.length; i++) ...[
            if (i > 0) 8.h.verticalSpace,
            Builder(
              builder: (_) {
                final n = notices[i];
                final badgeColor = switch (n.level) {
                  ActiveRuleLevel.block => Palette.red,
                  ActiveRuleLevel.caution =>
                    isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                  ActiveRuleLevel.tip => Palette.primaryColor,
                };
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: TextWidget(
                        n.level.label,
                        fontSize: kfsVeryTiny,
                        fontWeight: w600,
                        textColor: badgeColor,
                      ),
                    ),
                    8.w.horizontalSpace,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6.w,
                            runSpacing: 4.h,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TextWidget(
                                n.title,
                                fontSize: kfsVeryTiny,
                                fontWeight: w600,
                                textColor:
                                    isDark ? Colors.white : Palette.text2,
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.w,
                                  vertical: 1.h,
                                ),
                                decoration: BoxDecoration(
                                  color: (isDark
                                          ? Colors.white
                                          : Palette.text2)
                                      .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: TextWidget(
                                  n.evidence.label,
                                  fontSize: 10,
                                  fontWeight: w500,
                                  textColor:
                                      isDark ? Colors.white70 : Palette.text1,
                                ),
                              ),
                            ],
                          ),
                          2.h.verticalSpace,
                          TextWidget(
                            n.detail,
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: isDark ? Colors.white70 : Palette.text1,
                          ),
                          if (n.source.isNotEmpty) ...[
                            2.h.verticalSpace,
                            TextWidget(
                              'Source: ${n.source}',
                              fontSize: 10,
                              fontWeight: w400,
                              textColor:
                                  isDark ? Colors.white54 : Palette.text1,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _BodyZonesCard extends StatelessWidget {
  final List<ZoneRoutineSummary> summaries;
  final List<CrossZoneActiveNotice> crossZoneNotices;
  final bool isDark;

  const _BodyZonesCard({
    required this.summaries,
    required this.crossZoneNotices,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textColor = cs.onSurface;
    final subColor = cs.onSurfaceVariant;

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
          TextWidget(
            'Body & targeted zones',
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: textColor,
          ),
          8.h.verticalSpace,
          for (var i = 0; i < summaries.length; i++) ...[
            if (i > 0) 10.h.verticalSpace,
            TextWidget(
              summaries[i].zone.label,
              fontSize: kfsVeryTiny,
              fontWeight: w600,
              textColor: Palette.primaryColor,
            ),
            if (summaries[i].amProducts.isNotEmpty)
              TextWidget(
                'AM: ${summaries[i].amProducts.map((p) => p.name).join(' → ')}',
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: subColor,
              ),
            if (summaries[i].pmProducts.isNotEmpty)
              TextWidget(
                'PM: ${summaries[i].pmProducts.map((p) => p.name).join(' → ')}',
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: subColor,
              ),
          ],
          if (crossZoneNotices.isNotEmpty) ...[
            10.h.verticalSpace,
            Divider(
              height: 1,
              color: isDark ? Palette.darkGrey : Palette.borderColor,
            ),
            8.h.verticalSpace,
            for (final notice in crossZoneNotices)
              Padding(
                padding: EdgeInsets.only(bottom: 4.h),
                child: TextWidget(
                  'Cross-zone: ${notice.message}',
                  fontSize: kfsVeryTiny,
                  fontWeight: w500,
                  textColor:
                      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
