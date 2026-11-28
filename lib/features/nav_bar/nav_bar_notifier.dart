import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

final navNotifier =
    NotifierProvider<NavBarNotifier, int>(NavBarNotifier.new);

class NavBarNotifier extends Notifier<int> {
  @override
  int build() {
    final pendingPayload = Setup.notificationService.consumePendingPayload();
    return LocalNotificationService.targetTabForPayload(pendingPayload) ?? 0;
  }

  void setNavBarIndex(int index) {
    state = index;
  }
}
