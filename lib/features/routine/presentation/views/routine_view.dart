import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

class RoutineView extends ConsumerStatefulWidget {
  const RoutineView({super.key});

  static const String route = '/routine';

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

  @override
  void initState() {
    super.initState();
    _selectedWeekday = DateTime.now().weekday;
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(skinCareProductProvider);
    final plan = ref.watch(routinePlanProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayWeekday = DateTime.now().weekday;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: TextWidget(
          'Routine',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: products.isEmpty
          ? const Center(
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
                  if (plan.warnings.isNotEmpty) ...[
                    _WarningsCard(
                      warnings: plan.warnings,
                      isDark: isDark,
                    ),
                    14.h.verticalSpace,
                  ],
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
                  _RoutineSectionCard(
                    title: 'Morning',
                    icon: Icons.wb_sunny_outlined,
                    steps: plan.days[_selectedWeekday]!.am,
                    isDark: isDark,
                  ),
                  14.h.verticalSpace,
                  _RoutineSectionCard(
                    title: 'Night',
                    icon: Icons.nightlight_outlined,
                    badgeLabel: plan.days[_selectedWeekday]!.pmLabel,
                    steps: plan.days[_selectedWeekday]!.pm,
                    isDark: isDark,
                  ),
                ],
              ),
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
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextWidget(
                          labels[index],
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w500,
                          textColor: textColor,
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
  final List<RoutineStep> steps;
  final bool isDark;

  const _RoutineSectionCard({
    required this.title,
    required this.icon,
    required this.steps,
    required this.isDark,
    this.badgeLabel,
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
                const Spacer(),
                _PmLabelChip(
                  label: badgeLabel!,
                  isDark: isDark,
                ),
              ],
            ],
          ),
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
                    '${i + 1}. ${steps[i].product.name}, ${steps[i].type.label}',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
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
