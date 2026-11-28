import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/features.dart';

class RouteGenerator {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
      case NavBarView.route:
        return pageRoute(const NavBarView());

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
