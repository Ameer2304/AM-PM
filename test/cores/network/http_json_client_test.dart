import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/constants/app_version.dart';
import 'package:am_pm/cores/network/http_json_client.dart';

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = [value.toString()];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  @override
  final int contentLength;
  final List<List<int>> _chunks;
  final Duration? _delay;

  _FakeHttpClientResponse({
    required this.statusCode,
    required List<List<int>> chunks,
    int? contentLength,
    Duration? delay,
  })  : _chunks = chunks,
        contentLength = contentLength ??
            chunks.fold<int>(0, (sum, c) => sum + c.length),
        _delay = delay;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    Future<void> emit(StreamController<List<int>> controller) async {
      if (_delay != null) {
        await Future<void>.delayed(_delay);
      }
      for (final chunk in _chunks) {
        if (controller.isClosed) return;
        controller.add(chunk);
      }
      await controller.close();
    }

    final controller = StreamController<List<int>>();
    emit(controller);
    return controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final _FakeHttpHeaders headers = _FakeHttpHeaders();
  final List<int> writtenBytes = <int>[];
  final Future<HttpClientResponse> Function() _onClose;

  _FakeHttpClientRequest(this._onClose);

  @override
  void add(List<int> data) {
    writtenBytes.addAll(data);
  }

  @override
  Future<HttpClientResponse> close() => _onClose();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  final Future<HttpClientResponse> Function(Uri uri, _FakeHttpHeaders headers)
      handler;
  Uri? lastUri;
  _FakeHttpHeaders? lastHeaders;
  String? lastMethod;
  List<int> lastWrittenBytes = const [];
  bool closed = false;

  @override
  Duration? connectionTimeout;

  @override
  String? userAgent;

  _FakeHttpClient(this.handler);

  Future<HttpClientRequest> _open(String method, Uri url) async {
    lastMethod = method;
    lastUri = url;
    late _FakeHttpClientRequest req;
    req = _FakeHttpClientRequest(() {
      lastWrittenBytes = List<int>.from(req.writtenBytes);
      return handler(url, req.headers);
    });
    lastHeaders = req.headers;
    return req;
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _open('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => _open('POST', url);

  @override
  void close({bool force = false}) {
    closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('DartHttpJsonClient', () {
    test('rejects cleartext HTTP URLs without opening a connection', () async {
      var factoryCalled = false;
      final client = DartHttpJsonClient(
        clientFactory: () {
          factoryCalled = true;
          return _FakeHttpClient((_, __) async {
            throw StateError('should not be called');
          });
        },
      );

      await expectLater(
        () => client.getJson(Uri.parse('http://example.invalid/products')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.insecureUrl,
          ),
        ),
      );
      expect(factoryCalled, isFalse);
    });

    test('sends AM-PM User-Agent, decodes valid JSON, and closes client',
        () async {
      late _FakeHttpClient fake;
      final client = DartHttpJsonClient(
        clientFactory: () {
          fake = _FakeHttpClient((uri, headers) async {
            return _FakeHttpClientResponse(
              statusCode: 200,
              chunks: [utf8.encode('{"products":[{"product_name":"Test"}]}')],
            );
          });
          return fake;
        },
      );

      final result = await client.getJson(
        Uri.parse('https://example.invalid/search'),
      );

      expect(result, isA<Map<String, dynamic>>());
      expect(fake.userAgent, 'AM-PM/$kAppVersion');
      expect(
        fake.lastHeaders?.values['user-agent'],
        ['AM-PM/$kAppVersion'],
      );
      expect(fake.closed, isTrue);
    });

    test('throws httpError on non-200 status without retrying', () async {
      var calls = 0;
      final client = DartHttpJsonClient(
        clientFactory: () => _FakeHttpClient((_, __) async {
          calls++;
          return _FakeHttpClientResponse(
            statusCode: 503,
            chunks: [utf8.encode('Service Unavailable')],
          );
        }),
      );

      await expectLater(
        () => client.getJson(Uri.parse('https://example.invalid/search')),
        throwsA(
          isA<NetworkException>()
              .having((e) => e.kind, 'kind', NetworkErrorKind.httpError)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
      expect(calls, 1);
    });

    test('throws timeout when request exceeds configured duration', () async {
      final client = DartHttpJsonClient(
        timeout: const Duration(milliseconds: 30),
        clientFactory: () => _FakeHttpClient((_, __) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return _FakeHttpClientResponse(statusCode: 200, chunks: []);
        }),
      );

      await expectLater(
        () => client.getJson(Uri.parse('https://example.invalid/slow')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.timeout,
          ),
        ),
      );
    });

    test('throws offline on SocketException', () async {
      final client = DartHttpJsonClient(
        clientFactory: () => _FakeHttpClient((_, __) async {
          throw const SocketException('Failed host lookup');
        }),
      );

      await expectLater(
        () => client.getJson(Uri.parse('https://example.invalid/offline')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.offline,
          ),
        ),
      );
    });

    test('throws malformedJson on invalid JSON body', () async {
      final client = DartHttpJsonClient(
        clientFactory: () => _FakeHttpClient((_, __) async {
          return _FakeHttpClientResponse(
            statusCode: 200,
            chunks: [utf8.encode('{not valid json')],
          );
        }),
      );

      await expectLater(
        () => client.getJson(Uri.parse('https://example.invalid/bad')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.malformedJson,
          ),
        ),
      );
    });

    test('throws responseTooLarge when contentLength or chunks exceed cap',
        () async {
      final headerCapClient = DartHttpJsonClient(
        maxResponseBytes: 16,
        clientFactory: () => _FakeHttpClient((_, __) async {
          return _FakeHttpClientResponse(
            statusCode: 200,
            contentLength: 32,
            chunks: [utf8.encode('{"a":"12345678901234567890"}')],
          );
        }),
      );

      await expectLater(
        () => headerCapClient
            .getJson(Uri.parse('https://example.invalid/big-header')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.responseTooLarge,
          ),
        ),
      );

      final streamedCapClient = DartHttpJsonClient(
        maxResponseBytes: 16,
        clientFactory: () => _FakeHttpClient((_, __) async {
          return _FakeHttpClientResponse(
            statusCode: 200,
            contentLength: -1,
            chunks: [
              utf8.encode('{"a":"12345678'),
              utf8.encode('901234567890"}'),
            ],
          );
        }),
      );

      await expectLater(
        () => streamedCapClient
            .getJson(Uri.parse('https://example.invalid/big-stream')),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.responseTooLarge,
          ),
        ),
      );
    });

    test('postJson sends JSON body, custom headers, and honors timeout override',
        () async {
      late _FakeHttpClient fake;
      final client = DartHttpJsonClient(
        clientFactory: () {
          fake = _FakeHttpClient((uri, headers) async {
            return _FakeHttpClientResponse(
              statusCode: 200,
              chunks: [utf8.encode('{"ok":true}')],
            );
          });
          return fake;
        },
      );

      final result = await client.postJson(
        Uri.parse('https://example.invalid/v1beta/models/test:generateContent'),
        body: const {'hello': 'world'},
        headers: const {'x-goog-api-key': 'secret-header-value'},
        timeout: const Duration(seconds: 30),
      );

      expect(result, {'ok': true});
      expect(fake.lastMethod, 'POST');
      expect(fake.connectionTimeout, const Duration(seconds: 30));
      expect(
        fake.lastHeaders?.values['x-goog-api-key'],
        ['secret-header-value'],
      );
      expect(
        utf8.decode(fake.lastWrittenBytes),
        '{"hello":"world"}',
      );
      expect(fake.closed, isTrue);
    });

    test('postJson rejects cleartext HTTP URLs without opening a connection',
        () async {
      var factoryCalled = false;
      final client = DartHttpJsonClient(
        clientFactory: () {
          factoryCalled = true;
          return _FakeHttpClient((_, __) async {
            throw StateError('should not be called');
          });
        },
      );

      await expectLater(
        () => client.postJson(
          Uri.parse('http://example.invalid/post'),
          body: const {'a': 1},
        ),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.kind,
            'kind',
            NetworkErrorKind.insecureUrl,
          ),
        ),
      );
      expect(factoryCalled, isFalse);
    });
  });
}
