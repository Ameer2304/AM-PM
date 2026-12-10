import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/features/track_product/domain/product_lookup.dart';

/// Shared Riverpod provider for optional online product lookup (`AMPM-019`).
final productLookupProvider = Provider<ProductLookupProvider>(
  (ref) => OpenBeautyFactsLookupProvider(ref.read(httpJsonClientProvider)),
);

/// Online product lookup backed by the Open Beauty Facts public HTTPS search API.
///
/// Only the sanitized search query text (plus standard HTTP headers) is sent,
/// only when the user explicitly taps Search. Unknown fields are ignored, raw
/// payloads are discarded immediately, and at most 20 sanitized items are kept.
class OpenBeautyFactsLookupProvider implements ProductLookupProvider {
  static const String kSourceName = 'Open Beauty Facts';
  static const String kSourceLicense = 'Open Database License (ODbL) v1.0';
  static const String kSourceHost = 'world.openbeautyfacts.org';

  static const String offlineErrorMessage =
      'No connection. You can still add the product by hand.';
  static const String timeoutErrorMessage =
      'Lookup timed out. You can still add the product by hand.';
  static const String serverErrorMessage =
      'Could not load results right now. You can still add the product by hand.';

  final HttpJsonClient _client;

  const OpenBeautyFactsLookupProvider(this._client);

  @override
  String get sourceName => kSourceName;

  @override
  String get sourceLicense => kSourceLicense;

  /// Builds the exact Open Beauty Facts HTTPS search URI for [query].
  static Uri buildSearchUri(String query) {
    return Uri.https(
      kSourceHost,
      '/cgi/search.pl',
      <String, String>{
        'search_terms': query,
        'search_simple': '1',
        'action': 'process',
        'json': '1',
        'page_size': '${OnlineProductResult.maxResults}',
        'fields': 'product_name,brands,ingredients_text,ingredients_text_en',
      },
    );
  }

  @override
  Future<ProductLookupResponse> search(String query) async {
    final cleanQuery = OnlineProductResult.sanitizeQuery(query);
    if (cleanQuery.isEmpty) {
      return const ProductLookupResponse(
        results: <OnlineProductResult>[],
        sourceName: kSourceName,
      );
    }

    final Object? decoded;
    try {
      decoded = await _client.getJson(buildSearchUri(cleanQuery));
    } on NetworkException catch (e) {
      switch (e.kind) {
        case NetworkErrorKind.offline:
          throw const ProductLookupException(
            ProductLookupErrorKind.offline,
            offlineErrorMessage,
          );
        case NetworkErrorKind.timeout:
          throw const ProductLookupException(
            ProductLookupErrorKind.timeout,
            timeoutErrorMessage,
          );
        case NetworkErrorKind.httpError:
        case NetworkErrorKind.malformedJson:
        case NetworkErrorKind.responseTooLarge:
        case NetworkErrorKind.insecureUrl:
          throw const ProductLookupException(
            ProductLookupErrorKind.serverError,
            serverErrorMessage,
          );
      }
    }

    if (decoded is! Map) {
      throw const ProductLookupException(
        ProductLookupErrorKind.serverError,
        serverErrorMessage,
      );
    }

    final rawProducts = decoded['products'];
    if (rawProducts == null) {
      return const ProductLookupResponse(
        results: <OnlineProductResult>[],
        sourceName: kSourceName,
      );
    }
    if (rawProducts is! List) {
      throw const ProductLookupException(
        ProductLookupErrorKind.serverError,
        serverErrorMessage,
      );
    }

    final results = <OnlineProductResult>[];
    for (final entry in rawProducts) {
      if (results.length >= OnlineProductResult.maxResults) break;
      if (entry is! Map) continue;

      final rawIngEn = entry['ingredients_text_en'];
      final rawIngFallback = entry['ingredients_text'];
      final chosenIng =
          rawIngEn is String && rawIngEn.trim().isNotEmpty
              ? rawIngEn
              : rawIngFallback;

      final parsed = OnlineProductResult.fromUntrusted(
        rawName: entry['product_name'],
        rawBrand: entry['brands'],
        rawIngredients: chosenIng,
        sourceName: kSourceName,
      );
      if (parsed != null) {
        results.add(parsed);
      }
    }

    return ProductLookupResponse(
      results: List<OnlineProductResult>.unmodifiable(results),
      sourceName: kSourceName,
    );
  }
}
