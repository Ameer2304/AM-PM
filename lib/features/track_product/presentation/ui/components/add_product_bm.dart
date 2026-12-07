import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/currency_label_notifier.dart';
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

  String? _productNameError;
  String? _priceError;
  bool _isSaving = false;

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
    _selectedType = existing?.type ?? ProductType.serum;
    _selectedUseTime = existing?.useTime ?? UseTime.both;
    _selectedActives = Set<ActiveIngredient>.from(existing?.actives ?? const {});
    _openedDate = existing?.openedDate;
    _expiryDate = existing?.expiryDate;
    _expiryReminder =
        existing?.expiryDate != null ? existing?.expiryReminder : null;
    _rating = existing?.rating;
    _waitMinutes = existing?.waitMinutes ?? 0;
    _testing = existing?.testing ?? false;
    _status = existing?.status ?? ProductStatus.active;
    _purchasedOn = existing?.purchasedOn;
  }

  @override
  void dispose() {
    _controller.dispose();
    _noteController.dispose();
    _priceController.dispose();
    _concentrationController.dispose();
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
        );
        saved = await notifier.addProduct(created);
      }

      if (!saved) {
        Toast.showSaveErrorToast();
        return;
      }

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
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    "Product name",
                    fontWeight: w500,
                    fontSize: kfsTiny,
                  ).padding(bottom: 6.h),
                  TextFieldWidget(
                    textController: _controller,
                    hintText: "Product name",
                    maxLines: 1,
                    onChanged: (value) {
                      if (_productNameError != null) {
                        _validateProductName(value);
                      } else if (avoidList.isNotEmpty) {
                        setState(() {});
                      }
                    },
                    errorText: _productNameError,
                  ).padding(bottom: 14.h),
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
                  TextWidget(
                    "Active ingredients",
                    fontWeight: w500,
                    fontSize: kfsTiny,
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
                        _selectedPaoMonths = null;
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
