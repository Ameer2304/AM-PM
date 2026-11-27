import 'package:skeen/cores/cores.dart';
import 'package:skeen/features/features.dart';

class RouteGenerator {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case SplashView.route:
        return pageRoute(const SplashView());

      case NavBarView.route:
        return pageRoute(const NavBarView());

      case SkincareGoalsView.route:
        return pageRoute(const SkincareGoalsView());

      case TrackProductView.route:
        return pageRoute(const TrackProductView());

      default:
        return errorRoute();
    }
  }

  static PageRoute pageRoute(Widget page) {
    return MaterialPageRoute(builder: (_) => page);
  }
}
