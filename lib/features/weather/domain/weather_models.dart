import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Strips ASCII control characters, Unicode bidi overrides, and collapses
/// whitespace from untrusted remote strings.
String sanitizeWeatherText(Object? raw, {required int maxLength}) {
  if (raw is! String) return '';
  final cleaned = raw
      .replaceAll(RegExp(r'[\x00-\x1F\x7F\u200E\u200F\u202A-\u202E\u2066-\u2069]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.length <= maxLength) return cleaned;
  return cleaned.substring(0, maxLength).trimRight();
}

/// Rounds coordinates to 2 decimal places (~1.1 km) so exact locations are
/// neither stored nor sent.
double roundWeatherCoord(double value) => (value * 100).round() / 100.0;

/// User-selected city and rounded area coordinates for optional Weather & UV
/// guidance (`AMPM-021`). Uses no GPS or Android location permission.
class WeatherLocation {
  static const int maxNameLength = 80;
  static const int maxRegionLength = 80;

  final String cityName;
  final String? regionLabel;
  final double latitude;
  final double longitude;

  const WeatherLocation({
    required this.cityName,
    this.regionLabel,
    required this.latitude,
    required this.longitude,
  });

  String get displayLabel =>
      regionLabel != null && regionLabel!.isNotEmpty
          ? '$cityName, $regionLabel'
          : cityName;

  Map<String, dynamic> toJson() => {
        'cityName': cityName,
        if (regionLabel != null && regionLabel!.isNotEmpty)
          'regionLabel': regionLabel,
        'latitude': roundWeatherCoord(latitude),
        'longitude': roundWeatherCoord(longitude),
      };

  static WeatherLocation? fromUntrusted({
    required Object? rawName,
    Object? rawAdmin,
    Object? rawCountry,
    required Object? rawLat,
    required Object? rawLon,
  }) {
    final city = sanitizeWeatherText(rawName, maxLength: maxNameLength);
    if (city.isEmpty) return null;
    if (rawLat is! num || rawLon is! num) return null;
    final lat = rawLat.toDouble();
    final lon = rawLon.toDouble();
    if (!lat.isFinite || !lon.isFinite || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      return null;
    }

    final admin = sanitizeWeatherText(rawAdmin, maxLength: 40);
    final country = sanitizeWeatherText(rawCountry, maxLength: 40);
    final parts = <String>[
      if (admin.isNotEmpty && admin.toLowerCase() != city.toLowerCase()) admin,
      if (country.isNotEmpty) country,
    ];
    final region = parts.isEmpty
        ? null
        : sanitizeWeatherText(parts.join(', '), maxLength: maxRegionLength);

    return WeatherLocation(
      cityName: city,
      regionLabel: region,
      latitude: roundWeatherCoord(lat),
      longitude: roundWeatherCoord(lon),
    );
  }

  factory WeatherLocation.fromJson(Map<String, dynamic> json) {
    final parsed = fromUntrusted(
      rawName: json['cityName'],
      rawCountry: json['regionLabel'],
      rawLat: json['latitude'],
      rawLon: json['longitude'],
    );
    if (parsed == null) {
      throw const FormatException('Invalid WeatherLocation JSON');
    }
    return parsed;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WeatherLocation &&
          cityName == other.cityName &&
          regionLabel == other.regionLabel &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => Object.hash(cityName, regionLabel, latitude, longitude);
}

/// Cached UV index and relative humidity snapshot fetched on demand.
class WeatherSnapshot {
  final String locationName;
  final double uvIndexMax;
  final int humidityPercent;
  final DateTime fetchedAt;

  const WeatherSnapshot({
    required this.locationName,
    required this.uvIndexMax,
    required this.humidityPercent,
    required this.fetchedAt,
  });

  Map<String, dynamic> toJson() => {
        'locationName': locationName,
        'uvIndexMax': double.parse(uvIndexMax.toStringAsFixed(1)),
        'humidityPercent': humidityPercent,
        'fetchedAt': fetchedAt.toUtc().toIso8601String(),
      };

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    final name = sanitizeWeatherText(
      json['locationName'],
      maxLength: WeatherLocation.maxNameLength + WeatherLocation.maxRegionLength,
    );
    final rawUv = json['uvIndexMax'];
    final rawHum = json['humidityPercent'];
    final rawFetched = json['fetchedAt'];
    if (name.isEmpty ||
        rawUv is! num ||
        rawHum is! num ||
        rawFetched is! String) {
      throw const FormatException('Invalid WeatherSnapshot JSON');
    }
    final uv = rawUv.toDouble();
    final hum = rawHum.round();
    if (!uv.isFinite || uv < 0 || uv > 25 || hum < 0 || hum > 100) {
      throw const FormatException('Out-of-range WeatherSnapshot values');
    }
    final fetched = DateTime.tryParse(rawFetched);
    if (fetched == null) {
      throw const FormatException('Invalid WeatherSnapshot timestamp');
    }
    return WeatherSnapshot(
      locationName: name,
      uvIndexMax: double.parse(uv.toStringAsFixed(1)),
      humidityPercent: hum,
      fetchedAt: fetched.toLocal(),
    );
  }
}

/// Persisted device-local state for Weather & UV guidance (`am_pm_weather_uv`).
class WeatherSettingsState {
  final bool enabled;
  final WeatherLocation? location;
  final WeatherSnapshot? lastSnapshot;

  const WeatherSettingsState({
    this.enabled = false,
    this.location,
    this.lastSnapshot,
  });

  WeatherSettingsState copyWith({
    bool? enabled,
    WeatherLocation? location,
    bool clearLocation = false,
    WeatherSnapshot? lastSnapshot,
    bool clearSnapshot = false,
  }) {
    return WeatherSettingsState(
      enabled: enabled ?? this.enabled,
      location: clearLocation ? null : (location ?? this.location),
      lastSnapshot: clearSnapshot ? null : (lastSnapshot ?? this.lastSnapshot),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        if (location != null) 'location': location!.toJson(),
        if (lastSnapshot != null) 'lastSnapshot': lastSnapshot!.toJson(),
      };

  factory WeatherSettingsState.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'];
    if (enabled is! bool) {
      throw const FormatException('WeatherSettingsState enabled must be bool');
    }
    WeatherLocation? loc;
    if (json['location'] != null) {
      if (json['location'] is! Map) {
        throw const FormatException('WeatherSettingsState location must be Map');
      }
      loc = WeatherLocation.fromJson(
        Map<String, dynamic>.from(json['location'] as Map),
      );
    }
    WeatherSnapshot? snap;
    if (json['lastSnapshot'] != null) {
      if (json['lastSnapshot'] is! Map) {
        throw const FormatException(
          'WeatherSettingsState lastSnapshot must be Map',
        );
      }
      snap = WeatherSnapshot.fromJson(
        Map<String, dynamic>.from(json['lastSnapshot'] as Map),
      );
    }
    return WeatherSettingsState(
      enabled: enabled,
      location: loc,
      lastSnapshot: snap,
    );
  }
}

/// Descriptive, non-medical routine guidance derived from UV index and humidity.
class WeatherGuidance {
  static const String defaultDisclaimer =
      'Guidance only, not medical advice.';

  final String uvBand;
  final String humidityBand;
  final String amTip;
  final String? pmTip;
  final String disclaimer;

  const WeatherGuidance({
    required this.uvBand,
    required this.humidityBand,
    required this.amTip,
    this.pmTip,
    this.disclaimer = defaultDisclaimer,
  });
}

/// Pure-Dart guidance builder for Weather & UV (`AMPM-021`).
///
/// Never mutates [RoutineEngine], shelf products, or saved schedules; only
/// surfaces plain-English AM/PM reminders based on local UV and humidity.
class WeatherGuidanceBuilder {
  const WeatherGuidanceBuilder._();

  static String uvBandFor(double uvIndex) {
    if (uvIndex >= 11.0) return 'Extreme';
    if (uvIndex >= 8.0) return 'Very high';
    if (uvIndex >= 6.0) return 'High';
    if (uvIndex >= 3.0) return 'Moderate';
    return 'Low';
  }

  static String humidityBandFor(int humidityPercent) {
    if (humidityPercent < 35) return 'Dry air';
    if (humidityPercent >= 75) return 'Humid';
    return 'Moderate';
  }

  static WeatherGuidance build({
    required WeatherSnapshot snapshot,
    required DayRoutine effectiveDay,
    required RoutineConfig config,
    required bool isIrritationActive,
  }) {
    final uvBand = uvBandFor(snapshot.uvIndexMax);
    final humidityBand = humidityBandFor(snapshot.humidityPercent);

    final hasAmSunscreen = effectiveDay.am
        .any((s) => s.product.type == ProductType.sunscreen);
    final hasStrongPmActive = effectiveDay.pm.any(
      (s) =>
          s.product.actives.contains(ActiveIngredient.retinol) ||
          s.product.actives.contains(ActiveIngredient.aha),
    );
    final hasPmRetinol = effectiveDay.pm
        .any((s) => s.product.actives.contains(ActiveIngredient.retinol));

    final String amTip;
    if (snapshot.uvIndexMax >= 8.0) {
      if (!hasAmSunscreen) {
        amTip =
            'Morning: $uvBand UV today — add a broad-spectrum sunscreen and reapply midday if outdoors.';
      } else if (hasStrongPmActive) {
        amTip =
            'Morning: $uvBand UV with strong actives scheduled tonight — apply generous sunscreen and reapply midday.';
      } else {
        amTip =
            'Morning: $uvBand UV — apply generous sunscreen and reapply midday if outdoors.';
      }
    } else if (snapshot.uvIndexMax >= 6.0) {
      amTip = hasAmSunscreen
          ? 'Morning: High UV — keep daily sunscreen on and consider a midday reapply if outside.'
          : 'Morning: High UV — no sunscreen in today\'s Morning steps; consider adding daily SPF.';
    } else if (snapshot.uvIndexMax >= 3.0) {
      amTip = hasAmSunscreen
          ? 'Morning: Moderate UV — standard daily sunscreen step covers today.'
          : 'Morning: Moderate UV — consider adding daily sunscreen to your Morning steps.';
    } else {
      amTip = 'Morning: Low UV today — standard gentle daytime routine.';
    }

    String? pmTip;
    if (snapshot.humidityPercent < 35) {
      if (hasPmRetinol && !config.bufferRetinol && !isIrritationActive) {
        pmTip =
            'Night: Dry air (${snapshot.humidityPercent}%) — apply moisturizer on damp skin and consider buffering retinol if skin feels tight.';
      } else {
        pmTip =
            'Night: Dry air (${snapshot.humidityPercent}%) — seal moisturizer on damp skin to reduce tightness.';
      }
    } else if (snapshot.humidityPercent >= 75) {
      pmTip =
          'Night: Humid air (${snapshot.humidityPercent}%) — lighter layers may feel more comfortable.';
    }

    return WeatherGuidance(
      uvBand: uvBand,
      humidityBand: humidityBand,
      amTip: amTip,
      pmTip: pmTip,
    );
  }
}
