import 'dart:convert';

import 'package:am_pm/cores/constants/app_version.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_template.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/domain/entities/expiry_reminder.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';

const String backupAppId = 'am_pm';
const int backupSchemaVersion = 1;
const String backupAppVersion = kAppVersion;
const Set<String> validBackupThemeModes = {'system', 'light', 'dark'};

/// Full offline snapshot of AM/PM user data for export and restore.
class BackupData {
  final int schemaVersion;
  final DateTime exportedAt;
  final String appVersion;
  final List<SkinCareProduct> products;
  final Map<String, DailyLogRecord> dailyLogs;
  final ReminderSettings reminderSettings;
  final String themeMode;
  final RoutineConfig routineConfig;
  final Map<String, DaySlotOverrides> dayOverrides;
  final IrritationMode? irritationMode;
  final List<String> avoidList;
  final List<SkinDiaryEntry> skinDiary;
  final List<WishlistItem> wishlist;
  final List<RoutineTemplate> routineTemplates;
  final Map<String, String> ingredientNotes;

  BackupData({
    this.schemaVersion = backupSchemaVersion,
    required this.exportedAt,
    this.appVersion = backupAppVersion,
    required List<SkinCareProduct> products,
    required Map<String, DailyLogRecord> dailyLogs,
    required this.reminderSettings,
    required this.themeMode,
    this.routineConfig = RoutineConfig.defaults,
    Map<String, DaySlotOverrides> dayOverrides = const {},
    this.irritationMode,
    List<String> avoidList = const [],
    List<SkinDiaryEntry> skinDiary = const [],
    List<WishlistItem> wishlist = const [],
    List<RoutineTemplate> routineTemplates = const [],
    Map<String, String> ingredientNotes = const {},
  })  : products = List<SkinCareProduct>.unmodifiable(products),
        dailyLogs = Map<String, DailyLogRecord>.unmodifiable(dailyLogs),
        dayOverrides = Map<String, DaySlotOverrides>.unmodifiable(dayOverrides),
        avoidList = List<String>.unmodifiable(avoidList),
        skinDiary = List<SkinDiaryEntry>.unmodifiable(skinDiary),
        wishlist = List<WishlistItem>.unmodifiable(wishlist),
        routineTemplates = List<RoutineTemplate>.unmodifiable(routineTemplates),
        ingredientNotes = Map<String, String>.unmodifiable(ingredientNotes);

  Set<String> get pausedDates => reminderSettings.pausedDates;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BackupData &&
        other.schemaVersion == schemaVersion &&
        other.exportedAt == exportedAt &&
        other.appVersion == appVersion &&
        other.themeMode == themeMode &&
        other.reminderSettings == reminderSettings &&
        other.routineConfig == routineConfig &&
        other.irritationMode == irritationMode &&
        _productsEqual(other.products, products) &&
        _dailyLogsEqual(other.dailyLogs, dailyLogs) &&
        _dayOverridesEqual(other.dayOverrides, dayOverrides) &&
        _listsEqual(other.avoidList, avoidList) &&
        _skinDiaryEqual(other.skinDiary, skinDiary) &&
        _wishlistEqual(other.wishlist, wishlist) &&
        _templatesEqual(other.routineTemplates, routineTemplates) &&
        _stringMapsEqual(other.ingredientNotes, ingredientNotes);
  }

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        exportedAt,
        appVersion,
        themeMode,
        reminderSettings,
        routineConfig,
        irritationMode,
        Object.hashAll(products.map(_productHash)),
        Object.hashAllUnordered(
          dailyLogs.entries.map((e) => Object.hash(e.key, _dailyLogHash(e.value))),
        ),
        Object.hashAllUnordered(
          dayOverrides.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAll(avoidList),
        Object.hashAll(skinDiary.map(_skinDiaryHash)),
        Object.hashAll(wishlist.map(_wishlistHash)),
        Object.hashAll(routineTemplates.map(_templateHash)),
        Object.hashAllUnordered(
          ingredientNotes.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );

  static bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _stringMapsEqual(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  static bool _dayOverridesEqual(
    Map<String, DaySlotOverrides> a,
    Map<String, DaySlotOverrides> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static bool _productsEqual(
    List<SkinCareProduct> a,
    List<SkinCareProduct> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final p = a[i];
      final q = b[i];
      if (p.id != q.id ||
          p.name != q.name ||
          p.type != q.type ||
          p.useTime != q.useTime ||
          p.openedDate != q.openedDate ||
          p.expiryDate != q.expiryDate ||
          p.expiryReminder != q.expiryReminder ||
          p.note != q.note ||
          p.rating != q.rating ||
          p.waitMinutes != q.waitMinutes ||
          p.testing != q.testing ||
          p.status != q.status ||
          p.priceCents != q.priceCents ||
          p.purchasedOn != q.purchasedOn ||
          p.concentration != q.concentration ||
          p.paoMonths != q.paoMonths ||
          !_setsEqual(p.pinnedWeekdays, q.pinnedWeekdays) ||
          p.stepOrderLock != q.stepOrderLock ||
          p.volumeMl != q.volumeMl ||
          p.photoPath != q.photoPath ||
          p.emptyCount != q.emptyCount ||
          p.zone != q.zone ||
          !_setsEqual(p.actives, q.actives)) {
        return false;
      }
    }
    return true;
  }

  static int _productHash(SkinCareProduct p) => Object.hashAll([
        p.id,
        p.name,
        p.type,
        p.useTime,
        Object.hashAllUnordered(p.actives),
        p.openedDate,
        p.expiryDate,
        p.expiryReminder,
        p.note,
        p.rating,
        p.waitMinutes,
        p.testing,
        p.status,
        p.priceCents,
        p.purchasedOn,
        p.concentration,
        p.paoMonths,
        Object.hashAllUnordered(p.pinnedWeekdays),
        p.stepOrderLock,
        p.volumeMl,
        p.photoPath,
        p.emptyCount,
        p.zone,
      ]);

  static bool _dailyLogsEqual(
    Map<String, DailyLogRecord> a,
    Map<String, DailyLogRecord> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null ||
          entry.value.done != other.done ||
          entry.value.skipReason != other.skipReason ||
          !_setsEqual(entry.value.skinCheckIn, other.skinCheckIn) ||
          !_setsEqual(entry.value.amCheckedIds, other.amCheckedIds) ||
          !_setsEqual(entry.value.pmCheckedIds, other.pmCheckedIds)) {
        return false;
      }
    }
    return true;
  }

  static int _dailyLogHash(DailyLogRecord log) => Object.hash(
        log.done,
        log.skipReason,
        Object.hashAllUnordered(log.skinCheckIn),
        Object.hashAllUnordered(log.amCheckedIds),
        Object.hashAllUnordered(log.pmCheckedIds),
      );

  static bool _skinDiaryEqual(
    List<SkinDiaryEntry> a,
    List<SkinDiaryEntry> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.date != y.date ||
          x.photoPath != y.photoPath ||
          x.note != y.note ||
          !_setsEqual(x.zones, y.zones)) {
        return false;
      }
    }
    return true;
  }

  static int _skinDiaryHash(SkinDiaryEntry e) => Object.hash(
        e.id,
        e.date,
        e.photoPath,
        e.note,
        Object.hashAllUnordered(e.zones),
      );

  static bool _wishlistEqual(List<WishlistItem> a, List<WishlistItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.name != y.name ||
          x.type != y.type ||
          x.useTime != y.useTime ||
          x.ingredientsText != y.ingredientsText ||
          !_setsEqual(x.actives, y.actives)) {
        return false;
      }
    }
    return true;
  }

  static int _wishlistHash(WishlistItem w) => Object.hash(
        w.id,
        w.name,
        w.type,
        w.useTime,
        w.ingredientsText,
        Object.hashAllUnordered(w.actives),
      );

  static bool _templatesEqual(
    List<RoutineTemplate> a,
    List<RoutineTemplate> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.name != y.name ||
          x.description != y.description ||
          x.config != y.config ||
          x.isBuiltIn != y.isBuiltIn) {
        return false;
      }
    }
    return true;
  }

  static int _templateHash(RoutineTemplate t) => Object.hash(
        t.id,
        t.name,
        t.description,
        t.config,
        t.isBuiltIn,
      );

  static bool _setsEqual<T>(Set<T> a, Set<T> b) {
    if (a.length != b.length) return false;
    for (final item in a) {
      if (!b.contains(item)) return false;
    }
    return true;
  }
}

/// Typed reason why a backup file could not be decoded.
enum BackupDecodeFailureType {
  notJson,
  wrongApp,
  unsupportedSchemaVersion,
  newerSchemaVersion,
  invalidSection,
  invalidProduct,
}

/// Failure details returned by [BackupCodec.decode].
class BackupDecodeFailure {
  final BackupDecodeFailureType type;
  final String detail;

  const BackupDecodeFailure(this.type, this.detail);

  String get userMessage {
    switch (type) {
      case BackupDecodeFailureType.wrongApp:
        return 'This file is not an AM/PM backup';
      case BackupDecodeFailureType.newerSchemaVersion:
        return 'This backup was made by a newer version';
      case BackupDecodeFailureType.notJson:
      case BackupDecodeFailureType.unsupportedSchemaVersion:
      case BackupDecodeFailureType.invalidSection:
      case BackupDecodeFailureType.invalidProduct:
        return 'The file is damaged';
    }
  }

  @override
  String toString() => 'BackupDecodeFailure($type: $detail)';
}

/// Result of [BackupCodec.decode]: either validated [BackupData] or a failure.
sealed class BackupDecodeResult {
  const BackupDecodeResult();
}

final class BackupDecodeSuccess extends BackupDecodeResult {
  final BackupData data;
  const BackupDecodeSuccess(this.data);
}

final class BackupDecodeError extends BackupDecodeResult {
  final BackupDecodeFailure failure;
  const BackupDecodeError(this.failure);
}

/// Pure-Dart encoder/decoder for AM/PM offline backup JSON files.
class BackupCodec {
  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final Set<String> _validProductTypes = {
    for (final t in ProductType.values) t.name,
  };
  static final Set<String> _validUseTimes = {
    for (final u in UseTime.values) u.name,
  };

  /// Encodes [data] into a pretty-printed JSON string using the models'
  /// existing `toJson` methods.
  static String encode(BackupData data) {
    final sortedLogKeys = data.dailyLogs.keys.toList()..sort();
    final dailyLogsJson = <String, dynamic>{
      for (final key in sortedLogKeys) key: data.dailyLogs[key]!.toJson(),
    };

    // Reuse ReminderSettings.toJson and move pausedDates to its own section.
    final reminderJson = Map<String, dynamic>.from(
      data.reminderSettings.toJson(),
    )..remove('pausedDates');
    final sortedPausedDates = data.reminderSettings.pausedDates.toList()
      ..sort();

    final payload = <String, dynamic>{
      'app': backupAppId,
      'schemaVersion': data.schemaVersion,
      'exportedAt': data.exportedAt.toIso8601String(),
      'appVersion': data.appVersion,
      'data': <String, dynamic>{
        'products': data.products.map((p) => p.toJson()).toList(),
        'dailyLogs': dailyLogsJson,
        'reminderSettings': reminderJson,
        'pausedDates': sortedPausedDates,
        'themeMode': data.themeMode,
        'routineConfig': data.routineConfig.toJson(),
        'dayOverrides': DayOverrideCodec.toJsonMap(data.dayOverrides),
        if (data.irritationMode != null)
          'irritationMode': data.irritationMode!.toJson(),
        if (data.avoidList.isNotEmpty) 'avoidList': data.avoidList,
        if (data.skinDiary.isNotEmpty)
          'skinDiary': data.skinDiary.map((e) => e.toJson()).toList(),
        if (data.wishlist.isNotEmpty)
          'wishlist': data.wishlist.map((e) => e.toJson()).toList(),
        if (data.routineTemplates.isNotEmpty)
          'routineTemplates':
              data.routineTemplates.map((e) => e.toJson()).toList(),
        if (data.ingredientNotes.isNotEmpty)
          'ingredientNotes': data.ingredientNotes,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Decodes and validates a backup JSON string. Never throws; returns a typed
  /// [BackupDecodeError] if any section or item is invalid.
  static BackupDecodeResult decode(String raw) {
    try {
      if (raw.trim().isEmpty) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.notJson,
            'Backup content is empty',
          ),
        );
      }

      final dynamic decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException catch (e) {
        return BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.notJson,
            'Invalid JSON: ${e.message}',
          ),
        );
      }

      if (decoded is! Map) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.notJson,
            'Top-level JSON value must be an object',
          ),
        );
      }
      final root = Map<String, dynamic>.from(decoded);

      if (root['app'] != backupAppId) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.wrongApp,
            'Missing or unexpected "app" field',
          ),
        );
      }

      final rawVersion = root['schemaVersion'];
      if (rawVersion is! int || rawVersion < 1) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.unsupportedSchemaVersion,
            'Missing or invalid schemaVersion',
          ),
        );
      }
      if (rawVersion > backupSchemaVersion) {
        return BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.newerSchemaVersion,
            'Backup schemaVersion $rawVersion is newer than supported $backupSchemaVersion',
          ),
        );
      }

      final rawExportedAt = root['exportedAt'];
      final exportedAt =
          rawExportedAt is String ? DateTime.tryParse(rawExportedAt) : null;
      if (exportedAt == null) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid exportedAt timestamp',
          ),
        );
      }

      final rawAppVersion = root['appVersion'];
      if (rawAppVersion is! String || rawAppVersion.trim().isEmpty) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid appVersion',
          ),
        );
      }

      final rawData = root['data'];
      if (rawData is! Map) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid data section',
          ),
        );
      }
      final data = Map<String, dynamic>.from(rawData);

      // 1. Validate & parse products
      final rawProducts = data['products'];
      if (rawProducts is! List) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid products list',
          ),
        );
      }
      final products = <SkinCareProduct>[];
      final seenProductIds = <int>{};
      for (var i = 0; i < rawProducts.length; i++) {
        final productError = _validateProductJson(
          rawProducts[i],
          i,
          seenProductIds,
        );
        if (productError != null) {
          return BackupDecodeError(productError);
        }
        products.add(
          SkinCareProduct.fromJson(
            Map<String, dynamic>.from(rawProducts[i] as Map),
          ),
        );
      }

      // 2. Validate & parse dailyLogs
      final rawLogs = data['dailyLogs'];
      if (rawLogs is! Map) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid dailyLogs map',
          ),
        );
      }
      final dailyLogs = <String, DailyLogRecord>{};
      for (final entry in rawLogs.entries) {
        final key = entry.key;
        if (key is! String || !_isValidDateKey(key)) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid dailyLogs date key: $key',
            ),
          );
        }
        final value = entry.value;
        if (value is! Map) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid dailyLogs entry for $key',
            ),
          );
        }
        final map = Map<String, dynamic>.from(value);
        if (!_isIntList(map['am']) ||
            !_isIntList(map['pm']) ||
            map['done'] is! bool) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid dailyLogs fields for $key',
            ),
          );
        }
        if (map.containsKey('skipReason') &&
            !DailyLogRecord.isValidSkipReason(map['skipReason'])) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid skipReason for $key: ${map['skipReason']}',
            ),
          );
        }
        if (map.containsKey('skinCheckIn') &&
            !DailyLogRecord.isValidSkinCheckInList(map['skinCheckIn'])) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid skinCheckIn for $key: ${map['skinCheckIn']}',
            ),
          );
        }
        dailyLogs[key] = DailyLogRecord.fromJson(map);
      }

      // 3. Validate pausedDates
      final rawPausedDates = data['pausedDates'];
      if (rawPausedDates is! List) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid pausedDates list',
          ),
        );
      }
      for (final item in rawPausedDates) {
        if (item is! String || !_isValidDateKey(item)) {
          return BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid date in pausedDates: $item',
            ),
          );
        }
      }

      // 4. Validate & parse reminderSettings
      final rawReminder = data['reminderSettings'];
      if (rawReminder is! Map) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid reminderSettings object',
          ),
        );
      }
      final reminderMap = Map<String, dynamic>.from(rawReminder);
      if (reminderMap['morningEnabled'] is! bool ||
          reminderMap['nightEnabled'] is! bool ||
          !_isValidReminderTime(reminderMap['morningTime']) ||
          !_isValidReminderTime(reminderMap['nightTime']) ||
          (reminderMap.containsKey('followUpEnabled') &&
              reminderMap['followUpEnabled'] is! bool) ||
          (reminderMap.containsKey('weekendTimesEnabled') &&
              reminderMap['weekendTimesEnabled'] is! bool) ||
          (reminderMap.containsKey('weekendMorningTime') &&
              !_isValidReminderTime(reminderMap['weekendMorningTime'])) ||
          (reminderMap.containsKey('weekendNightTime') &&
              !_isValidReminderTime(reminderMap['weekendNightTime'])) ||
          (reminderMap.containsKey('quietHoursEnabled') &&
              reminderMap['quietHoursEnabled'] is! bool) ||
          (reminderMap.containsKey('quietHoursStart') &&
              !_isValidReminderTime(reminderMap['quietHoursStart'])) ||
          (reminderMap.containsKey('quietHoursEnd') &&
              !_isValidReminderTime(reminderMap['quietHoursEnd'])) ||
          (reminderMap.containsKey('sunscreenReapplyEnabled') &&
              reminderMap['sunscreenReapplyEnabled'] is! bool) ||
          (reminderMap.containsKey('sunscreenReapplyTime') &&
              !_isValidReminderTime(reminderMap['sunscreenReapplyTime'])) ||
          (reminderMap.containsKey('streakReminderEnabled') &&
              reminderMap['streakReminderEnabled'] is! bool) ||
          (reminderMap.containsKey('streakReminderTime') &&
              !_isValidReminderTime(reminderMap['streakReminderTime']))) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Invalid fields in reminderSettings',
          ),
        );
      }
      final rawPausedUntil = reminderMap['pausedUntil'];
      if (rawPausedUntil != null &&
          (rawPausedUntil is! String || !_isValidDateKey(rawPausedUntil))) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Invalid pausedUntil date in reminderSettings',
          ),
        );
      }
      reminderMap['pausedDates'] = rawPausedDates;
      final reminderSettings = ReminderSettings.fromJson(reminderMap);

      // 5. Validate themeMode
      final rawThemeMode = data['themeMode'];
      if (rawThemeMode is! String ||
          !validBackupThemeModes.contains(rawThemeMode)) {
        return const BackupDecodeError(
          BackupDecodeFailure(
            BackupDecodeFailureType.invalidSection,
            'Missing or invalid themeMode',
          ),
        );
      }

      // 6. Validate optional routineConfig (omitted in pre-1.3.0 backups -> defaults)
      var routineConfig = RoutineConfig.defaults;
      if (data.containsKey('routineConfig')) {
        final parsedConfig = RoutineConfig.tryFromJson(data['routineConfig']);
        if (parsedConfig == null) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid routineConfig section',
            ),
          );
        }
        routineConfig = parsedConfig;
      }

      // 7. Validate optional dayOverrides (omitted in pre-1.6.0 backups -> empty)
      var dayOverrides = const <String, DaySlotOverrides>{};
      if (data.containsKey('dayOverrides')) {
        final parsedOverrides =
            DayOverrideCodec.tryFromJsonMap(data['dayOverrides']);
        if (parsedOverrides == null) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid dayOverrides section',
            ),
          );
        }
        dayOverrides = parsedOverrides;
      }

      // 8. Validate optional irritationMode (omitted in pre-1.7.0 backups -> null)
      IrritationMode? irritationMode;
      if (data.containsKey('irritationMode')) {
        final parsedMode =
            IrritationMode.tryFromJson(data['irritationMode']);
        if (parsedMode == null) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid irritationMode section',
            ),
          );
        }
        irritationMode = parsedMode;
      }

      // 9. Validate optional avoidList (omitted in pre-1.15.0 backups -> empty)
      var avoidList = const <String>[];
      if (data.containsKey('avoidList')) {
        final parsedAvoid = AvoidListRules.tryParseList(data['avoidList']);
        if (parsedAvoid == null) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid avoidList section',
            ),
          );
        }
        avoidList = parsedAvoid;
      }

      var skinDiary = const <SkinDiaryEntry>[];
      if (data.containsKey('skinDiary')) {
        final rawDiary = data['skinDiary'];
        if (rawDiary is! List) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid skinDiary section',
            ),
          );
        }
        if (rawDiary.length > SkinDiaryEntry.maxEntries) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'skinDiary exceeds maximum of ${SkinDiaryEntry.maxEntries} entries',
            ),
          );
        }
        final parsed = <SkinDiaryEntry>[];
        for (final item in rawDiary) {
          final entry = SkinDiaryEntry.tryFromJson(item);
          if (entry == null) {
            return const BackupDecodeError(
              BackupDecodeFailure(
                BackupDecodeFailureType.invalidSection,
                'Invalid entry in skinDiary section',
              ),
            );
          }
          parsed.add(entry);
        }
        skinDiary = parsed;
      }

      var wishlist = const <WishlistItem>[];
      if (data.containsKey('wishlist')) {
        final rawWishlist = data['wishlist'];
        if (rawWishlist is! List) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid wishlist section',
            ),
          );
        }
        if (rawWishlist.length > WishlistItem.maxItems) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'wishlist exceeds maximum of ${WishlistItem.maxItems} items',
            ),
          );
        }
        final parsed = <WishlistItem>[];
        for (final item in rawWishlist) {
          final entry = WishlistItem.tryFromJson(item);
          if (entry == null) {
            return const BackupDecodeError(
              BackupDecodeFailure(
                BackupDecodeFailureType.invalidSection,
                'Invalid entry in wishlist section',
              ),
            );
          }
          parsed.add(entry);
        }
        wishlist = parsed;
      }

      var routineTemplates = const <RoutineTemplate>[];
      if (data.containsKey('routineTemplates')) {
        final rawTemplates = data['routineTemplates'];
        if (rawTemplates is! List) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid routineTemplates section',
            ),
          );
        }
        if (rawTemplates.length > RoutineTemplate.maxCustomTemplates) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'routineTemplates exceeds maximum of ${RoutineTemplate.maxCustomTemplates} templates',
            ),
          );
        }
        final parsed = <RoutineTemplate>[];
        for (final item in rawTemplates) {
          final entry = RoutineTemplate.tryFromJson(item);
          if (entry == null) {
            return const BackupDecodeError(
              BackupDecodeFailure(
                BackupDecodeFailureType.invalidSection,
                'Invalid entry in routineTemplates section',
              ),
            );
          }
          parsed.add(entry);
        }
        routineTemplates = parsed;
      }

      var ingredientNotes = const <String, String>{};
      if (data.containsKey('ingredientNotes')) {
        final rawNotes = data['ingredientNotes'];
        if (rawNotes is! Map) {
          return const BackupDecodeError(
            BackupDecodeFailure(
              BackupDecodeFailureType.invalidSection,
              'Invalid ingredientNotes section',
            ),
          );
        }
        final parsed = <String, String>{};
        for (final entry in rawNotes.entries) {
          if (entry.key is! String || entry.value is! String) {
            return const BackupDecodeError(
              BackupDecodeFailure(
                BackupDecodeFailureType.invalidSection,
                'Invalid entry in ingredientNotes section',
              ),
            );
          }
          parsed[entry.key as String] = entry.value as String;
        }
        ingredientNotes = parsed;
      }

      return BackupDecodeSuccess(
        BackupData(
          schemaVersion: rawVersion,
          exportedAt: exportedAt,
          appVersion: rawAppVersion,
          products: products,
          dailyLogs: dailyLogs,
          reminderSettings: reminderSettings,
          themeMode: rawThemeMode,
          routineConfig: routineConfig,
          dayOverrides: dayOverrides,
          irritationMode: irritationMode,
          avoidList: avoidList,
          skinDiary: skinDiary,
          wishlist: wishlist,
          routineTemplates: routineTemplates,
          ingredientNotes: ingredientNotes,
        ),
      );
    } catch (e) {
      return BackupDecodeError(
        BackupDecodeFailure(
          BackupDecodeFailureType.notJson,
          'Unexpected decode error: $e',
        ),
      );
    }
  }

  static BackupDecodeFailure? _validateProductJson(
    dynamic raw,
    int index,
    Set<int> seenIds,
  ) {
    if (raw is! Map) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index is not an object',
      );
    }
    final map = Map<String, dynamic>.from(raw);
    final rawId = map['id'];
    if (rawId is! int) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has missing or non-int id',
      );
    }
    if (rawId < SkinCareProduct.minProductId) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has id $rawId <= 0 (must be 1..${SkinCareProduct.maxProductId})',
      );
    }
    if (rawId > SkinCareProduct.maxProductId) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has id $rawId above max ${SkinCareProduct.maxProductId}',
      );
    }
    if (!seenIds.add(rawId)) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Duplicate product id $rawId at index $index',
      );
    }
    final name = map['name'];
    if (name is! String || name.trim().isEmpty) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has missing or empty name',
      );
    }
    final type = map['type'];
    if (type is! String || !_validProductTypes.contains(type)) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid type: $type',
      );
    }
    final useTime = map['useTime'];
    if (useTime is! String || !_validUseTimes.contains(useTime)) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid useTime: $useTime',
      );
    }
    final actives = map['actives'];
    if (actives is! List) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has missing or non-list actives',
      );
    }
    for (final active in actives) {
      if (active is! String || ActiveIngredient.tryFromJson(active) == null) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has unknown active: $active',
        );
      }
    }
    final openedDate = map['openedDate'];
    if (openedDate != null && openedDate is! int) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid openedDate',
      );
    }
    final expiryDate = map['expiryDate'];
    if (expiryDate != null && expiryDate is! int) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid expiryDate',
      );
    }
    final expiryReminder = map['expiryReminder'];
    if (expiryReminder != null &&
        (expiryReminder is! String ||
            ExpiryReminder.tryFromJson(expiryReminder) == null)) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid expiryReminder: $expiryReminder',
      );
    }
    if (map.containsKey('note')) {
      final rawNote = map['note'];
      if (rawNote is! String ||
          rawNote.length > SkinCareProduct.maxNoteLength) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid note',
        );
      }
    }
    if (map.containsKey('rating')) {
      final rawRating = map['rating'];
      if (rawRating is! int || !SkinCareProduct.isValidRating(rawRating)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid rating: $rawRating',
        );
      }
    }
    if (map.containsKey('waitMinutes')) {
      final rawWait = map['waitMinutes'];
      if (rawWait is! int || !SkinCareProduct.isValidWaitMinutes(rawWait)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid waitMinutes: $rawWait',
        );
      }
    }
    if (map.containsKey('testing') && map['testing'] is! bool) {
      return BackupDecodeFailure(
        BackupDecodeFailureType.invalidProduct,
        'Product at index $index has invalid testing: ${map['testing']}',
      );
    }
    if (map.containsKey('status')) {
      final rawStatus = map['status'];
      if (rawStatus is! String || ProductStatus.tryFromJson(rawStatus) == null) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid status: $rawStatus',
        );
      }
    }
    if (map.containsKey('priceCents')) {
      final rawPrice = map['priceCents'];
      if (rawPrice is! int || !SkinCareProduct.isValidPriceCents(rawPrice)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid priceCents: $rawPrice',
        );
      }
    }
    if (map.containsKey('purchasedOn')) {
      final rawPurchasedOn = map['purchasedOn'];
      if (rawPurchasedOn is! String ||
          SkinCareProduct.tryParseDateOnly(rawPurchasedOn) == null) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid purchasedOn: $rawPurchasedOn',
        );
      }
    }
    if (map.containsKey('concentration')) {
      final rawConcentration = map['concentration'];
      if (rawConcentration is! String ||
          rawConcentration.length > SkinCareProduct.maxConcentrationLength) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid concentration',
        );
      }
    }
    if (map.containsKey('paoMonths')) {
      final rawPao = map['paoMonths'];
      if (rawPao is! int || !SkinCareProduct.isValidPaoMonths(rawPao)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid paoMonths: $rawPao',
        );
      }
    }
    if (map.containsKey('pinnedWeekdays')) {
      final rawPinned = map['pinnedWeekdays'];
      if (rawPinned is! List ||
          rawPinned.any(
            (d) => d is! int || d < DateTime.monday || d > DateTime.sunday,
          )) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid pinnedWeekdays',
        );
      }
    }
    if (map.containsKey('stepOrderLock')) {
      final rawLock = map['stepOrderLock'];
      if (rawLock is! int || !SkinCareProduct.isValidStepOrderLock(rawLock)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid stepOrderLock: $rawLock',
        );
      }
    }
    if (map.containsKey('volumeMl')) {
      final rawVol = map['volumeMl'];
      if (rawVol is! int || !SkinCareProduct.isValidVolumeMl(rawVol)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid volumeMl: $rawVol',
        );
      }
    }
    if (map.containsKey('emptyCount')) {
      final rawEmpty = map['emptyCount'];
      if (rawEmpty is! int || !SkinCareProduct.isValidEmptyCount(rawEmpty)) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid emptyCount: $rawEmpty',
        );
      }
    }
    if (map.containsKey('photoPath')) {
      final rawPhoto = map['photoPath'];
      if (rawPhoto is! String || rawPhoto.trim().isEmpty) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid photoPath',
        );
      }
    }
    if (map.containsKey('zone')) {
      final rawZone = map['zone'];
      if (BodyZone.tryFromJson(rawZone) == null) {
        return BackupDecodeFailure(
          BackupDecodeFailureType.invalidProduct,
          'Product at index $index has invalid zone: $rawZone',
        );
      }
    }
    return null;
  }

  static bool _isValidDateKey(String value) {
    if (!_dateKeyPattern.hasMatch(value)) return false;
    final parts = value.split('-');
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return false;
    final dt = DateTime(y, m, d);
    return dt.year == y && dt.month == m && dt.day == d;
  }

  static bool _isIntList(dynamic raw) {
    if (raw is! List) return false;
    for (final item in raw) {
      if (item is! int) return false;
    }
    return true;
  }

  static bool _isValidReminderTime(dynamic raw) {
    if (raw is! Map) return false;
    final h = raw['hour'];
    final m = raw['minute'];
    return h is int && m is int && h >= 0 && h <= 23 && m >= 0 && m <= 59;
  }
}
