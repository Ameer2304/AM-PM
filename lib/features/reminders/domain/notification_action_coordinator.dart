import 'dart:async';

import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// Maximum time a background isolate waits for the live UI isolate to
/// acknowledge receipt of an action message before falling back to headless
/// Hive persistence.
///
/// The UI isolate acknowledges synchronously on receipt (before any async
/// work), so a live UI isolate responds well within this window even under load.
const Duration notificationActionAckTimeout = Duration(seconds: 5);

/// Immutable action message passed from a background isolate to the live UI
/// isolate, keyed by a stable [actionId] (`<slot>:<sentAtMs>`).
class NotificationActionRequest {
  final String actionId;
  final RoutineNotificationAction action;
  final WidgetSlot slot;
  final int? notificationId;
  final int sentAtMs;

  const NotificationActionRequest({
    required this.actionId,
    required this.action,
    required this.slot,
    required this.sentAtMs,
    this.notificationId,
  });

  factory NotificationActionRequest.create({
    required RoutineNotificationAction action,
    required WidgetSlot slot,
    required int sentAtMs,
    int? notificationId,
  }) {
    return NotificationActionRequest(
      actionId: '${slot.name}:$sentAtMs',
      action: action,
      slot: slot,
      notificationId: notificationId,
      sentAtMs: sentAtMs,
    );
  }
}

enum NotificationDispatchOutcome {
  handledByUi,
  handledHeadless,
  ignoredDuplicate,
}

enum NotificationUiOutcome {
  processed,
  skippedAlreadyDone,
  ignoredDuplicate,
}

/// Pure-Dart handoff coordinator shared by background entry points and the
/// live UI isolate.
///
/// Protocol:
/// 1. Background calls [dispatchFromBackground]. When a live UI port exists,
///    it waits up to [ackTimeout] for an immediate receipt ack. Once acked,
///    the UI isolate exclusively owns the action and the background isolate
///    never opens Hive in the same process.
/// 2. Live UI calls [receiveOnUi], which invokes [sendAck] synchronously
///    *before* awaiting any async work and processes the action regardless of
///    message age on a serialized FIFO queue.
/// 3. Both sides deduplicate by [NotificationActionRequest.actionId], and Done
///    actions skip persistence when [isSlotDone] is already true.
class NotificationActionCoordinator {
  final Duration ackTimeout;
  final int Function() _nowMs;
  final Set<String> _seenActionIds = <String>{};
  Future<void> _uiQueue = Future<void>.value();

  NotificationActionCoordinator({
    this.ackTimeout = notificationActionAckTimeout,
    int Function()? nowMs,
  }) : _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  /// Creates a [NotificationActionRequest] stamped with the coordinator clock.
  NotificationActionRequest createRequest({
    required RoutineNotificationAction action,
    required WidgetSlot slot,
    int? notificationId,
  }) {
    return NotificationActionRequest.create(
      action: action,
      slot: slot,
      sentAtMs: _nowMs(),
      notificationId: notificationId,
    );
  }

  /// Dispatches [request] from a background isolate.
  ///
  /// [trySendToUi] returns a [Future<bool>] that resolves to `true` as soon as
  /// the UI isolate acknowledges receipt, or `null` when no live UI port is
  /// registered. [onHeadlessFallback] runs only when no live port exists or no
  /// ack arrives before [ackTimeout].
  Future<NotificationDispatchOutcome> dispatchFromBackground({
    required NotificationActionRequest request,
    required Future<bool>? Function(NotificationActionRequest request)
        trySendToUi,
    required Future<void> Function(NotificationActionRequest request)
        onHeadlessFallback,
  }) async {
    if (!rememberActionId(request.actionId)) {
      return NotificationDispatchOutcome.ignoredDuplicate;
    }

    final ackFuture = trySendToUi(request);
    if (ackFuture != null) {
      var acked = false;
      try {
        acked = await ackFuture.timeout(ackTimeout, onTimeout: () => false);
      } catch (_) {
        acked = false;
      }
      if (acked) {
        return NotificationDispatchOutcome.handledByUi;
      }
    }

    await onHeadlessFallback(request);
    return NotificationDispatchOutcome.handledHeadless;
  }

  /// Receives [request] on the live UI isolate.
  ///
  /// [sendAck] is called synchronously before any async work so the background
  /// isolate never times out and opens a second Hive instance in the same
  /// process while UI work is queued or running. Late messages are still
  /// processed once (no age-based drop).
  Future<NotificationUiOutcome> receiveOnUi({
    required NotificationActionRequest request,
    required void Function() sendAck,
    required bool Function(WidgetSlot slot) isSlotDone,
    required Future<void> Function(NotificationActionRequest request)
        onUiHandle,
    Future<void> Function(NotificationActionRequest request)? onAlreadyDone,
  }) {
    sendAck();

    if (!rememberActionId(request.actionId)) {
      return Future<NotificationUiOutcome>.value(
        NotificationUiOutcome.ignoredDuplicate,
      );
    }

    final completer = Completer<NotificationUiOutcome>();
    _uiQueue = _uiQueue.then((_) async {
      try {
        final alreadyDone = request.action == RoutineNotificationAction.done &&
            isSlotDone(request.slot);
        if (alreadyDone) {
          if (onAlreadyDone != null) {
            await onAlreadyDone(request);
          }
          if (!completer.isCompleted) {
            completer.complete(NotificationUiOutcome.skippedAlreadyDone);
          }
          return;
        }
        await onUiHandle(request);
        if (!completer.isCompleted) {
          completer.complete(NotificationUiOutcome.processed);
        }
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Enqueues UI-side work (such as live widget taps) on the same serialized
  /// FIFO queue so it never interleaves with notification actions on Hive.
  Future<T> enqueueUiWork<T>(Future<T> Function() work) {
    final completer = Completer<T>();
    _uiQueue = _uiQueue.then((_) async {
      try {
        final result = await work();
        if (!completer.isCompleted) completer.complete(result);
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Records [actionId] and returns `true` the first time it is seen.
  bool rememberActionId(String actionId) {
    if (_seenActionIds.contains(actionId)) return false;
    if (_seenActionIds.length >= 256) {
      _seenActionIds.remove(_seenActionIds.first);
    }
    _seenActionIds.add(actionId);
    return true;
  }
}
