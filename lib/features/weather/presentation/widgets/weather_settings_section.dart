import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/weather/data/weather_repository.dart';
import 'package:am_pm/features/weather/domain/weather_models.dart';
import 'package:am_pm/features/weather/presentation/notifiers/weather_notifier.dart';

/// Settings > Online features card for optional Weather & UV guidance (`AMPM-021`).
///
/// Uses a user-entered city via Open-Meteo HTTPS with rounded area coordinates
/// (~1.1 km) and zero GPS or Android location permissions.
class WeatherSettingsSection extends ConsumerStatefulWidget {
  final bool isDark;

  const WeatherSettingsSection({
    super.key,
    required this.isDark,
  });

  @override
  ConsumerState<WeatherSettingsSection> createState() =>
      _WeatherSettingsSectionState();
}

class _WeatherSettingsSectionState
    extends ConsumerState<WeatherSettingsSection> {
  final TextEditingController _cityController = TextEditingController();
  bool _busy = false;
  List<WeatherLocation> _matches = const [];
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _onToggle(bool value) async {
    final ok = await ref.read(weatherProvider.notifier).setEnabled(value);
    if (!ok && mounted) {
      Toast.showSaveErrorToast();
    }
  }

  Future<void> _onSearchCity() async {
    if (_busy) return;
    if (!ref.read(onlineFeaturesProvider)) {
      setState(() {
        _statusMessage = 'Turn on Online features to search for a city.';
        _statusIsError = true;
      });
      return;
    }
    final query = _cityController.text.trim();
    if (query.length < 2) {
      setState(() {
        _statusMessage = 'Enter at least 2 characters for a city name.';
        _statusIsError = true;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _matches = const [];
      _statusMessage = 'Searching cities...';
      _statusIsError = false;
    });
    try {
      final results =
          await ref.read(weatherRepositoryProvider).searchCities(query);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _matches = results;
        if (results.isEmpty) {
          _statusMessage = 'No matching cities found.';
          _statusIsError = false;
        } else {
          _statusMessage = 'Pick your city below.';
          _statusIsError = false;
        }
      });
    } on WeatherException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = e.userMessage;
        _statusIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = OpenMeteoWeatherRepository.serverErrorMessage;
        _statusIsError = true;
      });
    }
  }

  Future<void> _onSelectCity(WeatherLocation location) async {
    final ok = await ref.read(weatherProvider.notifier).setLocation(location);
    if (!mounted) return;
    if (!ok) {
      Toast.showSaveErrorToast();
      return;
    }
    _cityController.clear();
    setState(() {
      _matches = const [];
      _statusMessage = 'Saved ${location.displayLabel}.';
      _statusIsError = false;
    });
  }

  Future<void> _onRefresh() async {
    if (_busy) return;
    final onlineEnabled = ref.read(onlineFeaturesProvider);
    final location = ref.read(weatherProvider).location;
    if (!onlineEnabled) {
      setState(() {
        _statusMessage = 'Turn on Online features to check weather.';
        _statusIsError = true;
      });
      return;
    }
    if (location == null) {
      setState(() {
        _statusMessage = 'Choose a city first.';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _busy = true;
      _statusMessage = 'Checking weather & UV...';
      _statusIsError = false;
    });
    try {
      final snap =
          await ref.read(weatherRepositoryProvider).fetchWeather(location);
      final saved = await ref.read(weatherProvider.notifier).saveSnapshot(snap);
      if (!mounted) return;
      if (!saved) {
        Toast.showSaveErrorToast();
      }
      setState(() {
        _busy = false;
        _statusMessage =
            'Updated: UV ${snap.uvIndexMax.toStringAsFixed(1)}, Humidity ${snap.humidityPercent}%.';
        _statusIsError = false;
      });
    } on WeatherException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = e.userMessage;
        _statusIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = OpenMeteoWeatherRepository.serverErrorMessage;
        _statusIsError = true;
      });
    }
  }

  Future<void> _onClear() async {
    if (_busy) return;
    final ok = await ref.read(weatherProvider.notifier).clearLocation();
    if (!mounted) return;
    if (!ok) {
      Toast.showSaveErrorToast();
      return;
    }
    setState(() {
      _matches = const [];
      _statusMessage = 'City cleared.';
      _statusIsError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final onlineEnabled = ref.watch(onlineFeaturesProvider);
    final weather = ref.watch(weatherProvider);
    final cs = Theme.of(context).colorScheme;
    final isDark = widget.isDark;
    final snap = weather.lastSnapshot;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      'Weather & UV guidance',
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    2.h.verticalSpace,
                    TextWidget(
                      'Show optional UV & humidity tips on Today using a chosen city (no GPS or location permission).',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
              8.w.horizontalSpace,
              Switch.adaptive(
                value: weather.enabled,
                activeTrackColor: Palette.primaryColor,
                onChanged: onlineEnabled ? _onToggle : null,
              ),
            ],
          ),
          if (!onlineEnabled) ...[
            8.h.verticalSpace,
            TextWidget(
              'Online features are off. Weather & UV guidance is hidden.',
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ] else ...[
            10.h.verticalSpace,
            if (weather.location != null) ...[
              TextWidget(
                'City: ${weather.location!.displayLabel}',
                fontSize: kfsVeryTiny,
                fontWeight: w600,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              if (snap != null) ...[
                2.h.verticalSpace,
                TextWidget(
                  'Last check: UV ${snap.uvIndexMax.toStringAsFixed(1)} · Humidity ${snap.humidityPercent}% (${DateFormat('d MMM, HH:mm').format(snap.fetchedAt)})',
                  fontSize: kfsVeryTiny,
                  fontWeight: w400,
                  textColor: isDark ? Colors.white70 : Palette.text1,
                ),
              ],
              8.h.verticalSpace,
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : _onRefresh,
                    child: const Text('Refresh'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _onClear,
                    child: const Text('Clear city'),
                  ),
                ],
              ),
              10.h.verticalSpace,
            ],
            TextField(
              controller: _cityController,
              enabled: !_busy,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _onSearchCity(),
              decoration: InputDecoration(
                labelText: weather.location == null
                    ? 'City name (e.g. Kuala Lumpur)'
                    : 'Change city',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            8.h.verticalSpace,
            OutlinedButton.icon(
              onPressed: _busy ? null : _onSearchCity,
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Find city'),
            ),
            if (_matches.isNotEmpty) ...[
              8.h.verticalSpace,
              for (final match in _matches)
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _onSelectCity(match),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 10.h,
                        horizontal: 4.w,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_city_outlined,
                            size: 18,
                            color: Palette.primaryColor,
                          ),
                          8.w.horizontalSpace,
                          Expanded(
                            child: TextWidget(
                              match.displayLabel,
                              fontSize: kfsVeryTiny,
                              fontWeight: w500,
                              textColor:
                                  isDark ? Colors.white : Palette.text2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            if (_statusMessage != null) ...[
              8.h.verticalSpace,
              TextWidget(
                _statusMessage!,
                fontSize: kfsVeryTiny,
                fontWeight: w500,
                textColor: _statusIsError
                    ? cs.error
                    : (isDark ? Colors.white70 : Palette.text2),
              ),
            ],
            8.h.verticalSpace,
            TextWidget(
              'Source: ${OpenMeteoWeatherRepository.kSourceName} (${OpenMeteoWeatherRepository.kSourceLicense}). Only your city name or rounded area coordinates are sent when you tap Find city or Refresh.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white60 : Palette.text1,
            ),
          ],
        ],
      ),
    );
  }
}
