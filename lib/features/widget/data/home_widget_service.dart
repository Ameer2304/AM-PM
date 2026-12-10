import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_notification_action_handler.dart';
import 'package:am_pm/features/reminders/domain/notification_action_coordinator.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String _widgetChannelName = 'com.example.am_pm/widget';
const String _widgetBackgroundChannelName =
    'com.example.am_pm/widget_background';

final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (ref) => HomeWidgetService.instance,
);

/// Watches every piece of app state reflected in the home screen widget and
/// pushes an updated daily JSON snapshot to Android SharedPreferences.
final widgetSyncProvider = Provider<void>((ref) {
  final products = ref.watch(skinCareProductProvider);
  final config = ref.watch(routineConfigProvider);
  final plan = ref.watch(routinePlanProvider);
  final logs = ref.watch(dailyLogProvider);
  final settings = ref.watch(reminderSettingsProvider);
  final overrides = ref.watch(dayOverridesProvider);
  final irritationMode = ref.watch(irritationModeProvider);
  final themeMode = ref.watch(themeModeProvider);
  final service = ref.read(homeWidgetServiceProvider);

  final now = DateTime.now();
  final todayOverride = overrides[StreakCalculator.dateKey(now)];
  final effectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
    plan: plan,
    products: products,
    date: now,
    mode: irritationMode,
    dayOverride: todayOverride,
    config: config,
  );
  final excusedDates = settings.pausedDates.union(
    DayOverrideCodec.fullySkippedDates(overrides),
  );

  final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
    plan: plan,
    logs: logs,
    pausedDates: excusedDates,
    themeMode: themeMode.name,
    now: now,
    effectiveDayRoutine: effectiveRoutine,
    morningSkipped: todayOverride?.isMorningSkipped == true,
    nightSkipped: todayOverride?.isNightSkipped == true,
    products: products,
  );
  service.pushSnapshot(snapshot);
});

/// MethodChannel bridge between Flutter and Android's [AmPmWidgetBridgePlugin]
/// / [RoutineWidgetProvider].
class HomeWidgetService {
  HomeWidgetService._();

  static final HomeWidgetService instance = HomeWidgetService._();

  static const MethodChannel _channel = MethodChannel(_widgetChannelName);

  @visibleForTesting
  static bool? isAndroidOverride;

  static bool get _isAndroid => isAndroidOverride ?? Platform.isAndroid;

  bool _initialized = false;
  Future<void> Function(WidgetSlot? slot)? _onMarkSlotDone;
  Future<void> Function()? _onRefreshWidget;
  Future<void> _pendingPush = Future<void>.value();

  /// Registers the MethodChannel handler, stores the AOT callback handle for
  /// cold/force-stopped Done taps, and forwards any cold-start widget launch
  /// payload into [LocalNotificationService].
  Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;
    _initialized = true;

    _channel.setMethodCallHandler(_handleMethodCall);

    try {
      final handle =
          PluginUtilities.getCallbackHandle(homeWidgetBackgroundEntryPoint)
              ?.toRawHandle();
      if (handle != null) {
        await _channel.invokeMethod<void>('registerBackgroundCallback', {
          'handle': handle,
        });
      }

      final launchPayload =
          await _channel.invokeMethod<String?>('getInitialLaunchPayload');
      if (launchPayload != null && launchPayload.isNotEmpty) {
        Setup.notificationService.dispatchPayload(launchPayload);
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error initializing home widget bridge: $e',
        tag: 'HomeWidgetService',
      );
    }
  }

  /// Registers live callbacks while the Flutter app is running so widget Done
  /// taps update Riverpod state directly without spawning a second isolate.
  void setLiveHandlers({
    Future<void> Function(WidgetSlot? slot)? onMarkSlotDone,
    Future<void> Function()? onRefreshWidget,
  }) {
    _onMarkSlotDone = onMarkSlotDone;
    _onRefreshWidget = onRefreshWidget;
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'openPayload':
        final payload = call.arguments as String?;
        if (payload != null && payload.isNotEmpty) {
          Setup.notificationService.dispatchPayload(payload);
        }
        return true;
      case 'markSlotDone':
        final args = call.arguments as Map?;
        final slot = WidgetSlot.fromKey(args?['slot'] as String?);
        await _onMarkSlotDone?.call(slot);
        return true;
      case 'refreshWidget':
        await _onRefreshWidget?.call();
        return true;
      default:
        return null;
    }
  }

  /// Serializes writes of [snapshot] to native SharedPreferences and triggers
  /// an immediate Android AppWidget redraw. Safe to call from UI or headless
  /// isolates because [AmPmWidgetBridgePlugin] is registered on every engine.
  /// Never throws.
  Future<void> pushSnapshot(WidgetDaySnapshot snapshot) {
    if (!Platform.isAndroid) return Future<void>.value();
    _pendingPush = _pendingPush.then((_) async {
      try {
        await _channel.invokeMethod<void>('saveSnapshot', {
          'snapshotJson': snapshot.toJsonString(),
        });
      } catch (e) {
        AppLogger.logWarning(
          'Error pushing widget snapshot: $e',
          tag: 'HomeWidgetService',
        );
      }
    });
    return _pendingPush;
  }

  /// Opens Android's system settings screen for [channelId], falling back to
  /// app notification settings. Returns `false` if neither screen could open.
  Future<bool> openNotificationChannelSettings({
    required String channelId,
    required String channelName,
    required String channelDescription,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openNotificationChannelSettings',
        {
          'channelId': channelId,
          'channelName': channelName,
          'channelDescription': channelDescription,
        },
      );
      return opened == true;
    } catch (e) {
      AppLogger.logWarning(
        'Error opening notification channel settings: $e',
        tag: 'HomeWidgetService',
      );
      return false;
    }
  }

  /// Triggers a single short vibration using the app's existing VIBRATE
  /// permission, falling back to [HapticFeedback.vibrate] if unavailable.
  Future<void> vibrateOnce() async {
    if (Platform.isAndroid) {
      try {
        final vibrated = await _channel.invokeMethod<bool>('vibrateOnce');
        if (vibrated == true) return;
      } catch (e) {
        AppLogger.logWarning(
          'Error triggering native vibrateOnce: $e',
          tag: 'HomeWidgetService',
        );
      }
    }
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }

  /// Opens the Android system calendar via `ACTION_INSERT` (`CalendarContract`)
  /// with an all-day product expiry event (`AMPM-075`). Requires no calendar
  /// permission.
  Future<bool> addExpiryToCalendar({
    required String productName,
    required DateTime expiryDate,
  }) async {
    if (!_isAndroid) return false;
    final startUtc = DateTime.utc(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
    );
    final endUtc = startUtc.add(const Duration(days: 1));
    try {
      final opened = await _channel.invokeMethod<bool>(
        'addExpiryToCalendar',
        <String, dynamic>{
          'title': '$productName expires',
          'description': 'Skincare product expiry date tracked in AM/PM.',
          'beginMillis': startUtc.millisecondsSinceEpoch,
          'endMillis': endUtc.millisecondsSinceEpoch,
        },
      );
      return opened == true;
    } catch (e) {
      AppLogger.logWarning(
        'Error opening calendar insert intent: $e',
        tag: 'HomeWidgetService',
      );
      return false;
    }
  }
}

/// Top-level background entry point executed by Android's
/// [RoutineWidgetProvider] via a temporary headless FlutterEngine when the app
/// is closed or force-stopped.
@pragma('vm:entry-point')
void homeWidgetBackgroundEntryPoint() {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(_widgetBackgroundChannelName);

  channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'markSlotDone':
        final args = call.arguments as Map?;
        final slot = WidgetSlot.fromKey(args?['slot'] as String?);
        return _runBackgroundAction(markSlot: true, slotOverride: slot);
      case 'refreshWidget':
        return _runBackgroundAction(markSlot: false);
      default:
        return null;
    }
  });

  channel.invokeMethod<void>('backgroundReady');
}

/// Hands off to the live UI isolate if one is already running in this process
/// (e.g. during an Activity startup/teardown gap when `activeChannel` was null).
///
/// WHY: POSIX file locks on Android/Linux are per-process, so opening a second
/// Hive instance in the same process while the UI isolate holds Hive open would
/// race on the box file. Returning `''` tells [RoutineWidgetProvider] that the
/// UI isolate will push the updated snapshot itself.
Future<bool> _tryForwardWidgetActionToLiveUi({
  required bool markSlot,
  WidgetSlot? slotOverride,
}) async {
  final livePort = IsolateNameServer.lookupPortByName(
    notificationActionSyncPortName,
  );
  if (livePort == null) return false;

  final replyPort = ReceivePort();
  try {
    final now = DateTime.now();
    final slot = slotOverride ?? WidgetSummaryBuilder.slotForTime(now);
    livePort.send(<String, Object?>{
      'kind': markSlot ? 'widget_mark_done' : 'widget_refresh',
      'slot': slot.name,
      'actionId': 'widget:${slot.name}:${now.millisecondsSinceEpoch}',
      'sentAtMs': now.millisecondsSinceEpoch,
      'replyPort': replyPort.sendPort,
    });
    final acked = await replyPort.first.timeout(
      notificationActionAckTimeout,
      onTimeout: () => false,
    );
    return acked == true;
  } catch (_) {
    return false;
  } finally {
    replyPort.close();
  }
}

Future<String> _runBackgroundAction({
  required bool markSlot,
  WidgetSlot? slotOverride,
}) async {
  if (await _tryForwardWidgetActionToLiveUi(
    markSlot: markSlot,
    slotOverride: slotOverride,
  )) {
    return '';
  }

  await Hive.initFlutter();
  if (!Hive.isBoxOpen(localCacheBox)) {
    await Hive.openBox(localCacheBox);
  }

  try {
    final session = SessionManager();
    final now = DateTime.now();

    List<SkinCareProduct> products;
    try {
      products = session.getObjectList<SkinCareProduct>(
            productsStorageKey,
            SkinCareProduct.fromJson,
          ) ??
          const <SkinCareProduct>[];
    } catch (_) {
      products = const <SkinCareProduct>[];
    }

    final rawConfig = session.getRaw(routineConfigStorageKey);
    final routineConfig = rawConfig is String
        ? RoutineConfig.fromStorageJsonString(rawConfig)
        : RoutineConfig.defaults;

    final plan = RoutinePlanner.generate(
      products,
      today: now,
      config: routineConfig,
    );

    final overrides = DayOverrideCodec.tryFromStorageJsonString(
          session.getRaw(dayOverridesStorageKey),
        ) ??
        const <String, DaySlotOverrides>{};
    final todayOverride = overrides[StreakCalculator.dateKey(now)];
    final parsedMode = IrritationMode.tryFromStorageJsonString(
      session.getRaw(irritationModeStorageKey),
    );
    final irritationMode =
        parsedMode != null && !parsedMode.isExpiredOn(now) ? parsedMode : null;
    final effectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: now,
      mode: irritationMode,
      dayOverride: todayOverride,
      config: routineConfig,
    );

    // Re-read the latest daily logs directly from Hive before any write.
    Map<String, DailyLogRecord> logs;
    try {
      logs = session.getCachedObject<Map<String, DailyLogRecord>>(
            dailyLogStorageKey,
            DailyLogNotifier.parseLogsMap,
          ) ??
          const <String, DailyLogRecord>{};
    } catch (_) {
      logs = const <String, DailyLogRecord>{};
    }

    if (markSlot) {
      final slot = slotOverride ?? WidgetSummaryBuilder.slotForTime(now);
      final updatedLogs = WidgetSummaryBuilder.markSlotDone(
        logs: logs,
        date: now,
        slot: slot,
        dayRoutine: effectiveRoutine,
      );
      if (!identical(updatedLogs, logs)) {
        logs = updatedLogs;
        await session.storeObject<Map<String, DailyLogRecord>>(
          dailyLogStorageKey,
          logs,
          (map) => {
            for (final entry in map.entries) entry.key: entry.value.toJson(),
          },
        );
      }
      // Cancel any pending snooze, override, or today irritation-mode
      // one-shot for this slot now that it is marked done.
      final notifications = FlutterLocalNotificationsPlugin();
      for (final id in [
        RoutineNotificationActions.snoozeNotificationId(slot),
        RoutineNotificationActions.overrideOneShotNotificationId(slot),
        RoutineNotificationActions.irritationOneShotNotificationId(
          dayIndex: 0,
          slot: slot,
        ),
      ]) {
        try {
          await notifications.cancel(id);
        } catch (e) {
          AppLogger.logWarning(
            'Error cancelling notification $id after widget Done: $e',
            tag: 'HomeWidgetService',
          );
        }
      }
    }

    ReminderSettings reminderSettings;
    try {
      reminderSettings = session.getCachedObject<ReminderSettings>(
            reminderSettingsStorageKey,
            ReminderSettings.fromJson,
          ) ??
          const ReminderSettings();
    } catch (_) {
      reminderSettings = const ReminderSettings();
    }

    final themeMode = readStoredThemeModeName(session);
    final excusedDates = reminderSettings.pausedDates.union(
      DayOverrideCodec.fullySkippedDates(overrides),
    );

    final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
      plan: plan,
      logs: logs,
      pausedDates: excusedDates,
      themeMode: themeMode,
      now: now,
      effectiveDayRoutine: effectiveRoutine,
      morningSkipped: todayOverride?.isMorningSkipped == true,
      nightSkipped: todayOverride?.isNightSkipped == true,
      products: products,
    );
    return snapshot.toJsonString();
  } finally {
    // Close Hive before the headless engine terminates so writes flush cleanly.
    await Hive.close();
  }
}

/// Reads the persisted theme mode name (`system`, `light`, or `dark`) from
/// [session], handling legacy bool values.
String readStoredThemeModeName(SessionManager session) {
  final raw = session.getRaw(themeStorageKey);
  if (raw is String &&
      (raw == 'system' || raw == 'light' || raw == 'dark')) {
    return raw;
  }
  if (raw is bool) {
    return raw ? 'dark' : 'light';
  }
  return 'system';
}
