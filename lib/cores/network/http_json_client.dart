import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/constants/app_version.dart';

/// Categorized network failure modes surfaced by [HttpJsonClient].
enum NetworkErrorKind {
  offline,
  timeout,
  httpError,
  malformedJson,
  responseTooLarge,
  insecureUrl,
}

/// Typed exception thrown by [HttpJsonClient] for every failed request.
class NetworkException implements Exception {
  final NetworkErrorKind kind;
  final String message;
  final int? statusCode;

  const NetworkException(
    this.kind,
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => statusCode == null
      ? 'NetworkException($kind: $message)'
      : 'NetworkException($kind [$statusCode]: $message)';
}

/// Minimal HTTPS JSON GET/POST interface so network callers can be faked in tests.
abstract class HttpJsonClient {
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  });

  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  });
}

/// Riverpod provider supplying the shared [HttpJsonClient].
final httpJsonClientProvider = Provider<HttpJsonClient>(
  (ref) => DartHttpJsonClient(),
);

/// HTTPS-only `dart:io` [HttpClient] wrapper with bounded timeout and size cap.
///
/// Enforces:
/// - `https` scheme only (no cleartext HTTP)
/// - Bounded overall timeout (default 10 s; caller may override, e.g. 30 s) with no retries
/// - 1 MB maximum response size (checked on header and streamed chunks)
/// - Explicit `User-Agent: AM-PM/<version>`
/// - Guarded UTF-8 and JSON decoding without logging request headers or secrets
class DartHttpJsonClient implements HttpJsonClient {
  static const Duration defaultTimeout = Duration(seconds: 10);
  static const int defaultMaxResponseBytes = 1024 * 1024;

  final Duration timeout;
  final int maxResponseBytes;
  final String userAgent;
  final HttpClient Function() _clientFactory;

  DartHttpJsonClient({
    this.timeout = defaultTimeout,
    this.maxResponseBytes = defaultMaxResponseBytes,
    this.userAgent = 'AM-PM/$kAppVersion',
    HttpClient Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  @override
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    return _send(
      method: 'GET',
      uri: uri,
      headers: headers,
      effectiveTimeout: timeout ?? this.timeout,
    );
  }

  @override
  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    return _send(
      method: 'POST',
      uri: uri,
      body: body,
      headers: headers,
      effectiveTimeout: timeout ?? this.timeout,
    );
  }

  Future<Object?> _send({
    required String method,
    required Uri uri,
    Map<String, Object?>? body,
    Map<String, String>? headers,
    required Duration effectiveTimeout,
  }) async {
    if (uri.scheme.toLowerCase() != 'https') {
      throw const NetworkException(
        NetworkErrorKind.insecureUrl,
        'Only HTTPS requests are allowed.',
      );
    }

    final client = _clientFactory();
    client.connectionTimeout = effectiveTimeout;
    client.userAgent = userAgent;

    try {
      return await _execute(
        client,
        method: method,
        uri: uri,
        body: body,
        headers: headers,
      ).timeout(effectiveTimeout);
    } on NetworkException {
      rethrow;
    } on TimeoutException {
      throw const NetworkException(
        NetworkErrorKind.timeout,
        'Request timed out.',
      );
    } on SocketException catch (e) {
      throw NetworkException(
        NetworkErrorKind.offline,
        'No network connection: ${e.message}',
      );
    } on HandshakeException catch (e) {
      throw NetworkException(
        NetworkErrorKind.offline,
        'Secure connection failed: ${e.message}',
      );
    } on TlsException catch (e) {
      throw NetworkException(
        NetworkErrorKind.offline,
        'TLS error: ${e.message}',
      );
    } on HttpException catch (e) {
      throw NetworkException(
        NetworkErrorKind.offline,
        'HTTP transport error: ${e.message}',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Object?> _execute(
    HttpClient client, {
    required String method,
    required Uri uri,
    Map<String, Object?>? body,
    Map<String, String>? headers,
  }) async {
    final HttpClientRequest request = method == 'POST'
        ? await client.postUrl(uri)
        : await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, userAgent);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (headers != null) {
      headers.forEach((name, value) {
        request.headers.set(name, value);
      });
    }
    if (body != null) {
      final encoded = utf8.encode(jsonEncode(body));
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(HttpHeaders.contentLengthHeader, encoded.length);
      request.add(encoded);
    }

    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw NetworkException(
        NetworkErrorKind.httpError,
        'Server returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    if (response.contentLength > maxResponseBytes) {
      throw NetworkException(
        NetworkErrorKind.responseTooLarge,
        'Response exceeded $maxResponseBytes bytes.',
      );
    }

    final builder = BytesBuilder(copy: false);
    var totalBytes = 0;
    await for (final chunk in response) {
      totalBytes += chunk.length;
      if (totalBytes > maxResponseBytes) {
        throw NetworkException(
          NetworkErrorKind.responseTooLarge,
          'Response exceeded $maxResponseBytes bytes.',
        );
      }
      builder.add(chunk);
    }

    try {
      final text = utf8.decode(builder.takeBytes());
      return jsonDecode(text);
    } on FormatException catch (e) {
      throw NetworkException(
        NetworkErrorKind.malformedJson,
        'Invalid JSON response: ${e.message}',
      );
    }
  }
}
