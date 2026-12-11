import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/weather/data/weather_repository.dart';
import 'package:am_pm/features/weather/domain/weather_models.dart';
import 'package:am_pm/features/weather/presentation/notifiers/weather_notifier.dart';

/// Optional, user-triggered Weather & UV guidance card shown on Today
/// (`AMPM-021`) when Online features + Weather & UV are ON and a city is set.
class TodayWeatherCard extends ConsumerStatefulWidget {
  final DayRoutine effectiveDay;
  final RoutineConfig config;
  final bool isIrritationActive;
  final bool isDark;

  const TodayWeatherCard({
    super.key,
    required this.effectiveDay,
    required this.config,
    required this.isIrritationActive,
    required this.isDark,
  });

  @override
  ConsumerState<TodayWeatherCard> createState() => _TodayWeatherCardState();
}

class _TodayWeatherCardState extends ConsumerState<TodayWeatherCard> {
  bool _loading = false;
  String? _errorMessage;

  Future<void> _refresh(WeatherLocation location) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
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
        _loading = false;
      });
    } on WeatherException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = OpenMeteoWeatherRepository.serverErrorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final weather = ref.watch(weatherProvider);
    final location = weather.location;
    if (!weather.enabled || location == null) {
      return const SizedBox.shrink();
    }

    final cs = Theme.of(context).colorScheme;
    final isDark = widget.isDark;
    final snap = weather.lastSnapshot;
    final guidance = snap == null
        ? null
        : WeatherGuidanceBuilder.build(
            snapshot: snap,
            effectiveDay: widget.effectiveDay,
            config: widget.config,
            isIrritationActive: widget.isIrritationActive,
          );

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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    size: 18,
                    color: Palette.primaryColor,
                  ),
                  6.w.horizontalSpace,
                  Flexible(
                    child: TextWidget(
                      'Weather & UV · ${location.cityName}',
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                  ),
                ],
              ),
              OutlinedButton(
                onPressed: _loading ? null : () => _refresh(location),
                child: Text(
                  _loading
                      ? 'Checking...'
                      : (snap == null ? 'Check weather & UV' : 'Refresh'),
                ),
              ),
            ],
          ),
          if (snap != null && guidance != null) ...[
            8.h.verticalSpace,
            TextWidget(
              'UV ${snap.uvIndexMax.toStringAsFixed(1)} (${guidance.uvBand}) · Humidity ${snap.humidityPercent}% (${guidance.humidityBand})',
              fontSize: kfsVeryTiny,
              fontWeight: w600,
              textColor: Palette.primaryColor,
            ),
            6.h.verticalSpace,
            TextWidget(
              guidance.amTip,
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text2,
            ),
            if (guidance.pmTip != null) ...[
              4.h.verticalSpace,
              TextWidget(
                guidance.pmTip!,
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: isDark ? Colors.white70 : Palette.text2,
              ),
            ],
            6.h.verticalSpace,
            TextWidget(
              'Updated ${DateFormat('d MMM, HH:mm').format(snap.fetchedAt)} · ${OpenMeteoWeatherRepository.kSourceName} · ${guidance.disclaimer}',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white60 : Palette.text1,
            ),
          ] else ...[
            6.h.verticalSpace,
            TextWidget(
              'Tap Check weather & UV to load today\'s UV index and humidity.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
          if (_errorMessage != null) ...[
            6.h.verticalSpace,
            TextWidget(
              _errorMessage!,
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: cs.error,
            ),
          ],
        ],
      ),
    );
  }
}
