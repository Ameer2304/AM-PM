import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

const String currencyLabelStorageKey = 'am_pm_currency_label';
const String defaultCurrencyLabel = 'RM';
const int maxCurrencyLabelLength = 10;

final currencyLabelProvider =
    StateNotifierProvider<CurrencyLabelNotifier, String>((ref) {
  return CurrencyLabelNotifier(ref.read(sessionManagerProvider));
});

/// Persists the free-form currency label shown next to optional product prices
/// on the Shelf. Stored locally in Hive and excluded from JSON backups.
class CurrencyLabelNotifier extends StateNotifier<String> {
  final SessionManager _sessionManager;

  CurrencyLabelNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static String _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(currencyLabelStorageKey);
      if (raw == null) return defaultCurrencyLabel;
      if (raw is String) {
        final trimmed = raw.trim();
        if (trimmed.isNotEmpty && trimmed.length <= maxCurrencyLabelLength) {
          return trimmed;
        }
      }
      sessionManager.preserveCorruptValue(
        name: 'currency_label',
        rawValue: raw,
      );
      return defaultCurrencyLabel;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading currency label: $e',
        tag: 'CurrencyLabelNotifier',
      );
      return defaultCurrencyLabel;
    }
  }

  Future<bool> setCurrencyLabel(String raw) async {
    final trimmed = raw.trim();
    final normalized = trimmed.isEmpty
        ? defaultCurrencyLabel
        : (trimmed.length > maxCurrencyLabelLength
            ? trimmed.substring(0, maxCurrencyLabelLength)
            : trimmed);
    if (normalized == state) return true;
    try {
      await _sessionManager.storeBuiltInType(
        currencyLabelStorageKey,
        normalized,
      );
      state = normalized;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting currency label: $e',
        tag: 'CurrencyLabelNotifier',
      );
      return false;
    }
  }
}
