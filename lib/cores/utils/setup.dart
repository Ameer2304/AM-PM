import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:am_pm/cores/cores.dart';

class Setup {
  static final LocalNotificationService notificationService =
      LocalNotificationService();

  static Future<void> run() async {
    WidgetsFlutterBinding.ensureInitialized();

    await Hive.initFlutter();
    await Hive.openBox(localCacheBox);

    await notificationService.initializeNotifications();

    SystemChrome.setPreferredOrientations(
      [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ],
    );
  }
}
