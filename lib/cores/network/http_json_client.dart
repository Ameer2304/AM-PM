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

/// Minimal HTTPS JSON GET interface so lookup code can be faked in tests.
abstract class HttpJsonClient {
  Future<Object?> getJson(Uri uri);
}

/// Riverpod provider supplying the shared [HttpJsonClient].
final httpJsonClientProvider = Provider<HttpJsonClient>(
  (ref) => DartHttpJsonClient(),
);

/// HTTPS-only `dart:io` [HttpClient] wrapper with bounded timeout and size cap.
///
/// Enforces:
/// - `https` scheme only (no cleartext HTTP)
/// - 10-second overall timeout with no automatic retries
/// - 1 MB maximum response size (checked on header and streamed chunks)
/// - Explicit `User-Agent: AM-PM/<version>`
/// - Guarded UTF-8 and JSON decoding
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
  Future<Object?> getJson(Uri uri) async {
    if (uri.scheme.toLowerCase() != 'https') {
      throw NetworkException(
        NetworkErrorKind.insecureUrl,
        'Only HTTPS requests are allowed.',
      );
    }

    final client = _clientFactory();
    client.connectionTimeout = timeout;
    client.userAgent = userAgent;

    try {
      return await _execute(client, uri).timeout(timeout);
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

  Future<Object?> _execute(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, userAgent);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');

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
