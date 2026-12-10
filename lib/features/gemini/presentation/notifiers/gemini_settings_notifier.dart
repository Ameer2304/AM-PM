import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/gemini/data/gemini_key_store.dart';

/// Hive key for the "Gemini assist" switch (excluded from backups).
const String geminiEnabledStorageKey = 'am_pm_gemini_enabled';

/// Hive key remembering first-use consent acceptance (missing = false; excluded from backups).
const String geminiConsentAcceptedStorageKey = 'am_pm_gemini_consent_accepted';

/// Device-local Gemini assist configuration state.
///
/// Deliberately stores only [hasKey] (never the raw API key string) so secrets
/// never appear in widget trees, provider dumps, or crash diagnostics.
class GeminiSettingsState {
  final bool enabled;
  final bool consentAccepted;
  final bool hasKey;
  final bool keyLoaded;

  const GeminiSettingsState({
    required this.enabled,
    required this.consentAccepted,
    required this.hasKey,
    required this.keyLoaded,
  });

  /// True when Gemini action buttons should be shown for the current settings.
  bool isAvailable({required bool onlineFeaturesEnabled}) =>
      onlineFeaturesEnabled && enabled && hasKey;

  GeminiSettingsState copyWith({
    bool? enabled,
    bool? consentAccepted,
    bool? hasKey,
    bool? keyLoaded,
  }) {
    return GeminiSettingsState(
      enabled: enabled ?? this.enabled,
      consentAccepted: consentAccepted ?? this.consentAccepted,
      hasKey: hasKey ?? this.hasKey,
      keyLoaded: keyLoaded ?? this.keyLoaded,
    );
  }
}

final geminiSettingsProvider =
    StateNotifierProvider<GeminiSettingsNotifier, GeminiSettingsState>((ref) {
  return GeminiSettingsNotifier(
    ref.read(sessionManagerProvider),
    ref.read(geminiKeyStoreProvider),
  );
});

/// Manages the local Gemini assist switch, first-use consent flag, and secure
/// API key lifecycle. None of these values are included in app backups or logs.
class GeminiSettingsNotifier extends StateNotifier<GeminiSettingsState> {
  final SessionManager _sessionManager;
  final GeminiKeyStore _keyStore;

  GeminiSettingsNotifier(this._sessionManager, this._keyStore)
      : super(
          GeminiSettingsState(
            enabled: _loadBool(
              _sessionManager,
              geminiEnabledStorageKey,
              defaultValue: true,
              corruptName: 'gemini_enabled',
            ),
            consentAccepted: _loadBool(
              _sessionManager,
              geminiConsentAcceptedStorageKey,
              defaultValue: false,
              corruptName: 'gemini_consent',
            ),
            hasKey: false,
            keyLoaded: false,
          ),
        ) {
    loadKeyStatus();
  }

  static bool _loadBool(
    SessionManager sessionManager,
    String key, {
    required bool defaultValue,
    required String corruptName,
  }) {
    try {
      final raw = sessionManager.getRaw(key);
      if (raw == null) return defaultValue;
      if (raw is bool) return raw;
      sessionManager.preserveCorruptValue(name: corruptName, rawValue: raw);
      return defaultValue;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading Gemini preference ($corruptName): $e',
        tag: 'GeminiSettings',
      );
      return defaultValue;
    }
  }

  /// Refreshes [GeminiSettingsState.hasKey] from [GeminiKeyStore].
  Future<void> loadKeyStatus() async {
    try {
      final key = await _keyStore.readKey();
      if (!mounted) return;
      state = state.copyWith(
        hasKey: key != null && key.trim().isNotEmpty,
        keyLoaded: true,
      );
    } catch (_) {
      AppLogger.logWarning(
        'Could not read Gemini key status from secure storage.',
        tag: 'GeminiSettings',
      );
      if (!mounted) return;
      state = state.copyWith(hasKey: false, keyLoaded: true);
    }
  }

  Future<bool> setEnabled(bool value) async {
    if (value == state.enabled) return true;
    try {
      await _sessionManager.storeBool(geminiEnabledStorageKey, value);
      state = state.copyWith(enabled: value);
      return true;
    } catch (_) {
      AppLogger.logError(
        'Error saving Gemini assist toggle.',
        tag: 'GeminiSettings',
      );
      return false;
    }
  }

  Future<bool> acceptConsent() async {
    if (state.consentAccepted) return true;
    try {
      await _sessionManager.storeBool(geminiConsentAcceptedStorageKey, true);
      state = state.copyWith(consentAccepted: true);
      return true;
    } catch (_) {
      AppLogger.logError(
        'Error saving Gemini consent flag.',
        tag: 'GeminiSettings',
      );
      return false;
    }
  }

  /// Saves [rawKey] in secure storage. Rejects blank input. Never logs the key.
  Future<bool> saveApiKey(String rawKey) async {
    final cleaned = rawKey.trim();
    if (cleaned.isEmpty) return false;
    try {
      await _keyStore.writeKey(cleaned);
      if (!mounted) return true;
      state = state.copyWith(hasKey: true, keyLoaded: true);
      return true;
    } catch (_) {
      AppLogger.logError(
        'Error saving Gemini API key to secure storage.',
        tag: 'GeminiSettings',
      );
      return false;
    }
  }

  /// Removes the saved API key from secure storage.
  Future<bool> removeApiKey() async {
    try {
      await _keyStore.deleteKey();
      if (!mounted) return true;
      state = state.copyWith(hasKey: false, keyLoaded: true);
      return true;
    } catch (_) {
      AppLogger.logError(
        'Error removing Gemini API key from secure storage.',
        tag: 'GeminiSettings',
      );
      return false;
    }
  }

  /// Reads the stored API key on demand for an explicit user-confirmed request.
  Future<String?> readStoredKey() async {
    try {
      return await _keyStore.readKey();
    } catch (_) {
      return null;
    }
  }
}
