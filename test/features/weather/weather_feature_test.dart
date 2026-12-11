import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/weather/data/weather_repository.dart';
import 'package:am_pm/features/weather/domain/weather_models.dart';
import 'package:am_pm/features/weather/presentation/notifiers/weather_notifier.dart';
import 'package:am_pm/features/weather/presentation/widgets/today_weather_card.dart';
import 'package:am_pm/features/weather/presentation/widgets/weather_settings_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool failWrites = false;

  _FakeKeyValueStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (failWrites) throw Exception('disk full');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _FakeHttpJsonClient implements HttpJsonClient {
  Object? nextResponse;
  NetworkException? nextError;
  final List<Uri> requestedUris = [];

  @override
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    requestedUris.add(uri);
    if (nextError != null) throw nextError!;
    return nextResponse;
  }

  @override
  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    throw UnimplementedError();
  }
}

DayRoutine _sampleDay({bool withSpf = true, bool withRetinol = false}) {
  final cleanser = SkinCareProduct(
    id: 1,
    name: 'Gentle Cleanser',
    type: ProductType.cleanser,
    useTime: UseTime.both,
  );
  final spf = SkinCareProduct(
    id: 2,
    name: 'Daily SPF',
    type: ProductType.sunscreen,
    useTime: UseTime.am,
  );
  final retinol = SkinCareProduct(
    id: 3,
    name: 'Night Retinol',
    type: ProductType.treatment,
    useTime: UseTime.pm,
    actives: {ActiveIngredient.retinol},
  );
  return DayRoutine(
    pmLabel: withRetinol ? 'Retinol night' : 'Rest night',
    am: [
      RoutineStep(product: cleanser, type: cleanser.type),
      if (withSpf) RoutineStep(product: spf, type: spf.type),
    ],
    pm: [
      RoutineStep(product: cleanser, type: cleanser.type),
      if (withRetinol) RoutineStep(product: retinol, type: retinol.type),
    ],
  );
}

Widget _wrapWidget(
  Widget child, {
  required _FakeKeyValueStore store,
  required WeatherRepository repo,
  bool dark = false,
  double textScale = 2.0,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
      weatherRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
    ),
  );
}

void main() {
  group('WeatherLocation & WeatherSnapshot', () {
    test('sanitizes control/bidi chars and rounds coordinates to 2 decimals', () {
      final loc = WeatherLocation.fromUntrusted(
        rawName: 'Kuala\u202E\nLumpur\x00',
        rawAdmin: 'Kuala Lumpur',
        rawCountry: 'Malaysia',
        rawLat: 3.139003,
        rawLon: 101.686855,
      );
      expect(loc, isNotNull);
      expect(loc!.cityName, 'Kuala Lumpur');
      expect(loc.regionLabel, 'Malaysia');
      expect(loc.latitude, 3.14);
      expect(loc.longitude, 101.69);

      final roundTrip = WeatherLocation.fromJson(loc.toJson());
      expect(roundTrip, loc);
    });

    test('rejects invalid coordinates and empty names', () {
      expect(
        WeatherLocation.fromUntrusted(
          rawName: '',
          rawLat: 3.14,
          rawLon: 101.69,
        ),
        isNull,
      );
      expect(
        WeatherLocation.fromUntrusted(
          rawName: 'Nowhere',
          rawLat: 95.0,
          rawLon: 10.0,
        ),
        isNull,
      );
      expect(
        WeatherLocation.fromUntrusted(
          rawName: 'Nowhere',
          rawLat: 10.0,
          rawLon: double.nan,
        ),
        isNull,
      );
    });

    test('WeatherSnapshot round-trips and rejects out-of-range values', () {
      final snap = WeatherSnapshot(
        locationName: 'Kuala Lumpur, Malaysia',
        uvIndexMax: 9.4,
        humidityPercent: 81,
        fetchedAt: DateTime(2026, 12, 12, 9, 30),
      );
      final parsed = WeatherSnapshot.fromJson(snap.toJson());
      expect(parsed.locationName, snap.locationName);
      expect(parsed.uvIndexMax, 9.4);
      expect(parsed.humidityPercent, 81);

      expect(
        () => WeatherSnapshot.fromJson({
          'locationName': 'KL',
          'uvIndexMax': 40,
          'humidityPercent': 50,
          'fetchedAt': '2026-12-12T01:00:00Z',
        }),
        throwsFormatException,
      );
    });
  });

  group('WeatherGuidanceBuilder', () {
    test('highlights very high UV + strong PM active and dry-air retinol buffer', () {
      final guidance = WeatherGuidanceBuilder.build(
        snapshot: WeatherSnapshot(
          locationName: 'Denver',
          uvIndexMax: 9.2,
          humidityPercent: 25,
          fetchedAt: DateTime(2026, 12, 12, 10),
        ),
        effectiveDay: _sampleDay(withSpf: true, withRetinol: true),
        config: const RoutineConfig(bufferRetinol: false),
        isIrritationActive: false,
      );
      expect(guidance.uvBand, 'Very high');
      expect(guidance.humidityBand, 'Dry air');
      expect(guidance.amTip, contains('strong actives scheduled tonight'));
      expect(guidance.pmTip, contains('buffering retinol'));
      expect(guidance.disclaimer, contains('not medical advice'));
    });

    test('calls out missing morning SPF on high UV and humid-air lighter layers', () {
      final guidance = WeatherGuidanceBuilder.build(
        snapshot: WeatherSnapshot(
          locationName: 'Kuala Lumpur',
          uvIndexMax: 7.0,
          humidityPercent: 84,
          fetchedAt: DateTime(2026, 12, 12, 10),
        ),
        effectiveDay: _sampleDay(withSpf: false, withRetinol: false),
        config: const RoutineConfig(),
        isIrritationActive: false,
      );
      expect(guidance.uvBand, 'High');
      expect(guidance.humidityBand, 'Humid');
      expect(guidance.amTip, contains('no sunscreen'));
      expect(guidance.pmTip, contains('lighter layers'));
    });

    test('returns low UV and omits PM tip in moderate humidity', () {
      final guidance = WeatherGuidanceBuilder.build(
        snapshot: WeatherSnapshot(
          locationName: 'London',
          uvIndexMax: 1.5,
          humidityPercent: 55,
          fetchedAt: DateTime(2026, 12, 12, 10),
        ),
        effectiveDay: _sampleDay(),
        config: const RoutineConfig(),
        isIrritationActive: false,
      );
      expect(guidance.uvBand, 'Low');
      expect(guidance.humidityBand, 'Moderate');
      expect(guidance.pmTip, isNull);
    });
  });

  group('OpenMeteoWeatherRepository', () {
    test('searches cities via HTTPS and caps at 5 sanitized entries', () async {
      final client = _FakeHttpJsonClient()
        ..nextResponse = {
          'results': List.generate(
            8,
            (i) => {
              'name': 'City $i',
              'admin1': 'State $i',
              'country': 'Country $i',
              'latitude': 3.1391 + i,
              'longitude': 101.6869,
            },
          ),
        };
      final repo = OpenMeteoWeatherRepository(client);
      final cities = await repo.searchCities('City');
      expect(cities.length, 5);
      expect(cities.first.latitude, 3.14);
      expect(client.requestedUris.single.scheme, 'https');
      expect(client.requestedUris.single.host, 'geocoding-api.open-meteo.com');
    });

    test('fetches forecast with rounded coordinates and maps offline error', () async {
      final client = _FakeHttpJsonClient()
        ..nextResponse = {
          'current': {'relative_humidity_2m': 78, 'uv_index': 5.0},
          'daily': {
            'uv_index_max': [8.6],
            'relative_humidity_2m_mean': [74],
          },
        };
      final repo = OpenMeteoWeatherRepository(client);
      const loc = WeatherLocation(
        cityName: 'Kuala Lumpur',
        regionLabel: 'Malaysia',
        latitude: 3.139003,
        longitude: 101.686855,
      );
      final snap = await repo.fetchWeather(loc, now: DateTime(2026, 12, 12, 8));
      expect(snap.uvIndexMax, 8.6);
      expect(snap.humidityPercent, 78);
      expect(client.requestedUris.single.queryParameters['latitude'], '3.14');
      expect(client.requestedUris.single.queryParameters['longitude'], '101.69');

      client.nextError = const NetworkException(NetworkErrorKind.offline, 'down');
      expect(
        () => repo.fetchWeather(loc),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.kind,
            'kind',
            WeatherErrorKind.offline,
          ),
        ),
      );
    });
  });

  group('WeatherNotifier', () {
    test('persists, preserves corrupt payload, and rolls back failed writes', () async {
      final corruptStore = _FakeKeyValueStore({weatherUvStorageKey: '{bad json'});
      final notifier = WeatherNotifier(SessionManager(store: corruptStore));
      expect(notifier.state.enabled, isFalse);
      expect(
        corruptStore.data.keys.any((k) => k.startsWith('am_pm_corrupt_weather_uv_')),
        isTrue,
      );

      const kl = WeatherLocation(
        cityName: 'Kuala Lumpur',
        regionLabel: 'Malaysia',
        latitude: 3.14,
        longitude: 101.69,
      );
      expect(await notifier.setLocation(kl), isTrue);
      expect(notifier.state.enabled, isTrue);
      expect(notifier.state.location, kl);

      corruptStore.failWrites = true;
      expect(await notifier.setEnabled(false), isFalse);
      expect(notifier.state.enabled, isTrue);
    });
  });

  group('Weather widgets at 2.0x text scaling', () {
    testWidgets('WeatherSettingsSection searches, selects city, refreshes, and hides when Online OFF', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _FakeKeyValueStore();
      final client = _FakeHttpJsonClient()
        ..nextResponse = {
          'results': [
            {
              'name': 'Kuala Lumpur',
              'country': 'Malaysia',
              'latitude': 3.14,
              'longitude': 101.69,
            },
          ],
        };
      final repo = OpenMeteoWeatherRepository(client);

      await tester.pumpWidget(
        _wrapWidget(
          const WeatherSettingsSection(isDark: false),
          store: store,
          repo: repo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Kuala Lumpur');
      await tester.tap(find.text('Find city'));
      await tester.pumpAndSettle();
      expect(find.text('Kuala Lumpur, Malaysia'), findsOneWidget);

      await tester.tap(find.text('Kuala Lumpur, Malaysia'));
      await tester.pumpAndSettle();
      expect(find.text('City: Kuala Lumpur, Malaysia'), findsOneWidget);

      client.nextResponse = {
        'current': {'relative_humidity_2m': 80},
        'daily': {
          'uv_index_max': [9.0],
        },
      };
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(find.textContaining('UV 9.0'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Online features OFF hides controls.
      store.data[onlineFeaturesStorageKey] = false;
      await tester.pumpWidget(
        _wrapWidget(
          const WeatherSettingsSection(isDark: true),
          store: store,
          repo: repo,
          dark: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Find city'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TodayWeatherCard fetches on tap and renders guidance at 2.0x dark mode', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _FakeKeyValueStore();
      final sm = SessionManager(store: store);
      final notifier = WeatherNotifier(sm);
      await notifier.setLocation(
        const WeatherLocation(
          cityName: 'Kuala Lumpur',
          regionLabel: 'Malaysia',
          latitude: 3.14,
          longitude: 101.69,
        ),
      );

      final client = _FakeHttpJsonClient()
        ..nextResponse = {
          'current': {'relative_humidity_2m': 82},
          'daily': {
            'uv_index_max': [8.5],
          },
        };
      final repo = OpenMeteoWeatherRepository(client);

      await tester.pumpWidget(
        _wrapWidget(
          TodayWeatherCard(
            effectiveDay: _sampleDay(withSpf: true, withRetinol: true),
            config: const RoutineConfig(),
            isIrritationActive: false,
            isDark: true,
          ),
          store: store,
          repo: repo,
          dark: true,
        ),
      );
      await tester.pumpAndSettle();

      // Zero automatic network calls before user taps.
      expect(client.requestedUris, isEmpty);
      expect(find.text('Check weather & UV'), findsOneWidget);

      await tester.tap(find.text('Check weather & UV'));
      await tester.pumpAndSettle();
      expect(client.requestedUris.length, 1);
      expect(find.textContaining('UV 8.5 (Very high)'), findsOneWidget);
      expect(find.textContaining('Humidity 82% (Humid)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
