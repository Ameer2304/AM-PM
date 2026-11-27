import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/features.dart';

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
    return BaseScaffold(
      padding: EdgeInsets.zero,
      safeAreaTop: false,
      body: IndexedStack(
        index: currentIndex,
        children: pages,
      ),
      useSingleScroll: false,
      bottomNavigationBar: Container(
        height: screenHeight * .1,
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Palette.grey
              : Palette.white,
          boxShadow: [
            BoxShadow(
              color: Palette.primaryColor.withValues(alpha: .02),
              offset: const Offset(0, -8),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Tile(
              isSelected: currentIndex == 0,
              image: Assets.log,
              title: 'Today',
              onTap: () => ref.read(navNotifier.notifier).setNavBarIndex(0),
            ),
            Tile(
              isSelected: currentIndex == 1,
              icon: Icons.event_note_outlined,
              title: 'Routine',
              onTap: () => ref.read(navNotifier.notifier).setNavBarIndex(1),
            ),
            Tile(
              isSelected: currentIndex == 2,
              image: Assets.flower,
              title: 'Shelf',
              onTap: () => ref.read(navNotifier.notifier).setNavBarIndex(2),
            ),
          ],
        ).padding(horizontal: kfsExtraLarge.w, vertical: 0),
      ),
    );
  }
}

class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.isSelected,
    this.image,
    this.icon,
    required this.title,
    required this.onTap,
  }) : assert(image != null || icon != null);

  final bool isSelected;
  final String? image;
  final IconData? icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? Palette.primaryColor : Palette.text1;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (image != null)
            ImageWidget(
              url: image!,
              color: color,
            )
          else
            Icon(
              icon,
              size: 24,
              color: color,
            ),
          4.verticalSpace,
          TextWidget(
            title,
            textColor: color,
            fontWeight: w500,
            fontSize: kfsVeryTiny,
          ),
        ],
      ),
    );
  }
}
