import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/travel_mode.dart';
import 'package:am_pm/features/routine/presentation/notifiers/travel_mode_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

/// Travel mode configuration and optional carry-on packing check (`AMPM-067`).
class TravelModeView extends ConsumerStatefulWidget {
  const TravelModeView({super.key});

  @override
  ConsumerState<TravelModeView> createState() => _TravelModeViewState();
}

class _TravelModeViewState extends ConsumerState<TravelModeView> {
  late DateTime _startDate;
  late DateTime _endDate;
  bool _checkCarryOn = true;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(travelModeProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _startDate = existing?.startDate ?? today;
    _endDate = existing?.endDate ?? today.add(const Duration(days: 3));
    _checkCarryOn = existing?.checkCarryOnVolume ?? true;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = picked.isBefore(_startDate) ? _startDate : picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeMode = ref.watch(travelModeProvider);
    final products = ref.watch(skinCareProductProvider);
    final summary = TravelMode.buildPackingChecklist(products);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final fmt = DateFormat('MMM d, yyyy');

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Travel mode',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          28.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TextWidget(
              'Keeps a lighter essential routine (cleanser, moisturizer, sunscreen) for your trip dates without changing your weekly plan.',
              fontSize: kfsVeryTiny,
              textColor: Palette.text1,
            ),
            14.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: true),
                  icon: const Icon(Icons.flight_takeoff, size: 16),
                  label: Text('Start: ${fmt.format(_startDate)}'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: false),
                  icon: const Icon(Icons.flight_land, size: 16),
                  label: Text('End: ${fmt.format(_endDate)}'),
                ),
              ],
            ),
            10.h.verticalSpace,
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: TextWidget(
                'Check carry-on liquid limits (100 ml / 1 L)',
                fontSize: kfsTiny,
                fontWeight: w500,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              value: _checkCarryOn,
              activeTrackColor: Palette.primaryColor,
              onChanged: (v) => setState(() => _checkCarryOn = v),
            ),
            10.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                ElevatedButton(
                  onPressed: () async {
                    final ok = await ref.read(travelModeProvider.notifier).save(
                          TravelMode(
                            startDate: _startDate,
                            endDate: _endDate,
                            checkCarryOnVolume: _checkCarryOn,
                          ),
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Travel mode saved.'
                              : 'Could not save travel mode.',
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Palette.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save travel dates'),
                ),
                if (activeMode != null)
                  TextButton(
                    onPressed: () async {
                      await ref.read(travelModeProvider.notifier).clear();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Travel mode turned off.')),
                      );
                    },
                    child: const Text('Turn off'),
                  ),
              ],
            ),
            20.h.verticalSpace,
            TextWidget(
              'Essentials packing list (${summary.items.length})',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            6.h.verticalSpace,
            if (_checkCarryOn) ...[
              TextWidget(
                'Known volume: ${summary.knownTotalMl} ml / ${TravelMode.maxCarryOnBagMl} ml'
                '${summary.unknownVolumeCount > 0 ? ' (${summary.unknownVolumeCount} without volume)' : ''}',
                fontSize: kfsVeryTiny,
                fontWeight: summary.exceedsCarryOnBagLimit ? w600 : w400,
                textColor: summary.exceedsCarryOnBagLimit
                    ? Palette.red
                    : Palette.text1,
              ),
              8.h.verticalSpace,
            ],
            if (summary.items.isEmpty)
              const TextWidget(
                'Add a cleanser, moisturizer, or sunscreen on your Shelf to build a travel packing list.',
                fontSize: kfsTiny,
                textColor: Palette.text1,
              )
            else
              for (final item in summary.items)
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.only(bottom: 8.h),
                  padding: EdgeInsets.all(12.h),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              item.product.name,
                              fontSize: kfsTiny,
                              fontWeight: w600,
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                            TextWidget(
                              '${item.product.type.label}'
                              '${item.product.volumeMl != null ? ' · ${item.product.volumeMl} ml' : ''}',
                              fontSize: kfsVeryTiny,
                              textColor:
                                  isDark ? Colors.white70 : Palette.text1,
                            ),
                          ],
                        ),
                      ),
                      if (_checkCarryOn && item.exceedsCarryOnItemLimit)
                        TextWidget(
                          '>100 ml',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: Palette.red,
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
