import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/gemini/data/gemini_repository.dart';
import 'package:am_pm/features/gemini/data/label_image_service.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/domain/gemini_models.dart';
import 'package:am_pm/features/gemini/presentation/notifiers/gemini_settings_notifier.dart';
import 'package:am_pm/features/gemini/presentation/widgets/gemini_consent_dialog.dart';
import 'package:am_pm/features/gemini/presentation/widgets/gemini_results_sheets.dart';
import 'package:am_pm/features/gemini/presentation/widgets/gemini_send_preview_dialog.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/domain/ingredient_dictionary.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/product_catalog.dart';
import 'package:am_pm/features/track_product/domain/product_lookup.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/currency_label_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/online_lookup_sheet.dart';
import 'package:am_pm/features/track_product/track_product.dart';

import '../../../domain/entities/expiry_reminder.dart';
import '../../../domain/pao_date.dart';

const String _noReminderOption = 'No reminder';

bool isReminderValid(
  ExpiryReminder? expiryReminder,
  DateTime? targetExpiryDate, {
  bool showToast = true,
  DateTime? now,
}) {
  if (expiryReminder == null || targetExpiryDate == null) {
    return false;
  }

  // Share the scheduler's fire-time rule so validation and alarms never disagree.
  if (LocalNotificationService.computeExpiryFireTime(
        targetDate: targetExpiryDate,
        reminderPeriod: expiryReminder.period,
        now: now ?? DateTime.now(),
      ) !=
      null) {
    return true;
  }

  if (showToast) {
    final String label = switch (expiryReminder) {
      ExpiryReminder.oneWeekBefore => '1 week',
      ExpiryReminder.twoWeeksBefore => '2 weeks',
      ExpiryReminder.oneMonthBefore => '1 month',
    };
    Toast.showErrorToast(
      message: 'Reminder is less than $label before the expiry date.',
    );
  }
  return false;
}

class AddProductBottomSheet extends ConsumerStatefulWidget {
  final SkinCareProduct? product;

  const AddProductBottomSheet({super.key, this.product});

  @override
  ConsumerState<AddProductBottomSheet> createState() =>
      _AddProductBottomSheetState();
}

class _AddProductBottomSheetState extends ConsumerState<AddProductBottomSheet> {
  late final TextEditingController _controller;
  late final TextEditingController _noteController;
  late final TextEditingController _priceController;
  late final TextEditingController _concentrationController;
  late final TextEditingController _volumeController;
  late ProductType _selectedType;
  late UseTime _selectedUseTime;
  late Set<ActiveIngredient> _selectedActives;
  DateTime? _openedDate;
  DateTime? _expiryDate;
  ExpiryReminder? _expiryReminder;
  int? _selectedPaoMonths;
  int? _rating;
  int _waitMinutes = 0;
  bool _testing = false;
  late ProductStatus _status;
  DateTime? _purchasedOn;
  late Set<int> _pinnedWeekdays;
  int? _stepOrderLock;
  late BodyZone _selectedZone;
  String? _photoPath;
  late final PhotoStorageService _photoStorage;
  final List<String> _stagedPhotoPaths = [];
  bool _savedSuccessfully = false;

  String? _productNameError;
  String? _priceError;
  String? _onlinePrefillSummary;
  String _ingredientsText = '';
  bool _isSaving = false;
  bool _geminiBusy = false;
  bool _showCatalogSuggestions = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.product;
    _controller = TextEditingController(text: existing?.name ?? '');
    _noteController = TextEditingController(text: existing?.note ?? '');
    _priceController = TextEditingController(
      text: existing?.priceCents != null
          ? SkinCareProduct.formatPriceInput(existing!.priceCents!)
          : '',
    );
    _concentrationController = TextEditingController(
      text: existing?.concentration ?? '',
    );
    _volumeController = TextEditingController(
      text: existing?.volumeMl != null ? '${existing!.volumeMl}' : '',
    );
    _selectedType = existing?.type ?? ProductType.serum;
    _selectedUseTime = existing?.useTime ?? UseTime.both;
    _selectedActives = Set<ActiveIngredient>.from(existing?.actives ?? const {});
    _openedDate = existing?.openedDate;
    _expiryDate = existing?.expiryDate;
    _selectedPaoMonths = existing?.paoMonths;
    _expiryReminder =
        existing?.expiryDate != null ? existing?.expiryReminder : null;
    _rating = existing?.rating;
    _waitMinutes = existing?.waitMinutes ?? 0;
    _testing = existing?.testing ?? false;
    _status = existing?.status ?? ProductStatus.active;
    _purchasedOn = existing?.purchasedOn;
    _pinnedWeekdays = Set<int>.from(existing?.pinnedWeekdays ?? const {});
    _stepOrderLock = existing?.stepOrderLock;
    _selectedZone = existing?.zone ?? BodyZone.face;
    _photoPath = existing?.photoPath;
    _photoStorage = ref.read(photoStorageServiceProvider);
  }

  @override
  void dispose() {
    if (!_savedSuccessfully) {
      for (final path in _stagedPhotoPaths) {
        unawaited(_photoStorage.deleteIfManaged(path));
      }
    }
    _controller.dispose();
    _noteController.dispose();
    _priceController.dispose();
    _concentrationController.dispose();
    _volumeController.dispose();
    super.dispose();
  }

  bool _validateProductName(String value) {
    final isValid = value.trim().isNotEmpty;
    setState(() {
      _productNameError = isValid ? null : 'Product name is required';
    });
    return isValid;
  }

  bool _validatePrice(String value) {
    final trimmed = value.trim();
    final isValid =
        trimmed.isEmpty || SkinCareProduct.tryParsePriceInput(trimmed) != null;
    setState(() {
      _priceError = isValid ? null : 'Enter a valid price (e.g. 49.90)';
    });
    return isValid;
  }

  Future<void> _openPasteIngredientsDialog() async {
    final applied = await showDialog<
        ({String rawText, Set<ActiveIngredient> detected})>(
      context: context,
      builder: (_) => _PasteIngredientsDialog(initialText: _ingredientsText),
    );
    if (applied != null && mounted) {
      setState(() {
        _ingredientsText = applied.rawText;
        if (applied.detected.isNotEmpty) {
          _selectedActives.addAll(applied.detected);
        }
      });
    }
  }

  /// Applies an INCI ingredient string through the shared offline
  /// [IngredientDictionary.parseIngredientList] path used by Paste ingredients.
  IngredientParseResult _parseAndApplyIngredients(
    String ingredientsText, {
    required bool replaceExisting,
  }) {
    final parsed = IngredientDictionary.parseIngredientList(ingredientsText);
    if (replaceExisting) {
      _selectedActives = Set<ActiveIngredient>.from(parsed.detectedActives);
    } else {
      _selectedActives.addAll(parsed.detectedActives);
    }
    return parsed;
  }

  Future<void> _openOnlineLookupSheet() async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<OnlineProductResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
        ),
        child: OnlineLookupSheet(
          initialQuery: _controller.text.trim(),
        ),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _controller.text = picked.displayName;
      _productNameError = null;
      _showCatalogSuggestions = false;
      _ingredientsText = picked.ingredientsText;
      if (picked.ingredientsText.isNotEmpty) {
        final parsed = _parseAndApplyIngredients(
          picked.ingredientsText,
          replaceExisting: true,
        );
        final count = parsed.detectedActives.length;
        final activeText = count == 0
            ? 'no tracked actives detected'
            : '$count active${count == 1 ? '' : 's'} detected';
        _onlinePrefillSummary =
            'Prefilled from ${picked.sourceName} ($activeText). Review Type, Use time, and actives before saving.';
      } else {
        _onlinePrefillSummary =
            'Prefilled from ${picked.sourceName} (no ingredients listed). Review Type, Use time, and actives before saving.';
      }
    });
  }

  Future<bool> _ensureGeminiConsent() async {
    final online = ref.read(onlineFeaturesProvider);
    final settings = ref.read(geminiSettingsProvider);
    if (!online || !settings.enabled || !settings.hasKey) return false;
    if (settings.consentAccepted) return true;
    final accepted = await showGeminiConsentDialog(context);
    if (!accepted || !mounted) return false;
    await ref.read(geminiSettingsProvider.notifier).acceptConsent();
    return mounted;
  }

  Future<void> _onExplainIngredients() async {
    if (_geminiBusy) return;
    FocusScope.of(context).unfocus();
    if (!await _ensureGeminiConsent() || !mounted) return;
    final prepared = GeminiSanitizer.prepareExplainInput(_ingredientsText);
    if (prepared.isEmpty) return;

    final confirmed = await showGeminiTextPreviewDialog(
      context,
      input: prepared,
    );
    if (!confirmed || !mounted) return;

    final online = ref.read(onlineFeaturesProvider);
    final settings = ref.read(geminiSettingsProvider);
    if (!online ||
        !settings.enabled ||
        !settings.hasKey ||
        !settings.consentAccepted) {
      return;
    }

    setState(() => _geminiBusy = true);
    List<IngredientExplanation> explanations = const [];
    String? errorMessage;
    try {
      explanations = await ref
          .read(geminiRepositoryProvider)
          .explainIngredients(prepared);
    } on GeminiException catch (e) {
      errorMessage = e.userMessage;
    } catch (_) {
      errorMessage = GeminiApiConfig.serviceUnavailableMessage;
    } finally {
      if (mounted) {
        setState(() => _geminiBusy = false);
      }
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
        ),
        child: IngredientExplainSheet(
          explanations: explanations,
          errorMessage: errorMessage,
        ),
      ),
    );
  }

  Future<void> _onScanLabel() async {
    if (_geminiBusy) return;
    FocusScope.of(context).unfocus();
    if (!await _ensureGeminiConsent() || !mounted) return;

    PreparedLabelImage? prepared;
    try {
      prepared = await ref
          .read(labelImageServiceProvider)
          .pickAndPrepareLabelImage();
    } on GeminiException catch (e) {
      if (mounted) Toast.showErrorToast(message: e.userMessage);
      return;
    } catch (_) {
      if (mounted) {
        Toast.showErrorToast(
          message: 'Could not prepare that image. Try another photo.',
        );
      }
      return;
    }
    if (prepared == null || !mounted) return;

    final confirmed = await showGeminiImagePreviewDialog(
      context,
      image: prepared,
    );
    if (!confirmed || !mounted) return;

    final online = ref.read(onlineFeaturesProvider);
    final settings = ref.read(geminiSettingsProvider);
    if (!online ||
        !settings.enabled ||
        !settings.hasKey ||
        !settings.consentAccepted) {
      return;
    }

    setState(() => _geminiBusy = true);
    ScannedLabelResult? scanned;
    String? errorMessage;
    try {
      scanned = await ref.read(geminiRepositoryProvider).scanLabel(prepared);
    } on GeminiException catch (e) {
      errorMessage = e.userMessage;
    } catch (_) {
      errorMessage = GeminiApiConfig.serviceUnavailableMessage;
    } finally {
      if (mounted) {
        setState(() => _geminiBusy = false);
      }
    }
    if (!mounted) return;

    if (errorMessage != null || scanned == null) {
      Toast.showErrorToast(
        message: errorMessage ?? GeminiApiConfig.serviceUnavailableMessage,
      );
      return;
    }

    final reviewed = await showModalBottomSheet<ScannedLabelResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
        ),
        child: ScanLabelReviewSheet(initialResult: scanned!),
      ),
    );
    if (reviewed == null || !mounted) return;

    setState(() {
      if (reviewed.displayName.isNotEmpty) {
        _controller.text = reviewed.displayName;
        _productNameError = null;
        _showCatalogSuggestions = false;
      }
      _ingredientsText = reviewed.ingredientsText;
      if (reviewed.ingredientsText.isNotEmpty) {
        final parsed = _parseAndApplyIngredients(
          reviewed.ingredientsText,
          replaceExisting: true,
        );
        final count = parsed.detectedActives.length;
        final activeText = count == 0
            ? 'no tracked actives detected'
            : '$count active${count == 1 ? '' : 's'} detected';
        _onlinePrefillSummary =
            'Prefilled from label scan ($activeText). Review Type, Use time, and actives before saving.';
      } else {
        _onlinePrefillSummary =
            'Prefilled from label scan (no ingredients extracted). Review Type, Use time, and actives before saving.';
      }
    });
  }

  Future<void> _onSave() async {
    final nameOk = _validateProductName(_controller.text);
    final priceOk = _validatePrice(_priceController.text);
    if (_isSaving || !nameOk || !priceOk) {
      return;
    }
    _isSaving = true;

    try {
      final notifier = ref.read(skinCareProductProvider.notifier);
      final trimmedName = _controller.text.trim();
      final priceCents =
          SkinCareProduct.tryParsePriceInput(_priceController.text);
      final reminder = _expiryDate != null ? _expiryReminder : null;
      if (reminder != null && !isReminderValid(reminder, _expiryDate)) {
        return;
      }

      bool notificationsAllowed = true;
      if (reminder != null) {
        notificationsAllowed = await ref
            .read(notificationServiceProvider)
            .requestNotificationPermission();
      }

      final bool saved;
      final noteText = _noteController.text;
      final concentrationText = _concentrationController.text;
      final parsedVolume = int.tryParse(_volumeController.text.trim());
      final volumeMl = parsedVolume != null &&
              SkinCareProduct.isValidVolumeMl(parsedVolume)
          ? parsedVolume
          : null;
      if (_isEditing) {
        final updated = SkinCareProduct(
          id: widget.product!.id,
          name: trimmedName,
          type: _selectedType,
          useTime: _selectedUseTime,
          actives: _selectedActives,
          openedDate: _openedDate,
          expiryDate: _expiryDate,
          expiryReminder: reminder,
          note: noteText,
          rating: _rating,
          waitMinutes: _waitMinutes,
          testing: _testing,
          status: _status,
          priceCents: priceCents,
          purchasedOn: _purchasedOn,
          concentration: concentrationText,
          paoMonths: _selectedPaoMonths,
          pinnedWeekdays: _pinnedWeekdays,
          stepOrderLock: _stepOrderLock,
          volumeMl: volumeMl,
          photoPath: _photoPath,
          emptyCount: widget.product!.emptyCount,
          zone: _selectedZone,
        );
        saved = await notifier.updateProduct(updated);
      } else {
        final existingIds = ref.read(skinCareProductProvider).map((p) => p.id);
        final created = SkinCareProduct(
          id: SkinCareProduct.generateId(existingIds: existingIds),
          name: trimmedName,
          type: _selectedType,
          useTime: _selectedUseTime,
          actives: _selectedActives,
          openedDate: _openedDate,
          expiryDate: _expiryDate,
          expiryReminder: reminder,
          note: noteText,
          rating: _rating,
          waitMinutes: _waitMinutes,
          testing: _testing,
          status: _status,
          priceCents: priceCents,
          purchasedOn: _purchasedOn,
          concentration: concentrationText,
          paoMonths: _selectedPaoMonths,
          pinnedWeekdays: _pinnedWeekdays,
          stepOrderLock: _stepOrderLock,
          volumeMl: volumeMl,
          photoPath: _photoPath,
          zone: _selectedZone,
        );
        saved = await notifier.addProduct(created);
      }

      if (!saved) {
        Toast.showSaveErrorToast();
        return;
      }
      _savedSuccessfully = true;

      if (!mounted) return;
      Navigator.of(context).pop();
      if (!notificationsAllowed) {
        Toast.showWarningToast(
          message: 'Reminders will not appear until notifications are allowed.',
        );
      }
    } finally {
      _isSaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onlineFeatures = ref.watch(onlineFeaturesProvider);
    final geminiSettings = ref.watch(geminiSettingsProvider);
    final geminiAvailable =
        onlineFeatures && geminiSettings.enabled && geminiSettings.hasKey;
    final currencyLabel = ref.watch(currencyLabelProvider);
    final avoidList = ref.watch(avoidListProvider);
    final avoidMatchLine = AvoidListRules.formatMatchLine(
      AvoidListRules.findMatches(
        avoidList: avoidList,
        name: _controller.text,
        note: _noteController.text,
      ),
    );
    final chipBg =
        isDark ? Palette.darkGrey.withValues(alpha: 0.25) : Palette.borderColor;
    final selectedBg = Palette.primaryColor.withValues(alpha: 0.18);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(
            _isEditing ? "Edit product" : "Add product",
            fontWeight: w600,
            fontSize: kfsMedium,
          ).padding(vertical: 16.h),
          if (_geminiBusy)
            const LinearProgressIndicator(minHeight: 2).padding(bottom: 8.h),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.w,
                      runSpacing: 4.h,
                      children: [
                        TextWidget(
                          "Product name",
                          fontWeight: w500,
                          fontSize: kfsTiny,
                        ),
                        if (onlineFeatures)
                          Wrap(
                            spacing: 4.w,
                            runSpacing: 4.h,
                            children: [
                              TextButton.icon(
                                onPressed: _openOnlineLookupSheet,
                                icon: const Icon(Icons.search, size: 16),
                                label: const Text('Find online'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Palette.primaryColor,
                                  padding:
                                      EdgeInsets.symmetric(horizontal: 6.w),
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              if (geminiAvailable)
                                TextButton.icon(
                                  key: const Key('scan_label_button'),
                                  onPressed:
                                      _geminiBusy ? null : _onScanLabel,
                                  icon: const Icon(
                                    Icons.document_scanner_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Scan label'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Palette.primaryColor,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6.w,
                                    ),
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ).padding(bottom: 6.h),
                  if (_onlinePrefillSummary != null)
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 10.h),
                      padding: EdgeInsets.all(10.h),
                      decoration: BoxDecoration(
                        color: Palette.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: TextWidget(
                        _onlinePrefillSummary!,
                        fontSize: kfsVeryTiny,
                        fontWeight: w400,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                    ),
                  TextFieldWidget(
                    textController: _controller,
                    hintText: "Product name",
                    maxLines: 1,
                    onChanged: (value) {
                      if (_productNameError != null) {
                        _validateProductName(value);
                      }
                      setState(() {
                        _showCatalogSuggestions = value.trim().length >= 2;
                      });
                    },
                    errorText: _productNameError,
                  ).padding(bottom: _showCatalogSuggestions ? 6.h : 14.h),
                  if (_showCatalogSuggestions)
                    Builder(
                      builder: (_) {
                        final suggestions = ProductCatalog.search(
                          _controller.text,
                          limit: 4,
                        );
                        if (suggestions.isEmpty) {
                          return 8.h.verticalSpace;
                        }
                        return Container(
                          margin: EdgeInsets.only(bottom: 14.h),
                          decoration: BoxDecoration(
                            color: isDark ? Palette.grey : Palette.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Palette.darkGrey
                                  : Palette.borderColor,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < suggestions.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    color: isDark
                                        ? Palette.darkGrey
                                        : Palette.borderColor,
                                  ),
                                InkWell(
                                  onTap: () {
                                    final pick = suggestions[i];
                                    setState(() {
                                      _controller.text = pick.displayName;
                                      _selectedType = pick.type;
                                      _selectedUseTime = pick.useTime;
                                      _selectedActives =
                                          Set<ActiveIngredient>.from(
                                        pick.actives,
                                      );
                                      if (pick.volumeMl != null) {
                                        _volumeController.text =
                                            '${pick.volumeMl}';
                                      }
                                      _productNameError = null;
                                      _showCatalogSuggestions = false;
                                    });
                                    FocusScope.of(context).unfocus();
                                  },
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12.w,
                                      vertical: 8.h,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              TextWidget(
                                                suggestions[i].displayName,
                                                fontSize: kfsVeryTiny,
                                                fontWeight: w600,
                                                textColor: isDark
                                                    ? Colors.white
                                                    : Palette.text2,
                                              ),
                                              TextWidget(
                                                suggestions[i].subtitle,
                                                fontSize: 11,
                                                fontWeight: w400,
                                                textColor: isDark
                                                    ? Colors.white70
                                                    : Palette.text1,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.north_west,
                                          size: 16,
                                          color: Palette.primaryColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  TextWidget(
                    "Type",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: ProductType.values.map((type) {
                      final isSelected = _selectedType == type;
                      return ChoiceChip(
                        label: TextWidget(
                          type.label,
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w400,
                          textColor: isSelected
                              ? Palette.primaryColor
                              : (isDark ? Colors.white : Palette.text2),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        backgroundColor: chipBg,
                        selectedColor: selectedBg,
                        side: BorderSide(
                          color: isSelected
                              ? Palette.primaryColor
                              : Colors.transparent,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selectedType = type;
                          });
                        },
                      );
                    }).toList(),
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Zone",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: BodyZone.values.map((zone) {
                      final isSelected = _selectedZone == zone;
                      return ChoiceChip(
                        label: TextWidget(
                          zone.label,
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w400,
                          textColor: isSelected
                              ? Palette.primaryColor
                              : (isDark ? Colors.white : Palette.text2),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        backgroundColor: chipBg,
                        selectedColor: selectedBg,
                        side: BorderSide(
                          color: isSelected
                              ? Palette.primaryColor
                              : Colors.transparent,
                        ),
                        onSelected: (_) {
                          setState(() => _selectedZone = zone);
                        },
                      );
                    }).toList(),
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Product photo (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_photoPath != null && File(_photoPath!).existsSync())
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_photoPath!),
                            width: 48,
                            height: 48,
                            cacheWidth: (48 *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const PhotoUnavailablePlaceholder(
                              compact: true,
                            ),
                          ),
                        )
                      else if (_photoPath != null)
                        const PhotoUnavailablePlaceholder(compact: true),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await FilePicker.pickFile(
                            type: FileType.image,
                          );
                          final path = picked?.path;
                          if (path == null) return;
                          final savedPath =
                              await _photoStorage.importPickedPhoto(path);
                          if (savedPath == null) {
                            if (mounted) {
                              Toast.showWarningToast(
                                message:
                                    'Could not save that photo. Try another image.',
                              );
                            }
                            return;
                          }
                          final previous = _photoPath;
                          if (previous != null &&
                              _stagedPhotoPaths.contains(previous)) {
                            _stagedPhotoPaths.remove(previous);
                            unawaited(_photoStorage.deleteIfManaged(previous));
                          }
                          _stagedPhotoPaths.add(savedPath);
                          if (mounted) {
                            setState(() => _photoPath = savedPath);
                          }
                        },
                        icon: const Icon(Icons.photo_outlined, size: 18),
                        label: Text(
                          _photoPath == null ? 'Choose photo' : 'Change photo',
                        ),
                      ),
                      if (_photoPath != null)
                        TextButton(
                          onPressed: () {
                            final current = _photoPath;
                            if (current != null &&
                                _stagedPhotoPaths.contains(current)) {
                              _stagedPhotoPaths.remove(current);
                              unawaited(
                                _photoStorage.deleteIfManaged(current),
                              );
                            }
                            setState(() => _photoPath = null);
                          },
                          child: const Text('Remove'),
                        ),
                    ],
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Use time",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<UseTime>(
                      showSelectedIcon: false,
                      segments: UseTime.values
                          .map(
                            (time) => ButtonSegment<UseTime>(
                              value: time,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  time.label,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: Assets.poppins,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      selected: {_selectedUseTime},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          setState(() {
                            _selectedUseTime = selection.first;
                          });
                        }
                      },
                      style: ButtonStyle(
                        padding: WidgetStateProperty.all(
                          EdgeInsets.symmetric(horizontal: 6.w),
                        ),
                        backgroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Palette.primaryColor;
                          }
                          return Colors.transparent;
                        }),
                        foregroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.white;
                          }
                          return isDark ? Colors.white : Palette.text2;
                        }),
                        side: WidgetStateProperty.all(
                          BorderSide(
                            color: isDark
                                ? Palette.darkGrey
                                : const Color(0xffE0E0E0),
                          ),
                        ),
                      ),
                    ),
                  ).padding(bottom: 14.h),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8.w,
                    runSpacing: 4.h,
                    children: [
                      TextWidget(
                        "Active ingredients",
                        fontWeight: w500,
                        fontSize: kfsTiny,
                      ),
                      Wrap(
                        spacing: 4.w,
                        runSpacing: 4.h,
                        children: [
                          TextButton.icon(
                            onPressed: _openPasteIngredientsDialog,
                            icon: const Icon(Icons.content_paste, size: 16),
                            label: const Text('Paste ingredients'),
                            style: TextButton.styleFrom(
                              foregroundColor: Palette.primaryColor,
                              padding: EdgeInsets.symmetric(horizontal: 6.w),
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          if (geminiAvailable &&
                              _ingredientsText.trim().isNotEmpty)
                            TextButton.icon(
                              key: const Key('explain_ingredients_button'),
                              onPressed:
                                  _geminiBusy ? null : _onExplainIngredients,
                              icon: const Icon(Icons.auto_awesome_outlined,
                                  size: 16),
                              label: const Text('Explain ingredients'),
                              style: TextButton.styleFrom(
                                foregroundColor: Palette.primaryColor,
                                padding: EdgeInsets.symmetric(horizontal: 6.w),
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: ActiveIngredient.values.map((active) {
                      final isSelected = _selectedActives.contains(active);
                      return FilterChip(
                        label: TextWidget(
                          active.label,
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w400,
                          textColor: isSelected
                              ? Palette.primaryColor
                              : (isDark ? Colors.white : Palette.text2),
                        ),
                        selected: isSelected,
                        checkmarkColor: Palette.primaryColor,
                        backgroundColor: chipBg,
                        selectedColor: selectedBg,
                        side: BorderSide(
                          color: isSelected
                              ? Palette.primaryColor
                              : Colors.transparent,
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedActives.add(active);
                            } else {
                              _selectedActives.remove(active);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ).padding(bottom: 6.h),
                  const TextWidget(
                    'Tick every active listed on the label.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: Palette.text1,
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Active concentration (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  TextFieldWidget(
                    textController: _concentrationController,
                    hintText: "e.g. 0.5%, 10%",
                    minLines: 1,
                    maxLines: 1,
                    maxLength: SkinCareProduct.maxConcentrationLength,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                    ],
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Volume in ml/g (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  TextFieldWidget(
                    textController: _volumeController,
                    hintText: "e.g. 50 (for carry-on travel check)",
                    minLines: 1,
                    maxLines: 1,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Note (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  TextFieldWidget(
                    textController: _noteController,
                    hintText: "e.g. wait 2 min, pea-sized amount",
                    minLines: 1,
                    maxLines: 2,
                    maxLength: SkinCareProduct.maxNoteLength,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                    ],
                    onChanged: (_) {
                      if (avoidList.isNotEmpty) {
                        setState(() {});
                      }
                    },
                  ).padding(bottom: avoidMatchLine != null ? 6.h : 14.h),
                  if (avoidMatchLine != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: isDark ? Colors.white70 : Palette.text1,
                          ),
                        ),
                        6.w.horizontalSpace,
                        Expanded(
                          child: TextWidget(
                            avoidMatchLine,
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: isDark ? Colors.white70 : Palette.text1,
                          ),
                        ),
                      ],
                    ).padding(bottom: 14.h),
                  TextWidget(
                    "Wait time (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8.w,
                    runSpacing: 4.h,
                    children: [
                      IconButton(
                        tooltip: 'Decrease wait time',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          Icons.remove_circle_outline,
                          color: _waitMinutes > SkinCareProduct.minWaitMinutes
                              ? Palette.primaryColor
                              : Palette.text1.withValues(alpha: 0.4),
                        ),
                        onPressed:
                            _waitMinutes > SkinCareProduct.minWaitMinutes
                                ? () {
                                    setState(() {
                                      _waitMinutes -= 1;
                                    });
                                  }
                                : null,
                      ),
                      TextWidget(
                        _waitMinutes == 0
                            ? 'None'
                            : '$_waitMinutes min',
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                      IconButton(
                        tooltip: 'Increase wait time',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          Icons.add_circle_outline,
                          color: _waitMinutes < SkinCareProduct.maxWaitMinutes
                              ? Palette.primaryColor
                              : Palette.text1.withValues(alpha: 0.4),
                        ),
                        onPressed:
                            _waitMinutes < SkinCareProduct.maxWaitMinutes
                                ? () {
                                    setState(() {
                                      _waitMinutes += 1;
                                    });
                                  }
                                : null,
                      ),
                    ],
                  ).padding(bottom: 6.h),
                  const TextWidget(
                    'Optional 0-10 min wait timer shown on Today.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: Palette.text1,
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Rating (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 2.w,
                    runSpacing: 4.h,
                    children: [
                      for (var star = SkinCareProduct.minRating;
                          star <= SkinCareProduct.maxRating;
                          star++)
                        IconButton(
                          tooltip: _rating == star
                              ? 'Clear rating'
                              : 'Rate $star of ${SkinCareProduct.maxRating}',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            star <= (_rating ?? 0)
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 26,
                            color: star <= (_rating ?? 0)
                                ? Palette.primaryColor
                                : (isDark ? Colors.white54 : Palette.text1),
                          ),
                          onPressed: () {
                            setState(() {
                              _rating = _rating == star ? null : star;
                            });
                          },
                        ),
                      if (_rating != null) ...[
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4.w),
                          child: TextWidget(
                            '$_rating/${SkinCareProduct.maxRating}',
                            fontSize: kfsVeryTiny,
                            fontWeight: w600,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _rating = null;
                            });
                          },
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: EdgeInsets.symmetric(horizontal: 8.w),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Clear'),
                        ),
                      ],
                    ],
                  ).padding(bottom: 14.h),
                  MergeSemantics(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        setState(() {
                          _testing = !_testing;
                        });
                      },
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 4.h),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(
                                    'Trying this product',
                                    fontWeight: w500,
                                    fontSize: kfsTiny,
                                    textColor:
                                        isDark ? Colors.white : Palette.text2,
                                  ),
                                  2.h.verticalSpace,
                                  TextWidget(
                                    'Shows a Testing tag on your shelf.',
                                    fontSize: kfsVeryTiny,
                                    fontWeight: w400,
                                    textColor: isDark
                                        ? Colors.white70
                                        : Palette.text1,
                                  ),
                                ],
                              ),
                            ),
                            8.w.horizontalSpace,
                            Switch(
                              value: _testing,
                              onChanged: (value) {
                                setState(() {
                                  _testing = value;
                                });
                              },
                              activeTrackColor: Palette.primaryColor,
                              activeThumbColor: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Status",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: ProductStatus.values.map((status) {
                      final isSelected = _status == status;
                      return ChoiceChip(
                        label: TextWidget(
                          status.label,
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w400,
                          textColor: isSelected
                              ? Palette.primaryColor
                              : (isDark ? Colors.white : Palette.text2),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        backgroundColor: chipBg,
                        selectedColor: selectedBg,
                        side: BorderSide(
                          color: isSelected
                              ? Palette.primaryColor
                              : Colors.transparent,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _status = status;
                          });
                        },
                      );
                    }).toList(),
                  ).padding(bottom: 6.h),
                  const TextWidget(
                    'Display and shelf filter only. Does not change your routine.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: Palette.text1,
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Pin to weekdays (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      for (final entry in const [
                        (1, 'Mon'),
                        (2, 'Tue'),
                        (3, 'Wed'),
                        (4, 'Thu'),
                        (5, 'Fri'),
                        (6, 'Sat'),
                        (7, 'Sun'),
                      ])
                        FilterChip(
                          label: TextWidget(
                            entry.$2,
                            fontSize: kfsVeryTiny,
                            fontWeight: _pinnedWeekdays.contains(entry.$1)
                                ? w600
                                : w400,
                            textColor: _pinnedWeekdays.contains(entry.$1)
                                ? Palette.primaryColor
                                : (isDark ? Colors.white : Palette.text2),
                          ),
                          selected: _pinnedWeekdays.contains(entry.$1),
                          showCheckmark: false,
                          backgroundColor: chipBg,
                          selectedColor: selectedBg,
                          side: BorderSide(
                            color: _pinnedWeekdays.contains(entry.$1)
                                ? Palette.primaryColor
                                : Colors.transparent,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _pinnedWeekdays.add(entry.$1);
                              } else {
                                _pinnedWeekdays.remove(entry.$1);
                              }
                            });
                          },
                        ),
                    ],
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Step order lock (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Decrease step order',
                        onPressed: _stepOrderLock == null
                            ? null
                            : () {
                                setState(() {
                                  _stepOrderLock = _stepOrderLock! <= 1
                                      ? null
                                      : _stepOrderLock! - 1;
                                });
                              },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      TextWidget(
                        _stepOrderLock == null
                            ? 'Auto'
                            : 'Step #$_stepOrderLock',
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                      IconButton(
                        tooltip: 'Increase step order',
                        onPressed: _stepOrderLock != null &&
                                _stepOrderLock! >=
                                    SkinCareProduct.maxStepOrderLock
                            ? null
                            : () {
                                setState(() {
                                  _stepOrderLock = (_stepOrderLock ?? 0) + 1;
                                });
                              },
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Price (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  TextFieldWidget(
                    textController: _priceController,
                    hintText: "e.g. 49.90 ($currencyLabel)",
                    maxLines: 1,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    onChanged: (value) {
                      if (_priceError != null) {
                        _validatePrice(value);
                      }
                    },
                    errorText: _priceError,
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Purchased on (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  CalendarDropdown(
                    text: "Purchased on",
                    date: _purchasedOn,
                    futureOnly: false,
                    onDateSelected: (date) {
                      setState(() {
                        _purchasedOn = DateTime(date.year, date.month, date.day);
                      });
                    },
                    onClear: () {
                      setState(() {
                        _purchasedOn = null;
                      });
                    },
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Opened date (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  CalendarDropdown(
                    text: "Opened date",
                    date: _openedDate,
                    futureOnly: false,
                    onDateSelected: (date) {
                      setState(() {
                        _openedDate = date;
                        if (_selectedPaoMonths != null) {
                          _expiryDate =
                              addMonthsClamped(date, _selectedPaoMonths!);
                          if (!isReminderValid(_expiryReminder, _expiryDate)) {
                            _expiryReminder = null;
                          }
                        }
                      });
                    },
                    onClear: () {
                      setState(() {
                        _openedDate = null;
                        _selectedPaoMonths = null;
                      });
                    },
                  ).padding(bottom: 14.h),
                  TextWidget(
                    "Period after opening (PAO)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: paoMonthChoices.map((months) {
                      final isEnabled = _openedDate != null;
                      final isSelected =
                          isEnabled && _selectedPaoMonths == months;
                      return ChoiceChip(
                        label: TextWidget(
                          '${months}M',
                          fontSize: kfsVeryTiny,
                          fontWeight: isSelected ? w600 : w400,
                          textColor: !isEnabled
                              ? (isDark
                                  ? Colors.white38
                                  : Palette.text1.withValues(alpha: 0.6))
                              : isSelected
                                  ? Palette.primaryColor
                                  : (isDark ? Colors.white : Palette.text2),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        backgroundColor: chipBg,
                        disabledColor: chipBg.withValues(alpha: 0.5),
                        selectedColor: selectedBg,
                        side: BorderSide(
                          color: isSelected
                              ? Palette.primaryColor
                              : Colors.transparent,
                        ),
                        onSelected: !isEnabled
                            ? null
                            : (_) {
                                if (_selectedPaoMonths == months) {
                                  setState(() {
                                    _selectedPaoMonths = null;
                                  });
                                  return;
                                }
                                final nextExpiry =
                                    addMonthsClamped(_openedDate!, months);
                                setState(() {
                                  _selectedPaoMonths = months;
                                  _expiryDate = nextExpiry;
                                  if (_expiryReminder != null &&
                                      !isReminderValid(
                                        _expiryReminder,
                                        nextExpiry,
                                      )) {
                                    _expiryReminder = null;
                                  }
                                });
                              },
                      );
                    }).toList(),
                  ).padding(bottom: _openedDate == null ? 6.h : 14.h),
                  if (_openedDate == null)
                    const TextWidget(
                      'Set the opened date first',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: Palette.text1,
                    ).padding(bottom: 14.h),
                  TextWidget(
                    "Expiry date (optional)",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  CalendarDropdown(
                    text: "Expiration date",
                    date: _expiryDate,
                    futureOnly: false,
                    onDateSelected: (date) {
                      setState(() {
                        _expiryDate = date;
                        _selectedPaoMonths = null;
                        if (_expiryReminder != null &&
                            !isReminderValid(_expiryReminder, date)) {
                          _expiryReminder = null;
                        }
                      });
                    },
                    onClear: () {
                      setState(() {
                        _expiryDate = null;
                        _selectedPaoMonths = null;
                        _expiryReminder = null;
                      });
                    },
                  ).padding(bottom: _selectedPaoMonths != null ? 6.h : 14.h),
                  if (_selectedPaoMonths != null)
                    TextWidget(
                      'Expiry set from opened date + ${_selectedPaoMonths}M. You can change it.',
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: Palette.text1,
                    ).padding(bottom: 14.h),
                  if (_expiryDate != null) ...[
                    TextWidget(
                      "Expiry reminder (optional)",
                      fontWeight: w500,
                      fontSize: kfsTiny,
                    ).padding(bottom: 6.h),
                    DropDownWidget(
                      dropDownList: [
                        _noReminderOption,
                        ExpiryReminder.oneWeekBefore.value,
                        ExpiryReminder.twoWeeksBefore.value,
                        ExpiryReminder.oneMonthBefore.value,
                      ],
                      hintText: "Set reminder",
                      initialValue: _expiryReminder?.value ?? _noReminderOption,
                      onChanged: (v) {
                        if (v == null || v == _noReminderOption) {
                          setState(() {
                            _expiryReminder = null;
                          });
                          return;
                        }
                        final parsed = ExpiryReminder.tryFromJson(v);
                        if (parsed != null &&
                            isReminderValid(parsed, _expiryDate)) {
                          setState(() {
                            _expiryReminder = parsed;
                          });
                        }
                      },
                      onTapped: (_) {},
                    ).padding(bottom: 14.h),
                  ],
                  8.h.verticalSpace,
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h),
            child: Row(
              children: [
                Expanded(
                  child: Button.withBorderLine(
                    text: "Cancel",
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                12.w.horizontalSpace,
                Expanded(
                  child: Button(
                    text: "Save",
                    onTap: _onSave,
                  ),
                ),
              ],
            ),
          ),
        ],
      ).padding(horizontal: 17.w),
    );
  }
}

void showAddProductBottomSheet(
  BuildContext context, {
  SkinCareProduct? product,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(kfsMedium)),
    ),
    builder: (BuildContext sheetContext) {
      final viewInsets = MediaQuery.of(sheetContext).viewInsets;
      final maxSheetHeight = MediaQuery.of(sheetContext).size.height * 0.88;
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: SizedBox(
          height: maxSheetHeight,
          child: AddProductBottomSheet(product: product),
        ),
      );
    },
  );
}

class _PasteIngredientsDialog extends StatefulWidget {
  final String initialText;

  const _PasteIngredientsDialog({required this.initialText});

  @override
  State<_PasteIngredientsDialog> createState() =>
      _PasteIngredientsDialogState();
}

class _PasteIngredientsDialogState extends State<_PasteIngredientsDialog> {
  late final TextEditingController _controller;
  IngredientParseResult? _preview;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    if (widget.initialText.trim().isNotEmpty) {
      _preview = IngredientDictionary.parseIngredientList(widget.initialText);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matched =
        _preview?.matches.where((m) => m.entry != null).toList() ??
            const <IngredientParseMatch>[];
    final unknowns = _preview?.unknownTokens ?? const <String>[];
    return AlertDialog(
      scrollable: true,
      title: const TextWidget(
        'Paste ingredient list',
        fontWeight: w600,
        fontSize: kfsMedium,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'e.g. Aqua, Niacinamide, Salicylic Acid, Retinol',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              setState(() {
                _preview = value.trim().isEmpty
                    ? null
                    : IngredientDictionary.parseIngredientList(value);
              });
            },
          ),
          if (_preview != null) ...[
            10.h.verticalSpace,
            TextWidget(
              matched.isEmpty
                  ? 'No tracked actives matched.'
                  : 'Matched: ${matched.map((m) => '${m.entry!.active.label} (${m.confidence.label})').toSet().join(', ')}',
              fontSize: kfsVeryTiny,
              fontWeight: w500,
            ),
            if (unknowns.isNotEmpty) ...[
              4.h.verticalSpace,
              TextWidget(
                '${unknowns.length} unrecognized ingredient${unknowns.length == 1 ? '' : 's'} (review manually after applying).',
                fontSize: kfsVeryTiny,
                textColor: Palette.text1,
              ),
            ],
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop((
                    rawText: _controller.text.trim(),
                    detected:
                        _preview?.detectedActives ?? const <ActiveIngredient>{},
                  )),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
