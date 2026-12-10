import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Storage key used inside Android Keystore-backed [FlutterSecureStorage].
/// Excluded from Android Auto Backup (`backup_rules.xml`,
/// `data_extraction_rules.xml`) and excluded from app JSON backups.
const String geminiApiKeySecureStorageKey = 'am_pm_gemini_api_key';

/// Minimal secret store abstraction so Gemini key storage can be faked in tests.
///
/// Implementations must never log key contents.
abstract class GeminiKeyStore {
  Future<String?> readKey();
  Future<void> writeKey(String apiKey);
  Future<void> deleteKey();
}

/// Production [GeminiKeyStore] backed by `flutter_secure_storage`
/// (Android Keystore RSA-OAEP + AES-GCM, zero extra Android permissions).
class FlutterSecureGeminiKeyStore implements GeminiKeyStore {
  static const AndroidOptions _androidOptions = AndroidOptions();

  final FlutterSecureStorage _storage;

  FlutterSecureGeminiKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(aOptions: _androidOptions);

  @override
  Future<String?> readKey() async {
    final value = await _storage.read(key: geminiApiKeySecureStorageKey);
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<void> writeKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await deleteKey();
      return;
    }
    await _storage.write(key: geminiApiKeySecureStorageKey, value: trimmed);
  }

  @override
  Future<void> deleteKey() async {
    await _storage.delete(key: geminiApiKeySecureStorageKey);
  }
}

/// Riverpod provider supplying the [GeminiKeyStore].
final geminiKeyStoreProvider = Provider<GeminiKeyStore>(
  (ref) => FlutterSecureGeminiKeyStore(),
);
