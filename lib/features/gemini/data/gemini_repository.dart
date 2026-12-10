import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/features/gemini/data/gemini_key_store.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/domain/gemini_models.dart';

/// Shared Riverpod provider for Gemini API operations (`AMPM-018`).
final geminiRepositoryProvider = Provider<GeminiRepository>(
  (ref) => GeminiRepository(
    client: ref.read(httpJsonClientProvider),
    keyStore: ref.read(geminiKeyStoreProvider),
  ),
);

/// Sole caller of [HttpJsonClient] for Gemini API requests.
///
/// Enforces:
/// - HTTPS-only requests to [GeminiApiConfig] endpoints
/// - API key passed strictly via `x-goog-api-key` header (never in URLs)
/// - 30-second timeout with no retry loops
/// - Plain-English error mapping without ever logging or returning the key
class GeminiRepository {
  final HttpJsonClient _client;
  final GeminiKeyStore _keyStore;

  const GeminiRepository({
    required HttpJsonClient client,
    required GeminiKeyStore keyStore,
  })  : _client = client,
        _keyStore = keyStore;

  /// Maps a [NetworkException] into a safe [GeminiException] with a plain user
  /// message that never contains the API key or raw server payloads.
  static GeminiException mapNetworkError(NetworkException error) {
    switch (error.kind) {
      case NetworkErrorKind.offline:
        return const GeminiException(
          GeminiErrorKind.offline,
          GeminiApiConfig.offlineMessage,
        );
      case NetworkErrorKind.timeout:
        return const GeminiException(
          GeminiErrorKind.timeout,
          GeminiApiConfig.timeoutMessage,
        );
      case NetworkErrorKind.httpError:
        final code = error.statusCode ?? 0;
        if (code == 400 || code == 401 || code == 403) {
          return GeminiException(
            GeminiErrorKind.keyRejected,
            GeminiApiConfig.keyRejectedMessage,
            statusCode: code,
          );
        }
        if (code == 429) {
          return GeminiException(
            GeminiErrorKind.rateLimited,
            GeminiApiConfig.rateLimitMessage,
            statusCode: code,
          );
        }
        return GeminiException(
          GeminiErrorKind.serviceUnavailable,
          GeminiApiConfig.serviceUnavailableMessage,
          statusCode: error.statusCode,
        );
      case NetworkErrorKind.malformedJson:
      case NetworkErrorKind.responseTooLarge:
        return const GeminiException(
          GeminiErrorKind.invalidResponse,
          GeminiApiConfig.invalidResponseMessage,
        );
      case NetworkErrorKind.insecureUrl:
        return const GeminiException(
          GeminiErrorKind.serviceUnavailable,
          GeminiApiConfig.serviceUnavailableMessage,
        );
    }
  }

  Future<String> _resolveKey({String? candidateKey}) async {
    final candidate = candidateKey?.trim() ?? '';
    if (candidate.isNotEmpty) return candidate;
    final stored = (await _keyStore.readKey())?.trim() ?? '';
    if (stored.isEmpty) {
      throw const GeminiException(
        GeminiErrorKind.missingKey,
        GeminiApiConfig.missingKeyMessage,
      );
    }
    return stored;
  }

  /// Tests either [candidateKey] (if non-empty) or the stored API key against
  /// `GET /v1beta/models/<model>` using the `x-goog-api-key` header.
  Future<void> testKey({String? candidateKey}) async {
    final key = await _resolveKey(candidateKey: candidateKey);
    final Object? decoded;
    try {
      decoded = await _client.getJson(
        GeminiApiConfig.modelInfoUri(),
        headers: <String, String>{GeminiApiConfig.apiKeyHeader: key},
        timeout: GeminiApiConfig.timeout,
      );
    } on NetworkException catch (e) {
      throw mapNetworkError(e);
    }

    if (decoded is! Map || decoded['name'] is! String) {
      throw const GeminiException(
        GeminiErrorKind.invalidResponse,
        GeminiApiConfig.invalidResponseMessage,
      );
    }
  }

  /// Sends only the sanitized ingredient list in [input] to Gemini and returns
  /// validated, read-only one-line descriptions (max 40).
  Future<List<IngredientExplanation>> explainIngredients(
    PreparedExplainInput input,
  ) async {
    if (input.isEmpty) {
      return const <IngredientExplanation>[];
    }
    final key = await _resolveKey();
    final Object? decoded;
    try {
      decoded = await _client.postJson(
        GeminiApiConfig.generateContentUri(),
        body: GeminiRequestBuilder.buildExplainRequest(input),
        headers: <String, String>{GeminiApiConfig.apiKeyHeader: key},
        timeout: GeminiApiConfig.timeout,
      );
    } on NetworkException catch (e) {
      throw mapNetworkError(e);
    }

    return IngredientExplanation.parseFromGeminiResponse(decoded);
  }

  /// Sends only the downscaled, EXIF-stripped [image] to Gemini and returns
  /// sanitized product name, brand, and ingredients text for manual review.
  Future<ScannedLabelResult> scanLabel(PreparedLabelImage image) async {
    if (image.jpegBytes.isEmpty ||
        image.jpegBytes.length > PreparedLabelImage.maxEncodedBytes ||
        image.width <= 0 ||
        image.height <= 0 ||
        image.width > PreparedLabelImage.maxLongSide ||
        image.height > PreparedLabelImage.maxLongSide ||
        !PreparedLabelImage.isJpeg(image.jpegBytes) ||
        PreparedLabelImage.hasExifMarker(image.jpegBytes)) {
      throw const GeminiException(
        GeminiErrorKind.invalidResponse,
        'Image must be a downscaled JPEG without EXIF metadata.',
      );
    }
    final key = await _resolveKey();
    final Object? decoded;
    try {
      decoded = await _client.postJson(
        GeminiApiConfig.generateContentUri(),
        body: GeminiRequestBuilder.buildScanLabelRequest(image),
        headers: <String, String>{GeminiApiConfig.apiKeyHeader: key},
        timeout: GeminiApiConfig.timeout,
      );
    } on NetworkException catch (e) {
      throw mapNetworkError(e);
    }

    return ScannedLabelResult.parseFromGeminiResponse(decoded);
  }
}
