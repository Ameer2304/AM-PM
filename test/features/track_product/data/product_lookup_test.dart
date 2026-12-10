import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/track_product/data/product_lookup_repository.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/product_lookup.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';

class _FakeHttpJsonClient implements HttpJsonClient {
  final Future<Object?> Function(Uri uri) handler;
  final List<Uri> requestedUris = [];

  _FakeHttpJsonClient(this.handler);

  @override
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    requestedUris.add(uri);
    return handler(uri);
  }

  @override
  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  }) =>
      throw UnimplementedError();
}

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

void main() {
  group('OpenBeautyFactsLookupProvider (fake HTTP client)', () {
    test('parses valid response, prefers EN ingredients, ignores unknown fields',
        () async {
      final fake = _FakeHttpJsonClient((uri) async {
        expect(uri.scheme, 'https');
        expect(uri.host, 'world.openbeautyfacts.org');
        expect(uri.queryParameters['search_terms'], 'cerave cleanser');
        return <String, dynamic>{
          'count': 2,
          'products': [
            {
              'product_name': 'Blemish Control Cleanser',
              'brands': 'CeraVe',
              'ingredients_text_en':
                  'Aqua, Niacinamide, Salicylic Acid, Ceramide NP',
              'ingredients_text': 'ignored fallback',
              'url': 'https://evil.example/click',
              'extra_nested': {'ignored': true},
            },
            {
              'product_name': 'CeraVe Hydrating Cleanser',
              'brands': 'CeraVe',
              'ingredients_text': 'Aqua, Glycerin, Ceramide AP',
            },
          ],
        };
      });

      final provider = OpenBeautyFactsLookupProvider(fake);
      final response = await provider.search('cerave cleanser');

      expect(response.sourceName, 'Open Beauty Facts');
      expect(response.results, hasLength(2));
      expect(response.results[0].brand, 'CeraVe');
      expect(response.results[0].name, 'Blemish Control Cleanser');
      expect(response.results[0].displayName, 'CeraVe Blemish Control Cleanser');
      expect(response.results[0].ingredientCount, 4);
      expect(
        response.results[0].ingredientsText,
        'Aqua, Niacinamide, Salicylic Acid, Ceramide NP',
      );
      // Avoids duplicating leading brand prefix.
      expect(response.results[1].displayName, 'CeraVe Hydrating Cleanser');
      expect(response.results[1].ingredientCount, 3);
    });

    test('handles empty results and blank queries without calling network',
        () async {
      final fake = _FakeHttpJsonClient((_) async => {'products': <dynamic>[]});
      final provider = OpenBeautyFactsLookupProvider(fake);

      final blank = await provider.search('   ');
      expect(blank.results, isEmpty);
      expect(fake.requestedUris, isEmpty);

      final empty = await provider.search('nonexistent');
      expect(empty.results, isEmpty);
      expect(fake.requestedUris, hasLength(1));
    });

    test('maps offline, timeout, non-200, malformed JSON, and oversized errors',
        () async {
      final cases = <(NetworkException, ProductLookupErrorKind, String)>[
        (
          const NetworkException(NetworkErrorKind.offline, 'no internet'),
          ProductLookupErrorKind.offline,
          'No connection. You can still add the product by hand.',
        ),
        (
          const NetworkException(NetworkErrorKind.timeout, 'timed out'),
          ProductLookupErrorKind.timeout,
          'Lookup timed out. You can still add the product by hand.',
        ),
        (
          const NetworkException(
            NetworkErrorKind.httpError,
            'HTTP 500',
            statusCode: 500,
          ),
          ProductLookupErrorKind.serverError,
          'Could not load results right now. You can still add the product by hand.',
        ),
        (
          const NetworkException(NetworkErrorKind.malformedJson, 'bad json'),
          ProductLookupErrorKind.serverError,
          'Could not load results right now. You can still add the product by hand.',
        ),
        (
          const NetworkException(NetworkErrorKind.responseTooLarge, 'too big'),
          ProductLookupErrorKind.serverError,
          'Could not load results right now. You can still add the product by hand.',
        ),
      ];

      for (final (netError, expectedKind, expectedMessage) in cases) {
        final provider = OpenBeautyFactsLookupProvider(
          _FakeHttpJsonClient((_) async => throw netError),
        );
        await expectLater(
          () => provider.search('cosrx'),
          throwsA(
            isA<ProductLookupException>()
                .having((e) => e.kind, 'kind', expectedKind)
                .having((e) => e.userMessage, 'userMessage', expectedMessage),
          ),
        );
      }

      // Unexpected JSON root type is treated as malformed server error.
      final wrongRoot = OpenBeautyFactsLookupProvider(
        _FakeHttpJsonClient((_) async => ['not', 'a', 'map']),
      );
      await expectLater(
        () => wrongRoot.search('cosrx'),
        throwsA(
          isA<ProductLookupException>().having(
            (e) => e.kind,
            'kind',
            ProductLookupErrorKind.serverError,
          ),
        ),
      );
    });

    test('sanitizes hostile strings, clamps lengths, and skips empty names',
        () async {
      final longName = 'A' * 300;
      final longBrand = 'B' * 200;
      final longIng = List.filled(600, 'Niacinamide').join(', ');

      final provider = OpenBeautyFactsLookupProvider(
        _FakeHttpJsonClient((_) async => {
              'products': [
                // Non-map & empty-name items must be skipped safely.
                'not-a-map',
                {'product_name': '   \x00\x07\u202E  ', 'brands': 'Ghost'},
                {'product_name': 12345, 'brands': ['bad']},
                {
                  'product_name': '\u202EClean\x00\n\tSerum\x7F $longName',
                  'brands': '\x1B[31m$longBrand',
                  'ingredients_text_en': 'Aqua,\x00\u202E $longIng',
                },
              ],
            }),
      );

      final response = await provider.search('serum');
      expect(response.results, hasLength(1));
      final item = response.results.single;
      expect(item.name.length, lessThanOrEqualTo(OnlineProductResult.maxNameLength));
      expect(item.brand.length, lessThanOrEqualTo(OnlineProductResult.maxBrandLength));
      expect(
        item.ingredientsText.length,
        lessThanOrEqualTo(OnlineProductResult.maxIngredientsLength),
      );
      expect(item.name.contains('\x00'), isFalse);
      expect(item.name.contains('\u202E'), isFalse);
      expect(item.name.contains('\x7F'), isFalse);
      expect(item.brand.contains('\x1B'), isFalse);
      expect(item.ingredientsText.contains('\x00'), isFalse);
      expect(item.ingredientsText.contains('\u202E'), isFalse);
    });

    test('caps results at 20 even when API returns more', () async {
      final provider = OpenBeautyFactsLookupProvider(
        _FakeHttpJsonClient((_) async => {
              'products': [
                for (var i = 0; i < 35; i++)
                  {
                    'product_name': 'Product $i',
                    'brands': 'Brand $i',
                    'ingredients_text': 'Aqua, Glycerin',
                  },
              ],
            }),
      );

      final response = await provider.search('product');
      expect(response.results, hasLength(20));
      expect(response.results.first.name, 'Product 0');
      expect(response.results.last.name, 'Product 19');
    });
  });

  group('AddProductBottomSheet online lookup flow', () {
    Widget buildSheet({
      required _FakeKeyValueStore store,
      required HttpJsonClient fakeClient,
    }) {
      return ProviderScope(
        overrides: [
          sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
          httpJsonClientProvider.overrideWithValue(fakeClient),
        ],
        child: MaterialApp(
          theme: AmPmTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: AddProductBottomSheet(),
            ),
          ),
        ),
      );
    }

    testWidgets('hides Find online button when Online features is OFF',
        (tester) async {
      final store = _FakeKeyValueStore()
        ..data[onlineFeaturesStorageKey] = false;
      final fakeClient = _FakeHttpJsonClient((_) async => {'products': []});

      await tester.pumpWidget(buildSheet(store: store, fakeClient: fakeClient));
      await tester.pumpAndSettle();

      expect(find.text('Find online'), findsNothing);
      expect(fakeClient.requestedUris, isEmpty);
    });

    testWidgets('shows friendly offline message and lets user add by hand',
        (tester) async {
      final store = _FakeKeyValueStore();
      final fakeClient = _FakeHttpJsonClient(
        (_) async => throw const NetworkException(
          NetworkErrorKind.offline,
          'offline',
        ),
      );

      await tester.pumpWidget(buildSheet(store: store, fakeClient: fakeClient));
      await tester.pumpAndSettle();

      expect(find.text('Find online'), findsOneWidget);
      await tester.tap(find.text('Find online'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. CeraVe cleanser, COSRX'),
        'cerave',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      expect(
        find.text('No connection. You can still add the product by hand.'),
        findsOneWidget,
      );
      expect(find.text('Source: Open Beauty Facts'), findsOneWidget);
    });

    testWidgets(
        'prefill uses INCI active detection, does not auto-save, and saves via normal path',
        (tester) async {
      final store = _FakeKeyValueStore();
      final fakeClient = _FakeHttpJsonClient((_) async => {
            'products': [
              {
                'product_name': 'Blemish Control Cleanser',
                'brands': 'CeraVe',
                'ingredients_text_en':
                    'Aqua, Niacinamide, Salicylic Acid, Ceramide NP',
              },
            ],
          });

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionManagerProvider
                .overrideWithValue(SessionManager(store: store)),
            httpJsonClientProvider.overrideWithValue(fakeClient),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: AmPmTheme.lightTheme,
                home: const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(16),
                    child: AddProductBottomSheet(),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Find online sheet & search.
      await tester.tap(find.text('Find online'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. CeraVe cleanser, COSRX'),
        'cerave blemish',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      expect(find.text('CeraVe'), findsOneWidget);
      expect(find.text('Blemish Control Cleanser'), findsOneWidget);
      expect(find.text('4 ingredients'), findsOneWidget);

      // Tap the match to prefill.
      await tester.tap(find.text('Blemish Control Cleanser'));
      await tester.pumpAndSettle();

      // Prefilled name and INCI-detected actives (Niacinamide + BHA), NOT saved yet.
      expect(find.text('CeraVe Blemish Control Cleanser'), findsOneWidget);
      expect(
        find.textContaining('Prefilled from Open Beauty Facts (2 actives detected)'),
        findsOneWidget,
      );
      expect(container.read(skinCareProductProvider), isEmpty);

      // User reviews and taps Save -> goes through normal add path.
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final savedProducts = container.read(skinCareProductProvider);
      expect(savedProducts, hasLength(1));
      expect(savedProducts.single.name, 'CeraVe Blemish Control Cleanser');
      expect(
        savedProducts.single.actives,
        containsAll(<ActiveIngredient>{
          ActiveIngredient.niacinamide,
          ActiveIngredient.bha,
        }),
      );
      // Type and use time remained user's defaults (Serum / Both), not overridden.
      expect(savedProducts.single.type, ProductType.serum);
      expect(savedProducts.single.useTime, UseTime.both);
    });
  });
}
