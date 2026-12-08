import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/features.dart';

/// Material 3 adaptive breakpoints (dp): Compact < 600, Medium 600–839,
/// Expanded >= 840 (`flutter-build-responsive-layout` + M3 Adaptive Design).
const double kMediumWindowWidth = 600.0;
const double kExpandedWindowWidth = 840.0;
const double kMaxReadableContentWidth = 840.0;

class NavBarView extends ConsumerWidget {
  const NavBarView({super.key});

  static const String route = '/nav_bar';
  static final pages = [
    const DailyLogView(),
    const RoutineView(),
    const TrackProductView(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(navNotifier);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= kMediumWindowWidth;
        final extendedRail = constraints.maxWidth >= kExpandedWindowWidth;

        final content = IndexedStack(
          index: currentIndex,
          children: pages,
        );

        if (useRail) {
          return BaseScaffold(
            padding: EdgeInsets.zero,
            safeAreaTop: false,
            useSingleScroll: false,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: currentIndex,
                  extended: extendedRail,
                  labelType: extendedRail
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  onDestinationSelected: (index) =>
                      ref.read(navNotifier.notifier).setNavBarIndex(index),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.wb_sunny_outlined),
                      selectedIcon: Icon(Icons.wb_sunny_rounded),
                      label: Text('Today'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.calendar_view_week_outlined),
                      selectedIcon: Icon(Icons.calendar_view_week_rounded),
                      label: Text('Routine'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.spa_outlined),
                      selectedIcon: Icon(Icons.spa_rounded),
                      label: Text('Shelf'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: kMaxReadableContentWidth,
                      ),
                      child: content,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return BaseScaffold(
          padding: EdgeInsets.zero,
          safeAreaTop: false,
          body: content,
          useSingleScroll: false,
          bottomNavigationBar: NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: (index) =>
                ref.read(navNotifier.notifier).setNavBarIndex(index),
            animationDuration: AmPmMotion.duration(
              context,
              normal: const Duration(milliseconds: 300),
            ),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.wb_sunny_outlined),
                selectedIcon: Icon(Icons.wb_sunny_rounded),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_view_week_outlined),
                selectedIcon: Icon(Icons.calendar_view_week_rounded),
                label: 'Routine',
              ),
              NavigationDestination(
                icon: Icon(Icons.spa_outlined),
                selectedIcon: Icon(Icons.spa_rounded),
                label: 'Shelf',
              ),
            ],
          ),
        );
      },
    );
  }
}
