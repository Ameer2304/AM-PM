/// Single source of truth for Gemini API constants and error types (`AMPM-018`).
///
/// Model verified against https://ai.google.dev/gemini-api/docs/models and
/// https://ai.google.dev/gemini-api/docs/models/gemini-3.5-flash-lite:
/// `gemini-3.5-flash-lite` is a current, stable, free-tier-capable fast model
/// supporting text + image input and JSON Schema structured outputs.
class GeminiApiConfig {
  static const String modelName = 'gemini-3.5-flash-lite';
  static const String apiHost = 'generativelanguage.googleapis.com';
  static const String generateContentPath =
      '/v1beta/models/$modelName:generateContent';
  static const String modelInfoPath = '/v1beta/models/$modelName';

  /// Authentication header sent over HTTPS (the API key is never put in URLs).
  static const String apiKeyHeader = 'x-goog-api-key';

  /// Request timeout (no automatic retry loops).
  static const Duration timeout = Duration(seconds: 30);

  /// User-facing link for creating a free personal key in Google AI Studio.
  static const String aiStudioKeyUrl = 'https://aistudio.google.com/apikey';

  /// Official Gemini API Additional Terms of Service URL.
  static const String termsUrl = 'https://ai.google.dev/gemini-api/terms';

  /// Required label shown on every Gemini output.
  static const String disclaimer =
      'AI-generated, may be wrong, not medical advice';

  /// Plain-English user error messages.
  static const String keyRejectedMessage = 'Key rejected';
  static const String rateLimitMessage = 'Rate limit reached, try later';
  static const String serviceUnavailableMessage = 'Service unavailable';
  static const String timeoutMessage = 'Request timed out, try later';
  static const String offlineMessage =
      'No connection. Check your internet and try again.';
  static const String invalidResponseMessage =
      'Could not read a valid response from Gemini.';
  static const String missingKeyMessage =
      'Add a Gemini API key in Settings > Online features first.';
  static const String disabledMessage =
      'Gemini assist is turned off in Settings.';

  /// Exact HTTPS URI for `generateContent` (no query parameters).
  static Uri generateContentUri() => Uri.https(apiHost, generateContentPath);

  /// Exact HTTPS URI for `models.get` used to verify an API key (no query params).
  static Uri modelInfoUri() => Uri.https(apiHost, modelInfoPath);
}

/// Categorized Gemini error kinds surfaced to the UI.
enum GeminiErrorKind {
  missingKey,
  disabled,
  keyRejected,
  rateLimited,
  serviceUnavailable,
  offline,
  timeout,
  invalidResponse,
}

/// Typed exception carrying a plain-English user-facing error message.
class GeminiException implements Exception {
  final GeminiErrorKind kind;
  final String userMessage;
  final int? statusCode;

  const GeminiException(
    this.kind,
    this.userMessage, {
    this.statusCode,
  });

  @override
  String toString() => statusCode == null
      ? 'GeminiException($kind: $userMessage)'
      : 'GeminiException($kind [$statusCode]: $userMessage)';
}
