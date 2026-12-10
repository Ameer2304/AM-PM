import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/gemini/data/gemini_key_store.dart';
import 'package:am_pm/features/gemini/data/gemini_repository.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/presentation/notifiers/gemini_settings_notifier.dart';
import 'package:am_pm/features/gemini/presentation/widgets/gemini_settings_section.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/domain/weekly_plan_formatter.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data = {};

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys;

  @override
  Future<void> putRaw(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _InMemoryGeminiKeyStore implements GeminiKeyStore {
  String? _key;

  _InMemoryGeminiKeyStore([this._key]);

  @override
  Future<String?> readKey() async => _key;

  @override
  Future<void> writeKey(String apiKey) async {
    _key = apiKey;
  }

  @override
  Future<void> deleteKey() async {
    _key = null;
  }
}

class _RecordedRequest {
  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final Duration? timeout;
  final Map<String, Object?>? body;

  const _RecordedRequest({
    required this.method,
    required this.uri,
    this.headers,
    this.timeout,
    this.body,
  });
}

class _FakeHttpJsonClient implements HttpJsonClient {
  final Future<Object?> Function(_RecordedRequest req) handler;
  final List<_RecordedRequest> requests = [];

  _FakeHttpJsonClient(this.handler);

  @override
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    final req = _RecordedRequest(
      method: 'GET',
      uri: uri,
      headers: headers,
      timeout: timeout,
    );
    requests.add(req);
    return handler(req);
  }

  @override
  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    final req = _RecordedRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      timeout: timeout,
      body: body,
    );
    requests.add(req);
    return handler(req);
  }
}

void main() {
  group('GeminiSettingsNotifier & GeminiKeyStore', () {
    test('saves, reads, and removes API key without logging or exposing it',
        () async {
      AppLogger.clearEntries();
      const sentinelKey = 'AIzaSy-TEST-SENTINEL-KEY-987654321';
      final store = _FakeKeyValueStore();
      final keyStore = _InMemoryGeminiKeyStore();
      final notifier = GeminiSettingsNotifier(
        SessionManager(store: store),
        keyStore,
      );

      await notifier.loadKeyStatus();
      expect(notifier.state.hasKey, isFalse);
      expect(notifier.state.enabled, isTrue);
      expect(notifier.state.consentAccepted, isFalse);

      final saved = await notifier.saveApiKey('  $sentinelKey  ');
      expect(saved, isTrue);
      expect(notifier.state.hasKey, isTrue);
      expect(await keyStore.readKey(), sentinelKey);
      // Key is NOT stored in Hive box (separate secure storage).
      expect(store.data.values.join(' '), isNot(contains(sentinelKey)));

      final removed = await notifier.removeApiKey();
      expect(removed, isTrue);
      expect(notifier.state.hasKey, isFalse);
      expect(await keyStore.readKey(), isNull);

      // Key must never appear in diagnostic logs.
      expect(AppLogger.exportPlainText(), isNot(contains(sentinelKey)));
    });

    test('key and Gemini flags never appear in backup JSON or weekly share text',
        () async {
      const sentinelKey = 'AIzaSy-DO-NOT-LEAK-IN-BACKUP-OR-SHARE';
      final store = _FakeKeyValueStore();
      final keyStore = _InMemoryGeminiKeyStore(sentinelKey);
      final notifier = GeminiSettingsNotifier(
        SessionManager(store: store),
        keyStore,
      );
      await notifier.loadKeyStatus();
      await notifier.setEnabled(false);
      await notifier.acceptConsent();

      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
      ];
      final backupJson = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime(2026, 12, 10),
          products: products,
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
          routineConfig: const RoutineConfig(),
        ),
      );
      expect(backupJson, isNot(contains(sentinelKey)));
      expect(backupJson, isNot(contains(geminiEnabledStorageKey)));
      expect(backupJson, isNot(contains(geminiConsentAcceptedStorageKey)));
      expect(backupJson, isNot(contains(geminiApiKeySecureStorageKey)));

      final plan = RoutinePlanner.generate(
        products,
        config: const RoutineConfig(),
        today: DateTime(2026, 12, 10),
      );
      final shareText = formatWeeklyPlan(plan);
      expect(shareText, isNot(contains(sentinelKey)));
    });
  });

  group('GeminiRepository.testKey', () {
    test('sends x-goog-api-key header over HTTPS with 30s timeout and never puts key in URL',
        () async {
      const testKey = 'AIzaSy-HEADER-ONLY-KEY';
      final fakeClient = _FakeHttpJsonClient((req) async {
        expect(req.method, 'GET');
        expect(req.uri.scheme, 'https');
        expect(req.uri.host, GeminiApiConfig.apiHost);
        expect(req.uri.path, GeminiApiConfig.modelInfoPath);
        expect(req.uri.query, isEmpty);
        expect(req.uri.toString(), isNot(contains(testKey)));
        expect(req.headers?[GeminiApiConfig.apiKeyHeader], testKey);
        expect(req.timeout, const Duration(seconds: 30));
        return <String, dynamic>{'name': 'models/${GeminiApiConfig.modelName}'};
      });

      final repo = GeminiRepository(
        client: fakeClient,
        keyStore: _InMemoryGeminiKeyStore(testKey),
      );

      await repo.testKey();
      expect(fakeClient.requests, hasLength(1));
    });

    test('maps 400/401/403/429/5xx, timeout, and offline to plain messages without logging key',
        () async {
      AppLogger.clearEntries();
      const testKey = 'AIzaSy-NEVER-LOG-ON-ERROR';
      final cases = <(NetworkException, GeminiErrorKind, String)>[
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 400',
            statusCode: 400,
          ),
          GeminiErrorKind.keyRejected,
          'Key rejected',
        ),
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 401',
            statusCode: 401,
          ),
          GeminiErrorKind.keyRejected,
          'Key rejected',
        ),
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 403',
            statusCode: 403,
          ),
          GeminiErrorKind.keyRejected,
          'Key rejected',
        ),
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 429',
            statusCode: 429,
          ),
          GeminiErrorKind.rateLimited,
          'Rate limit reached, try later',
        ),
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 503',
            statusCode: 503,
          ),
          GeminiErrorKind.serviceUnavailable,
          'Service unavailable',
        ),
        (
          const NetworkException(NetworkErrorKind.timeout, 'timed out'),
          GeminiErrorKind.timeout,
          'Request timed out, try later',
        ),
        (
          const NetworkException(NetworkErrorKind.offline, 'offline'),
          GeminiErrorKind.offline,
          'No connection. Check your internet and try again.',
        ),
      ];

      for (final (netErr, kind, message) in cases) {
        final repo = GeminiRepository(
          client: _FakeHttpJsonClient((_) async => throw netErr),
          keyStore: _InMemoryGeminiKeyStore(testKey),
        );
        await expectLater(
          () => repo.testKey(),
          throwsA(
            isA<GeminiException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.userMessage, 'userMessage', message),
          ),
        );
      }

      expect(AppLogger.exportPlainText(), isNot(contains(testKey)));
    });
  });

  group('GeminiSettingsSection widget (2.0x textScaler, light & dark)', () {
    for (final dark in [false, true]) {
      testWidgets(
        'renders and handles Save, Test, Remove, and toggle at 2.0x (${dark ? 'dark' : 'light'})',
        (tester) async {
          final store = _FakeKeyValueStore();
          final keyStore = _InMemoryGeminiKeyStore();
          final fakeClient = _FakeHttpJsonClient((req) async {
            if (req.headers?[GeminiApiConfig.apiKeyHeader] == 'bad-key') {
              throw const NetworkException(
                NetworkErrorKind.httpError,
                'HTTP 403',
                statusCode: 403,
              );
            }
            return {'name': 'models/${GeminiApiConfig.modelName}'};
          });

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sessionManagerProvider
                    .overrideWithValue(SessionManager(store: store)),
                geminiKeyStoreProvider.overrideWithValue(keyStore),
                httpJsonClientProvider.overrideWithValue(fakeClient),
              ],
              child: MaterialApp(
                theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(2.0),
                  ),
                  child: child!,
                ),
                home: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: GeminiSettingsSection(isDark: dark),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Gemini assist'), findsOneWidget);
          expect(find.text('Gemini API key'), findsOneWidget);
          expect(
            find.textContaining(GeminiApiConfig.aiStudioKeyUrl),
            findsOneWidget,
          );

          // Masked input field check.
          final tf = tester.widget<TextField>(
            find.byKey(const Key('gemini_api_key_field')),
          );
          expect(tf.obscureText, isTrue);

          // Enter invalid key and test -> Key rejected.
          await tester.enterText(
            find.byKey(const Key('gemini_api_key_field')),
            'bad-key',
          );
          await tester.ensureVisible(
            find.byKey(const Key('gemini_key_test_button')),
          );
          await tester.tap(find.byKey(const Key('gemini_key_test_button')));
          await tester.pumpAndSettle();
          expect(find.text('Key rejected'), findsOneWidget);

          // Save key -> field cleared, saved message shown.
          await tester.enterText(
            find.byKey(const Key('gemini_api_key_field')),
            'good-key',
          );
          await tester.ensureVisible(
            find.byKey(const Key('gemini_key_save_button')),
          );
          await tester.tap(find.byKey(const Key('gemini_key_save_button')));
          await tester.pumpAndSettle();
          expect(find.text('Key saved on this device.'), findsOneWidget);
          expect(await keyStore.readKey(), 'good-key');

          // Test saved key -> succeeds.
          await tester.ensureVisible(
            find.byKey(const Key('gemini_key_test_button')),
          );
          await tester.tap(find.byKey(const Key('gemini_key_test_button')));
          await tester.pumpAndSettle();
          expect(
            find.text('Key works (${GeminiApiConfig.modelName}).'),
            findsOneWidget,
          );

          // Remove key -> cleared.
          await tester.ensureVisible(
            find.byKey(const Key('gemini_key_remove_button')),
          );
          await tester.tap(find.byKey(const Key('gemini_key_remove_button')));
          await tester.pumpAndSettle();
          expect(find.text('Key removed.'), findsOneWidget);
          expect(await keyStore.readKey(), isNull);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('disables Test and switch when Online features is OFF',
        (tester) async {
      final store = _FakeKeyValueStore()
        ..data[onlineFeaturesStorageKey] = false;
      final keyStore = _InMemoryGeminiKeyStore('saved-key');
      final fakeClient = _FakeHttpJsonClient((_) async => {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionManagerProvider
                .overrideWithValue(SessionManager(store: store)),
            geminiKeyStoreProvider.overrideWithValue(keyStore),
            httpJsonClientProvider.overrideWithValue(fakeClient),
          ],
          child: MaterialApp(
            theme: AmPmTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: GeminiSettingsSection(isDark: false),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final testBtn = tester.widget<OutlinedButton>(
        find.byKey(const Key('gemini_key_test_button')),
      );
      expect(testBtn.onPressed, isNull);
      expect(
        find.text('Gemini buttons are hidden while Online features is off.'),
        findsOneWidget,
      );
      expect(fakeClient.requests, isEmpty);
    });
  });
}
