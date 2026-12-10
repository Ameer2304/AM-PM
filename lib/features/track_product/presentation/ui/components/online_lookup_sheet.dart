import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/track_product/data/product_lookup_repository.dart';
import 'package:am_pm/features/track_product/domain/product_lookup.dart';

/// Bottom sheet for searching skincare products online (`AMPM-019`).
///
/// Sends only the typed query when the user taps Search, displays up to 20
/// sanitized results, and returns the selected [OnlineProductResult] so the
/// Add/Edit product form can prefill fields for user review before saving.
class OnlineLookupSheet extends ConsumerStatefulWidget {
  final String initialQuery;

  const OnlineLookupSheet({
    super.key,
    this.initialQuery = '',
  });

  @override
  ConsumerState<OnlineLookupSheet> createState() => _OnlineLookupSheetState();
}

class _OnlineLookupSheetState extends ConsumerState<OnlineLookupSheet> {
  late final TextEditingController _queryController;
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _errorMessage;
  String? _sourceName;
  List<OnlineProductResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: OnlineProductResult.sanitizeQuery(widget.initialQuery),
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _onSearch() async {
    if (_isLoading) return;
    final onlineEnabled = ref.read(onlineFeaturesProvider);
    if (!onlineEnabled) {
      setState(() {
        _errorMessage = 'Online features are turned off in Settings.';
        _results = const [];
      });
      return;
    }

    final query = OnlineProductResult.sanitizeQuery(_queryController.text);
    if (query.isEmpty) {
      setState(() {
        _errorMessage = 'Type a product name or brand to search.';
        _hasSearched = false;
        _results = const [];
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final provider = ref.read(productLookupProvider);
      final response = await provider.search(query);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasSearched = true;
        _results = response.results;
        _sourceName = response.sourceName;
        _errorMessage = null;
      });
    } on ProductLookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasSearched = true;
        _results = const [];
        _errorMessage = e.userMessage;
      });
    } catch (e) {
      AppLogger.logWarning('Online product lookup failed: $e', tag: 'Lookup');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasSearched = true;
        _results = const [];
        _errorMessage = OpenBeautyFactsLookupProvider.serverErrorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final sourceLabel = _sourceName ?? ref.read(productLookupProvider).sourceName;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: kGlobalPadding,
          right: kGlobalPadding,
          top: 12.h,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextWidget(
                    'Find product online',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close,
                    color: isDark ? Colors.white70 : Palette.text1,
                  ),
                ),
              ],
            ),
            TextWidget(
              'Only your search text is sent when you tap Search.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
            12.h.verticalSpace,
            TextField(
              controller: _queryController,
              maxLength: OnlineProductResult.maxQueryLength,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _onSearch(),
              decoration: InputDecoration(
                hintText: 'e.g. CeraVe cleanser, COSRX',
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 10.h,
                ),
              ),
            ),
            8.h.verticalSpace,
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _onSearch,
                icon: const Icon(Icons.search, size: 18),
                label: const Text('Search'),
              ),
            ),
            12.h.verticalSpace,
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isLoading)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 20.h),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            10.w.horizontalSpace,
                            Flexible(
                              child: TextWidget(
                                'Searching...',
                                fontSize: kfsTiny,
                                fontWeight: w500,
                                textColor:
                                    isDark ? Colors.white70 : Palette.text1,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_errorMessage != null)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.h),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: cs.outlineVariant.withValues(alpha: 0.6),
                          ),
                        ),
                        child: TextWidget(
                          _errorMessage!,
                          fontSize: kfsVeryTiny,
                          fontWeight: w500,
                          textColor: isDark ? Colors.white : Palette.text2,
                        ),
                      )
                    else if (_hasSearched && _results.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.h),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextWidget(
                          'No matching products found. Try another name or add the product by hand.',
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: isDark ? Colors.white70 : Palette.text1,
                        ),
                      )
                    else if (_results.isNotEmpty) ...[
                      TextWidget(
                        'Tap a match to prefill the form. You can review and edit before saving.',
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                      8.h.verticalSpace,
                      for (var i = 0; i < _results.length; i++) ...[
                        if (i > 0) 8.h.verticalSpace,
                        _OnlineResultTile(
                          item: _results[i],
                          isDark: isDark,
                          onTap: () => Navigator.of(context).pop(_results[i]),
                        ),
                      ],
                    ],
                    12.h.verticalSpace,
                    TextWidget(
                      'Source: $sourceLabel',
                      fontSize: 11,
                      fontWeight: w400,
                      textColor: isDark ? Colors.white60 : Palette.text1,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineResultTile extends StatelessWidget {
  final OnlineProductResult item;
  final bool isDark;
  final VoidCallback onTap;

  const _OnlineResultTile({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ingLabel = item.ingredientCount == 0
        ? 'No ingredients listed'
        : '${item.ingredientCount} ingredient${item.ingredientCount == 1 ? '' : 's'}';

    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(12.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.brand.isNotEmpty) ...[
                TextWidget(
                  item.brand,
                  fontSize: kfsVeryTiny,
                  fontWeight: w600,
                  textColor: Palette.primaryColor,
                ),
                2.h.verticalSpace,
              ],
              TextWidget(
                item.name,
                fontSize: kfsTiny,
                fontWeight: w600,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              4.h.verticalSpace,
              TextWidget(
                ingLabel,
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: isDark ? Colors.white70 : Palette.text1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
