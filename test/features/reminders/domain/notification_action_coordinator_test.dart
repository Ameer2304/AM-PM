import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/reminders/domain/notification_action_coordinator.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

void main() {
  group('NotificationActionCoordinator', () {
    test('ack before timeout does not invoke headless fallback', () async {
      var now = 1000;
      final coordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(milliseconds: 100),
        nowMs: () => now,
      );
      final request = coordinator.createRequest(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        notificationId: 2147483002,
      );

      var fallbackCount = 0;
      final outcome = await coordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return true;
        },
        onHeadlessFallback: (_) async {
          fallbackCount++;
        },
      );

      expect(outcome, NotificationDispatchOutcome.handledByUi);
      expect(fallbackCount, 0);
    });

    test('no live UI port invokes headless fallback immediately', () async {
      final coordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(seconds: 5),
        nowMs: () => 2000,
      );
      final request = coordinator.createRequest(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.night,
        notificationId: 2147483003,
      );

      var fallbackCount = 0;
      final outcome = await coordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (_) => null,
        onHeadlessFallback: (_) async {
          fallbackCount++;
        },
      );

      expect(outcome, NotificationDispatchOutcome.handledHeadless);
      expect(fallbackCount, 1);
    });

    test('no ack before timeout invokes headless fallback once', () async {
      final coordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(milliseconds: 30),
        nowMs: () => 3000,
      );
      final request = coordinator.createRequest(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        notificationId: 2147483004,
      );
      final hungAck = Completer<bool>();

      var fallbackCount = 0;
      final outcome = await coordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (_) => hungAck.future,
        onHeadlessFallback: (_) async {
          fallbackCount++;
        },
      );

      expect(outcome, NotificationDispatchOutcome.handledHeadless);
      expect(fallbackCount, 1);
    });

    test('slow UI processing after immediate ack does not trigger fallback',
        () async {
      final bgCoordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(milliseconds: 40),
        nowMs: () => 4000,
      );
      final uiCoordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(milliseconds: 40),
        nowMs: () => 4000,
      );
      final request = bgCoordinator.createRequest(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        notificationId: 2147483006,
      );

      var uiHandleCount = 0;
      var fallbackCount = 0;
      late Future<NotificationUiOutcome> uiDoneFuture;

      final outcome = await bgCoordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (req) {
          final ack = Completer<bool>();
          uiDoneFuture = uiCoordinator.receiveOnUi(
            request: req,
            sendAck: () => ack.complete(true),
            isSlotDone: (_) => false,
            onUiHandle: (_) async {
              // Deliberately slower than the 40ms ackTimeout.
              await Future<void>.delayed(const Duration(milliseconds: 120));
              uiHandleCount++;
            },
          );
          return ack.future;
        },
        onHeadlessFallback: (_) async {
          fallbackCount++;
        },
      );

      expect(outcome, NotificationDispatchOutcome.handledByUi);
      expect(fallbackCount, 0);
      expect(await uiDoneFuture, NotificationUiOutcome.processed);
      expect(uiHandleCount, 1);
      expect(fallbackCount, 0);
    });

    test('late message is still acknowledged and processed once', () async {
      var now = 1000;
      final uiCoordinator = NotificationActionCoordinator(
        ackTimeout: const Duration(milliseconds: 50),
        nowMs: () => now,
      );
      final request = NotificationActionRequest.create(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.night,
        sentAtMs: now,
        notificationId: 2147483007,
      );

      // Simulate heavy OS delivery delay far beyond ackTimeout.
      now = 25000;

      var ackCount = 0;
      var uiHandleCount = 0;
      final outcome = await uiCoordinator.receiveOnUi(
        request: request,
        sendAck: () => ackCount++,
        isSlotDone: (_) => false,
        onUiHandle: (_) async {
          uiHandleCount++;
        },
      );

      expect(outcome, NotificationUiOutcome.processed);
      expect(ackCount, 1);
      expect(uiHandleCount, 1);
    });

    test('duplicate action id is ignored on both UI and background', () async {
      final uiCoordinator = NotificationActionCoordinator(nowMs: () => 5000);
      final bgCoordinator = NotificationActionCoordinator(nowMs: () => 5000);
      final request = NotificationActionRequest.create(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        sentAtMs: 5000,
        notificationId: 2147483008,
      );

      var uiHandleCount = 0;
      final firstUi = await uiCoordinator.receiveOnUi(
        request: request,
        sendAck: () {},
        isSlotDone: (_) => false,
        onUiHandle: (_) async => uiHandleCount++,
      );
      final secondUi = await uiCoordinator.receiveOnUi(
        request: request,
        sendAck: () {},
        isSlotDone: (_) => false,
        onUiHandle: (_) async => uiHandleCount++,
      );

      expect(firstUi, NotificationUiOutcome.processed);
      expect(secondUi, NotificationUiOutcome.ignoredDuplicate);
      expect(uiHandleCount, 1);

      var fallbackCount = 0;
      final firstBg = await bgCoordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (_) => null,
        onHeadlessFallback: (_) async => fallbackCount++,
      );
      final secondBg = await bgCoordinator.dispatchFromBackground(
        request: request,
        trySendToUi: (_) => null,
        onHeadlessFallback: (_) async => fallbackCount++,
      );

      expect(firstBg, NotificationDispatchOutcome.handledHeadless);
      expect(secondBg, NotificationDispatchOutcome.ignoredDuplicate);
      expect(fallbackCount, 1);
    });

    test('already-done slot is a no-op for persistence', () async {
      final uiCoordinator = NotificationActionCoordinator(nowMs: () => 6000);
      final request = uiCoordinator.createRequest(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        notificationId: 2147483010,
      );

      var ackCount = 0;
      var writeCount = 0;
      var alreadyDoneDismissCount = 0;

      final outcome = await uiCoordinator.receiveOnUi(
        request: request,
        sendAck: () => ackCount++,
        isSlotDone: (slot) => slot == WidgetSlot.morning,
        onUiHandle: (_) async => writeCount++,
        onAlreadyDone: (_) async => alreadyDoneDismissCount++,
      );

      expect(outcome, NotificationUiOutcome.skippedAlreadyDone);
      expect(ackCount, 1);
      expect(writeCount, 0);
      expect(alreadyDoneDismissCount, 1);
    });

    test('rapid Morning and Night actions execute sequentially without overlap',
        () async {
      final uiCoordinator = NotificationActionCoordinator(nowMs: () => 7000);
      final morningReq = NotificationActionRequest.create(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.morning,
        sentAtMs: 7000,
        notificationId: 2147483002,
      );
      final nightReq = NotificationActionRequest.create(
        action: RoutineNotificationAction.done,
        slot: WidgetSlot.night,
        sentAtMs: 7000,
        notificationId: 2147483003,
      );

      final events = <String>[];
      final doneSlots = <WidgetSlot>{};

      final f1 = uiCoordinator.receiveOnUi(
        request: morningReq,
        sendAck: () => events.add('ack:morning'),
        isSlotDone: doneSlots.contains,
        onUiHandle: (req) async {
          events.add('start:morning');
          await Future<void>.delayed(const Duration(milliseconds: 25));
          doneSlots.add(req.slot);
          events.add('end:morning');
        },
      );
      final f2 = uiCoordinator.receiveOnUi(
        request: nightReq,
        sendAck: () => events.add('ack:night'),
        isSlotDone: doneSlots.contains,
        onUiHandle: (req) async {
          events.add('start:night');
          await Future<void>.delayed(const Duration(milliseconds: 10));
          doneSlots.add(req.slot);
          events.add('end:night');
        },
      );

      final results = await Future.wait([f1, f2]);
      expect(results, [
        NotificationUiOutcome.processed,
        NotificationUiOutcome.processed,
      ]);
      expect(events, [
        'ack:morning',
        'ack:night',
        'start:morning',
        'end:morning',
        'start:night',
        'end:night',
      ]);
    });
  });
}
