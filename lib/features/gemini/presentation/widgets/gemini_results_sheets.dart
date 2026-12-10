import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/domain/gemini_models.dart';
import 'package:am_pm/features/track_product/domain/ingredient_dictionary.dart';

/// Banner displayed on every Gemini result sheet (`AMPM-018`).
class GeminiDisclaimerBanner extends StatelessWidget {
  final bool isDark;

  const GeminiDisclaimerBanner({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(10.h),
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: cs.onSecondaryContainer,
          ),
          8.w.horizontalSpace,
          Expanded(
            child: TextWidget(
              GeminiApiConfig.disclaimer,
              fontSize: kfsVeryTiny,
              fontWeight: w600,
              textColor: cs.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only sheet displaying plain-language one-line ingredient explanations
/// returned by Gemini. Never modifies shelf, routine, or settings.
class IngredientExplainSheet extends StatelessWidget {
  final List<IngredientExplanation> explanations;
  final String? errorMessage;

  const IngredientExplainSheet({
    super.key,
    required this.explanations,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final titleColor = isDark ? Colors.white : Palette.text2;
    final bodyColor = isDark ? Colors.white70 : Palette.text1;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          16.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextWidget(
                    'Ingredient explanations',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: titleColor,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: bodyColor),
                ),
              ],
            ),
            6.h.verticalSpace,
            GeminiDisclaimerBanner(isDark: isDark),
            12.h.verticalSpace,
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (errorMessage != null)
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
                          errorMessage!,
                          fontSize: kfsVeryTiny,
                          fontWeight: w500,
                          textColor: titleColor,
                        ),
                      )
                    else if (explanations.isEmpty)
                      TextWidget(
                        'No ingredient explanations were returned.',
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: bodyColor,
                      )
                    else
                      for (var i = 0; i < explanations.length; i++) ...[
                        if (i > 0) 8.h.verticalSpace,
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.h),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: cs.outlineVariant.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                explanations[i].name,
                                fontSize: kfsTiny,
                                fontWeight: w600,
                                textColor: titleColor,
                              ),
                              4.h.verticalSpace,
                              TextWidget(
                                explanations[i].summary,
                                fontSize: kfsVeryTiny,
                                fontWeight: w400,
                                textColor: bodyColor,
                              ),
                            ],
                          ),
                        ),
                      ],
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

/// Editable review sheet for Gemini label scan output (`AMPM-018`).
///
/// Nothing is saved automatically: the user reviews and edits the extracted
/// product name, brand, and ingredients, then taps **Use** to pass them into
/// the Add/Edit product form (through the existing offline INCI parser).
class ScanLabelReviewSheet extends StatefulWidget {
  final ScannedLabelResult initialResult;

  const ScanLabelReviewSheet({
    super.key,
    required this.initialResult,
  });

  @override
  State<ScanLabelReviewSheet> createState() => _ScanLabelReviewSheetState();
}

class _ScanLabelReviewSheetState extends State<ScanLabelReviewSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  late final TextEditingController _ingredientsController;
  IngredientParseResult? _inciPreview;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialResult.productName);
    _brandController = TextEditingController(text: widget.initialResult.brand);
    _ingredientsController =
        TextEditingController(text: widget.initialResult.ingredientsText);
    _updateInciPreview(_ingredientsController.text);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _ingredientsController.dispose();
    super.dispose();
  }

  void _updateInciPreview(String raw) {
    final trimmed = raw.trim();
    _inciPreview =
        trimmed.isEmpty ? null : IngredientDictionary.parseIngredientList(trimmed);
  }

  void _onUse() {
    final reviewed = ScannedLabelResult(
      productName: GeminiSanitizer.sanitizeOneLine(
        _nameController.text,
        maxLength: GeminiSanitizer.maxProductNameLength,
      ),
      brand: GeminiSanitizer.sanitizeOneLine(
        _brandController.text,
        maxLength: GeminiSanitizer.maxBrandLength,
      ),
      ingredientsText: GeminiSanitizer.sanitizeOneLine(
        _ingredientsController.text,
        maxLength: GeminiSanitizer.maxIngredientsTextLength,
      ),
    );
    Navigator.of(context).pop(reviewed);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : Palette.text2;
    final bodyColor = isDark ? Colors.white70 : Palette.text1;
    final matchedActives = _inciPreview?.detectedActives ?? const {};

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
                    'Review scanned label',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: titleColor,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: bodyColor),
                ),
              ],
            ),
            6.h.verticalSpace,
            GeminiDisclaimerBanner(isDark: isDark),
            12.h.verticalSpace,
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      'Product name',
                      fontSize: kfsVeryTiny,
                      fontWeight: w600,
                      textColor: titleColor,
                    ),
                    4.h.verticalSpace,
                    TextField(
                      key: const Key('scan_review_name_field'),
                      controller: _nameController,
                      maxLength: GeminiSanitizer.maxProductNameLength,
                      decoration: const InputDecoration(
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    10.h.verticalSpace,
                    TextWidget(
                      'Brand',
                      fontSize: kfsVeryTiny,
                      fontWeight: w600,
                      textColor: titleColor,
                    ),
                    4.h.verticalSpace,
                    TextField(
                      key: const Key('scan_review_brand_field'),
                      controller: _brandController,
                      maxLength: GeminiSanitizer.maxBrandLength,
                      decoration: const InputDecoration(
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    10.h.verticalSpace,
                    TextWidget(
                      'Ingredients',
                      fontSize: kfsVeryTiny,
                      fontWeight: w600,
                      textColor: titleColor,
                    ),
                    4.h.verticalSpace,
                    TextField(
                      key: const Key('scan_review_ingredients_field'),
                      controller: _ingredientsController,
                      maxLines: 4,
                      maxLength: GeminiSanitizer.maxIngredientsTextLength,
                      onChanged: (value) {
                        setState(() => _updateInciPreview(value));
                      },
                      decoration: const InputDecoration(
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (_inciPreview != null) ...[
                      8.h.verticalSpace,
                      TextWidget(
                        matchedActives.isEmpty
                            ? 'INCI parser: no tracked actives detected.'
                            : 'INCI parser detected: ${matchedActives.map((a) => a.label).join(', ')}',
                        fontSize: kfsVeryTiny,
                        fontWeight: w500,
                        textColor: titleColor,
                      ),
                    ],
                    10.h.verticalSpace,
                    TextWidget(
                      'Review and edit before tapping Use. Nothing is saved until you tap Save on the product form.',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: bodyColor,
                    ),
                  ],
                ),
              ),
            ),
            12.h.verticalSpace,
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton(
                  key: const Key('scan_review_cancel_button'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  key: const Key('scan_review_use_button'),
                  onPressed: _onUse,
                  child: const Text('Use'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
