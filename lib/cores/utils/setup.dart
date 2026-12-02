import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';

class Setup {
  static final LocalNotificationService notificationService =
      LocalNotificationService();

  static Future<void> run() async {
    WidgetsFlutterBinding.ensureInitialized();

    await Hive.initFlutter();
    await Hive.openBox(localCacheBox);

    await notificationService.initializeNotifications();
    await HomeWidgetService.instance.initialize();

    SystemChrome.setPreferredOrientations(
      [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ],
    );
  }
}
