import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/features/weather/domain/weather_models.dart';

/// Shared provider for optional Open-Meteo weather & UV lookup (`AMPM-021`).
final weatherRepositoryProvider = Provider<WeatherRepository>(
  (ref) => OpenMeteoWeatherRepository(ref.read(httpJsonClientProvider)),
);

enum WeatherErrorKind {
  offline,
  timeout,
  serverError,
}

class WeatherException implements Exception {
  final WeatherErrorKind kind;
  final String userMessage;

  const WeatherException(this.kind, this.userMessage);

  @override
  String toString() => 'WeatherException($kind: $userMessage)';
}

/// Minimal interface for city lookup and UV/humidity forecast fetching.
abstract class WeatherRepository {
  Future<List<WeatherLocation>> searchCities(String query);
  Future<WeatherSnapshot> fetchWeather(
    WeatherLocation location, {
    DateTime? now,
  });
}

/// Open-Meteo HTTPS implementation (CC BY 4.0, free, no API key, no GPS).
///
/// Only the user's typed city name (for geocoding) or rounded area coordinates
/// (~1.1 km) are sent, and only when the user explicitly taps Find city or
/// Refresh. Nothing runs automatically on launch or in the background.
class OpenMeteoWeatherRepository implements WeatherRepository {
  static const String kSourceName = 'Open-Meteo';
  static const String kSourceLicense = 'CC BY 4.0';
  static const String kGeocodingHost = 'geocoding-api.open-meteo.com';
  static const String kForecastHost = 'api.open-meteo.com';
  static const int maxCityResults = 5;

  static const String offlineErrorMessage =
      'No connection. Check your internet and try again.';
  static const String timeoutErrorMessage =
      'Weather request timed out. Try again later.';
  static const String serverErrorMessage =
      'Could not load weather right now. Try again later.';

  final HttpJsonClient _client;

  const OpenMeteoWeatherRepository(this._client);

  static Uri buildCitySearchUri(String query) {
    return Uri.https(
      kGeocodingHost,
      '/v1/search',
      <String, String>{
        'name': query,
        'count': '$maxCityResults',
        'language': 'en',
        'format': 'json',
      },
    );
  }

  static Uri buildForecastUri(WeatherLocation location) {
    final lat = roundWeatherCoord(location.latitude).toStringAsFixed(2);
    final lon = roundWeatherCoord(location.longitude).toStringAsFixed(2);
    return Uri.https(
      kForecastHost,
      '/v1/forecast',
      <String, String>{
        'latitude': lat,
        'longitude': lon,
        'current': 'relative_humidity_2m,uv_index',
        'daily': 'uv_index_max,relative_humidity_2m_mean',
        'timezone': 'auto',
        'forecast_days': '1',
      },
    );
  }

  Never _mapNetworkError(NetworkException e) {
    switch (e.kind) {
      case NetworkErrorKind.offline:
        throw const WeatherException(
          WeatherErrorKind.offline,
          offlineErrorMessage,
        );
      case NetworkErrorKind.timeout:
        throw const WeatherException(
          WeatherErrorKind.timeout,
          timeoutErrorMessage,
        );
      case NetworkErrorKind.httpError:
      case NetworkErrorKind.malformedJson:
      case NetworkErrorKind.responseTooLarge:
      case NetworkErrorKind.insecureUrl:
        throw const WeatherException(
          WeatherErrorKind.serverError,
          serverErrorMessage,
        );
    }
  }

  @override
  Future<List<WeatherLocation>> searchCities(String query) async {
    final clean = sanitizeWeatherText(query, maxLength: 60);
    if (clean.length < 2) return const <WeatherLocation>[];

    final Object? decoded;
    try {
      decoded = await _client.getJson(buildCitySearchUri(clean));
    } on NetworkException catch (e) {
      _mapNetworkError(e);
    }

    if (decoded is! Map) {
      throw const WeatherException(
        WeatherErrorKind.serverError,
        serverErrorMessage,
      );
    }

    final rawResults = decoded['results'];
    if (rawResults == null) return const <WeatherLocation>[];
    if (rawResults is! List) {
      throw const WeatherException(
        WeatherErrorKind.serverError,
        serverErrorMessage,
      );
    }

    final locations = <WeatherLocation>[];
    for (final entry in rawResults) {
      if (locations.length >= maxCityResults) break;
      if (entry is! Map) continue;
      final parsed = WeatherLocation.fromUntrusted(
        rawName: entry['name'],
        rawAdmin: entry['admin1'],
        rawCountry: entry['country'],
        rawLat: entry['latitude'],
        rawLon: entry['longitude'],
      );
      if (parsed != null) {
        locations.add(parsed);
      }
    }
    return List<WeatherLocation>.unmodifiable(locations);
  }

  @override
  Future<WeatherSnapshot> fetchWeather(
    WeatherLocation location, {
    DateTime? now,
  }) async {
    final Object? decoded;
    try {
      decoded = await _client.getJson(buildForecastUri(location));
    } on NetworkException catch (e) {
      _mapNetworkError(e);
    }

    if (decoded is! Map) {
      throw const WeatherException(
        WeatherErrorKind.serverError,
        serverErrorMessage,
      );
    }

    final current = decoded['current'];
    final daily = decoded['daily'];

    double? uvMax;
    if (daily is Map && daily['uv_index_max'] is List) {
      final list = daily['uv_index_max'] as List;
      if (list.isNotEmpty && list.first is num) {
        uvMax = (list.first as num).toDouble();
      }
    }
    if (uvMax == null && current is Map && current['uv_index'] is num) {
      uvMax = (current['uv_index'] as num).toDouble();
    }

    int? humidity;
    if (current is Map && current['relative_humidity_2m'] is num) {
      humidity = (current['relative_humidity_2m'] as num).round();
    } else if (daily is Map && daily['relative_humidity_2m_mean'] is List) {
      final list = daily['relative_humidity_2m_mean'] as List;
      if (list.isNotEmpty && list.first is num) {
        humidity = (list.first as num).round();
      }
    }

    if (uvMax == null ||
        !uvMax.isFinite ||
        uvMax < 0 ||
        uvMax > 25 ||
        humidity == null ||
        humidity < 0 ||
        humidity > 100) {
      throw const WeatherException(
        WeatherErrorKind.serverError,
        serverErrorMessage,
      );
    }

    return WeatherSnapshot(
      locationName: location.displayLabel,
      uvIndexMax: double.parse(uvMax.toStringAsFixed(1)),
      humidityPercent: humidity,
      fetchedAt: (now ?? DateTime.now()).toLocal(),
    );
  }
}
