import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/domain/actives_overview.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/pao_date.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';
import 'package:am_pm/features/track_product/domain/shelf_gap_analyzer.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/currency_label_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/wishlist_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/wishlist_checker_view.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';

enum ShelfSortOption {
  newest('Newest'),
  nameAZ('Name A-Z'),
  type('Type'),
  expirySoonest('Expiry soonest');

  final String label;
  const ShelfSortOption(this.label);
}

class TrackProductView extends ConsumerStatefulWidget {
  const TrackProductView({super.key});

  static const String route = '/track_product';

  @override
  ConsumerState<TrackProductView> createState() => _TrackProductViewState();
}

const String _shelfHintDismissedKey = 'am_pm_hint_shelf_dismissed';

class _TrackProductViewState extends ConsumerState<TrackProductView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  ShelfSortOption _sortOption = ShelfSortOption.newest;
  ProductStatus? _statusFilter;
  bool _showHint = false;
  bool _activesExpanded = false;
  bool _gapsExpanded = false;

  @override
  void initState() {
    super.initState();
    final dismissed =
        ref.read(sessionManagerProvider).getBool(_shelfHintDismissedKey) ??
            false;
    _showHint = !dismissed;
  }

  Future<void> _dismissHint() async {
    setState(() {
      _showHint = false;
    });
    await ref
        .read(sessionManagerProvider)
        .storeBool(_shelfHintDismissedKey, true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SkinCareProduct> _filteredAndSorted(List<SkinCareProduct> products) {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = products.where((p) {
      if (_statusFilter != null && p.status != _statusFilter) {
        return false;
      }
      if (query.isNotEmpty && !p.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    switch (_sortOption) {
      case ShelfSortOption.newest:
        return filtered.reversed.toList();
      case ShelfSortOption.nameAZ:
        filtered.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        return filtered;
      case ShelfSortOption.type:
        filtered.sort((a, b) {
          final byType = a.type.index.compareTo(b.type.index);
          if (byType != 0) return byType;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return filtered;
      case ShelfSortOption.expirySoonest:
        filtered.sort((a, b) {
          final aExp = a.expiryDate;
          final bExp = b.expiryDate;
          if (aExp == null && bExp == null) {
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          }
          if (aExp == null) return 1;
          if (bExp == null) return -1;
          final byDate = aExp.compareTo(bExp);
          if (byDate != 0) return byDate;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return filtered;
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ProductNotifier notifier,
    SkinCareProduct product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const TextWidget(
          'Delete product?',
          fontWeight: w600,
          fontSize: kfsMedium,
        ),
        content: TextWidget(
          'Remove "${product.name}" from your shelf?',
          fontSize: kfsTiny,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const TextWidget(
              'Cancel',
              fontWeight: w500,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const TextWidget(
              'Delete',
              fontWeight: w600,
              textColor: Palette.red,
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final deleted = await notifier.deleteProduct(product.id);
      if (!deleted) {
        Toast.showSaveErrorToast();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(skinCareProductProvider);
    final productsNotifier = ref.read(skinCareProductProvider.notifier);
    final currencyLabel = ref.watch(currencyLabelProvider);
    final plan = ref.watch(routinePlanProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleProducts = _filteredAndSorted(products);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final overview =
        products.isEmpty ? null : activesOverview(products, plan, today);
    final shelfGaps = ShelfGapAnalyzer.analyze(products, today);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Shelf',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Buy checker & wishlist',
            icon: Icon(
              Icons.bookmark_border,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WishlistCheckerView(),
                ),
              );
            },
          ),
        ],
      ),
      body: products.isEmpty
          ? Column(
              children: [
                if (_showHint)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kGlobalPadding,
                    ).copyWith(top: 8.h),
                    child: HintTipCard(
                      message:
                          'Add your products and tick the active ingredients on each one so your routine can avoid clashes',
                      onDismiss: _dismissHint,
                    ),
                  ),
                const Expanded(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: kGlobalPadding),
                      child: TextWidget(
                        'Your shelf is empty.\nTap + to add your first product.',
                        fontSize: kfsTiny,
                        fontWeight: w500,
                        textAlign: TextAlign.center,
                        textColor: Color(0xff999999),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_showHint)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: kGlobalPadding,
                          ).copyWith(top: 8.h),
                          child: HintTipCard(
                            message:
                                'Add your products and tick the active ingredients on each one so your routine can avoid clashes',
                            onDismiss: _dismissHint,
                          ),
                        ),
                      if (overview != null)
                        _ActivesOverviewCard(
                          overview: overview,
                          expanded: _activesExpanded,
                          isDark: isDark,
                          onToggle: () {
                            setState(() {
                              _activesExpanded = !_activesExpanded;
                            });
                          },
                        ),
                      if (shelfGaps.isNotEmpty)
                        _RoutineGapsCard(
                          gaps: shelfGaps,
                          expanded: _gapsExpanded,
                          isDark: isDark,
                          onToggle: () {
                            setState(() {
                              _gapsExpanded = !_gapsExpanded;
                            });
                          },
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: kGlobalPadding,
                        ).copyWith(top: 8.h),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                          style: TextStyle(
                            fontFamily: Assets.poppins,
                            fontSize: kfsTiny.sp,
                            color: isDark ? Colors.white : Palette.text2,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search products',
                            hintStyle: TextStyle(
                              fontFamily: Assets.poppins,
                              fontSize: kfsTiny.sp,
                              color: Palette.text1,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              color: Palette.text1,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(
                                      Icons.clear,
                                      color: Palette.text1,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {
                                        _searchQuery = '';
                                      });
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: isDark ? Palette.text2 : Palette.white,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 10.h,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Palette.darkGrey
                                    : Palette.borderColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Palette.darkGrey
                                    : Palette.borderColor,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Palette.primaryColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      8.h.verticalSpace,
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: kGlobalPadding,
                        ),
                        child: Row(
                          children: [
                            for (var i = 0;
                                i < ShelfSortOption.values.length;
                                i++) ...[
                              if (i > 0) 8.w.horizontalSpace,
                              Builder(
                                builder: (_) {
                                  final option = ShelfSortOption.values[i];
                                  final selected = _sortOption == option;
                                  return ChoiceChip(
                                    label: TextWidget(
                                      option.label,
                                      fontSize: kfsVeryTiny,
                                      fontWeight: selected ? w600 : w500,
                                      textColor: selected
                                          ? Colors.white
                                          : (isDark
                                              ? Colors.white70
                                              : Palette.text2),
                                    ),
                                    selected: selected,
                                    selectedColor: Palette.primaryColor,
                                    backgroundColor: isDark
                                        ? Palette.text2
                                        : Palette.white,
                                    side: BorderSide(
                                      color: selected
                                          ? Palette.primaryColor
                                          : (isDark
                                              ? Palette.darkGrey
                                              : Palette.borderColor),
                                    ),
                                    showCheckmark: false,
                                    onSelected: (_) {
                                      setState(() {
                                        _sortOption = option;
                                      });
                                    },
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      8.h.verticalSpace,
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: kGlobalPadding,
                        ),
                        child: Wrap(
                          spacing: 8.w,
                          runSpacing: 6.h,
                          children: [
                            for (final statusOption in <ProductStatus?>[
                              null,
                              ...ProductStatus.values,
                            ])
                              ChoiceChip(
                                label: TextWidget(
                                  statusOption?.label ?? 'All',
                                  fontSize: kfsVeryTiny,
                                  fontWeight: _statusFilter == statusOption
                                      ? w600
                                      : w500,
                                  textColor: _statusFilter == statusOption
                                      ? Colors.white
                                      : (isDark
                                          ? Colors.white70
                                          : Palette.text2),
                                ),
                                selected: _statusFilter == statusOption,
                                selectedColor: Palette.primaryColor,
                                backgroundColor:
                                    isDark ? Palette.text2 : Palette.white,
                                side: BorderSide(
                                  color: _statusFilter == statusOption
                                      ? Palette.primaryColor
                                      : (isDark
                                          ? Palette.darkGrey
                                          : Palette.borderColor),
                                ),
                                showCheckmark: false,
                                onSelected: (_) {
                                  setState(() {
                                    _statusFilter = statusOption;
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                      4.h.verticalSpace,
                    ],
                  ),
                ),
                if (visibleProducts.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: TextWidget(
                        'No matching products.',
                        fontSize: kfsTiny,
                        fontWeight: w500,
                        textColor: Palette.text1,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.only(top: 4.h, bottom: 88.h),
                    sliver: SliverList.builder(
                      itemCount: visibleProducts.length,
                      itemBuilder: (context, index) {
                        final product = visibleProducts[index];
                        return _ProductCard(
                          product: product,
                          currencyLabel: currencyLabel,
                          today: today,
                          isDark: isDark,
                          onTap: () => showAddProductBottomSheet(
                            context,
                            product: product,
                          ),
                          onEmptyAction: () => _showEmptyQuickActionSheet(
                            context,
                            productsNotifier,
                            product,
                            today,
                            isDark,
                          ),
                          onDelete: () => _confirmDelete(
                            context,
                            productsNotifier,
                            product,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add product',
        onPressed: () => showAddProductBottomSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showEmptyQuickActionSheet(
    BuildContext context,
    ProductNotifier productsNotifier,
    SkinCareProduct product,
    DateTime today,
    bool isDark,
  ) {
    final nextEmpties =
        (product.emptyCount + 1).clamp(0, SkinCareProduct.maxEmptyCount);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? Palette.text2 : Palette.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                'Finished "${product.name}"?',
                fontSize: kfsMedium,
                fontWeight: w600,
                textColor: isDark ? Colors.white : Palette.text2,
              ),
              4.h.verticalSpace,
              TextWidget(
                'Empties recorded so far: ${product.emptyCount}',
                fontSize: kfsVeryTiny,
                textColor: isDark ? Colors.white70 : Palette.text1,
              ),
              12.h.verticalSpace,
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.archive_outlined),
                title: const Text('Mark finished (+1 empty)'),
                subtitle: const Text('Sets status to Finished'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final ok = await productsNotifier.updateProduct(
                    product.copyWith(
                      status: ProductStatus.finished,
                      emptyCount: nextEmpties,
                    ),
                  );
                  if (!ok) Toast.showSaveErrorToast();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bookmark_add_outlined),
                title: const Text('Mark finished & add to wishlist'),
                subtitle: const Text('Archive and save for repurchase'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final ok = await productsNotifier.updateProduct(
                    product.copyWith(
                      status: ProductStatus.finished,
                      emptyCount: nextEmpties,
                    ),
                  );
                  if (!ok) {
                    Toast.showSaveErrorToast();
                    return;
                  }
                  await ref.read(wishlistProvider.notifier).addItem(
                        WishlistItem(
                          id: 'wl_${DateTime.now().microsecondsSinceEpoch}',
                          name: product.name,
                          type: product.type,
                          useTime: product.useTime,
                          actives: product.actives,
                        ),
                      );
                  Toast.showWarningToast(
                    message: 'Marked finished and added to wishlist.',
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.autorenew),
                title: const Text('Swap in unopened spare (+1 empty)'),
                subtitle: const Text('Keep Active and reset opened date to today'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final nextExpiry = product.paoMonths != null
                      ? addMonthsClamped(today, product.paoMonths!)
                      : null;
                  final ok = await productsNotifier.updateProduct(
                    product.copyWith(
                      status: ProductStatus.active,
                      emptyCount: nextEmpties,
                      openedDate: today,
                      expiryDate: nextExpiry,
                      clearExpiryDate: nextExpiry == null,
                    ),
                  );
                  if (!ok) Toast.showSaveErrorToast();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final SkinCareProduct product;
  final String currencyLabel;
  final DateTime today;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onEmptyAction;
  final VoidCallback onDelete;

  const _ProductCard({
    required this.product,
    required this.currencyLabel,
    required this.today,
    required this.isDark,
    required this.onTap,
    required this.onEmptyAction,
    required this.onDelete,
  });

  Widget? _buildExpiryBadge() {
    final expiry = product.expiryDate;
    if (expiry == null) return null;
    final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
    final daysRemaining = expiryDay.difference(today).inDays;

    if (daysRemaining < 0) {
      return _TagChip(
        label: 'Expired',
        backgroundColor: Palette.red.withValues(alpha: 0.14),
        textColor: Palette.red,
        fontWeight: w600,
      );
    }
    if (daysRemaining <= 30) {
      return _TagChip(
        label: 'Expires soon',
        backgroundColor: Palette.bg4.withValues(alpha: 0.16),
        textColor: Palette.bg4,
        fontWeight: w600,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final formattedExpiry = product.expiryDate != null
        ? DateFormat('d, MMM yyyy').format(product.expiryDate!)
        : null;
    final formattedOpened = product.openedDate != null
        ? DateFormat('d, MMM yyyy').format(product.openedDate!)
        : null;
    final formattedPurchased = product.purchasedOn != null
        ? DateFormat('d, MMM yyyy').format(product.purchasedOn!)
        : null;
    final formattedPrice = product.priceCents != null
        ? SkinCareProduct.formatPriceDisplay(
            product.priceCents!,
            currency: currencyLabel,
          )
        : null;
    final expiryBadge = _buildExpiryBadge();

    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kGlobalPadding)
          .copyWith(top: 12.h),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (product.photoPath != null &&
                        File(product.photoPath!).existsSync()) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(product.photoPath!),
                          width: 44,
                          height: 44,
                          cacheWidth:
                              (44 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const PhotoUnavailablePlaceholder(compact: true),
                        ),
                      ),
                      10.w.horizontalSpace,
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.photoPath != null &&
                              !File(product.photoPath!).existsSync()) ...[
                            const PhotoUnavailablePlaceholder(compact: true),
                            6.h.verticalSpace,
                          ],
                          TextWidget(
                            product.name,
                            fontSize: kfsMedium,
                            fontWeight: w600,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          2.h.verticalSpace,
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8.w,
                            runSpacing: 2.h,
                            children: [
                              TextWidget(
                                product.type.label,
                                fontSize: kfsVeryTiny,
                                fontWeight: w500,
                                textColor: Palette.text1,
                              ),
                              if (product.concentration != null)
                                TextWidget(
                                  product.concentration!,
                                  fontSize: kfsVeryTiny,
                                  fontWeight: w500,
                                  textColor: isDark
                                      ? Colors.white70
                                      : Palette.text2,
                                ),
                              if (product.rating != null)
                                Semantics(
                                  label:
                                      'Rated ${product.rating} of ${SkinCareProduct.maxRating}',
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: Palette.primaryColor,
                                      ),
                                      2.w.horizontalSpace,
                                      TextWidget(
                                        '${product.rating}/${SkinCareProduct.maxRating}',
                                        fontSize: kfsVeryTiny,
                                        fontWeight: w600,
                                        textColor: isDark
                                            ? Colors.white70
                                            : Palette.text2,
                                      ),
                                    ],
                                  ),
                                ),
                              if (formattedPrice != null)
                                TextWidget(
                                  formattedPrice,
                                  fontSize: kfsVeryTiny,
                                  fontWeight: w400,
                                  textColor: isDark
                                      ? Colors.white70
                                      : Palette.text1,
                                ),
                              if (product.zone != BodyZone.face)
                                _TagChip(
                                  label: product.zone.label,
                                  backgroundColor:
                                      Palette.primaryColor.withValues(alpha: 0.12),
                                  textColor: Palette.primaryColor,
                                  fontWeight: w500,
                                ),
                              if (product.emptyCount > 0)
                                TextWidget(
                                  'Empties: ${product.emptyCount}',
                                  fontSize: kfsVeryTiny,
                                  fontWeight: w500,
                                  textColor: isDark
                                      ? Colors.white70
                                      : Palette.text1,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    8.w.horizontalSpace,
                    _TagChip(
                      label: product.useTime.chipLabel,
                      backgroundColor:
                          Palette.primaryColor.withValues(alpha: 0.16),
                      textColor: Palette.primaryColor,
                      fontWeight: w600,
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Product options',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.more_horiz,
                        color: isDark ? Colors.white70 : Palette.text2,
                      ),
                      onSelected: (value) async {
                        if (value == 'edit') {
                          onTap();
                        } else if (value == 'empty') {
                          onEmptyAction();
                        } else if (value == 'calendar' &&
                            product.expiryDate != null) {
                          final opened = await HomeWidgetService.instance
                              .addExpiryToCalendar(
                            productName: product.name,
                            expiryDate: product.expiryDate!,
                          );
                          if (!opened) {
                            Toast.showWarningToast(
                              message: 'Could not open calendar app.',
                            );
                          }
                        } else if (value == 'delete') {
                          onDelete();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: isDark ? Colors.white : Palette.text2,
                              ),
                              8.w.horizontalSpace,
                              Flexible(
                                child: TextWidget(
                                  'Edit',
                                  fontWeight: w500,
                                  textColor:
                                      isDark ? Colors.white : Palette.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'empty',
                          child: Row(
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 18,
                                color: isDark ? Colors.white : Palette.text2,
                              ),
                              8.w.horizontalSpace,
                              Flexible(
                                child: TextWidget(
                                  'Empty...',
                                  fontWeight: w500,
                                  textColor:
                                      isDark ? Colors.white : Palette.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (product.expiryDate != null)
                          PopupMenuItem<String>(
                            value: 'calendar',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.event_outlined,
                                  size: 18,
                                  color: isDark ? Colors.white : Palette.text2,
                                ),
                                8.w.horizontalSpace,
                                Flexible(
                                  child: TextWidget(
                                    'Add expiry to calendar',
                                    fontWeight: w500,
                                    textColor:
                                        isDark ? Colors.white : Palette.text2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: Palette.red,
                              ),
                              8.w.horizontalSpace,
                              const Flexible(
                                child: TextWidget(
                                  'Delete',
                                  fontWeight: w500,
                                  textColor: Palette.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (product.actives.isNotEmpty ||
                    expiryBadge != null ||
                    product.testing ||
                    product.status != ProductStatus.active) ...[
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      if (expiryBadge != null) expiryBadge,
                      if (product.status != ProductStatus.active)
                        _TagChip(
                          label: product.status.label,
                          backgroundColor:
                              product.status == ProductStatus.paused
                                  ? Palette.bg4.withValues(alpha: 0.16)
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : Palette.text1.withValues(alpha: 0.14)),
                          textColor: product.status == ProductStatus.paused
                              ? Palette.bg4
                              : (isDark ? Colors.white70 : Palette.text1),
                          fontWeight: w600,
                        ),
                      if (product.testing)
                        _TagChip(
                          label: 'Testing',
                          backgroundColor: (isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF2563EB))
                              .withValues(alpha: isDark ? 0.24 : 0.14),
                          textColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB),
                          fontWeight: w600,
                        ),
                      ...ActiveIngredient.values
                          .where(product.actives.contains)
                          .map(
                            (active) => _TagChip(
                              label: active.label,
                              backgroundColor: isDark
                                  ? Palette.darkGrey.withValues(alpha: 0.35)
                                  : Palette.bg2.withValues(alpha: 0.65),
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                          ),
                    ],
                  ),
                ],
                if (formattedPurchased != null ||
                    formattedOpened != null ||
                    formattedExpiry != null ||
                    product.paoMonths != null) ...[
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 14.w,
                    runSpacing: 4.h,
                    children: [
                      if (formattedPurchased != null)
                        RichTextWidget(
                          text: 'Purchased: ',
                          text2: formattedPurchased,
                          fontSize: kfsVeryTiny,
                          fontSize2: kfsVeryTiny,
                          textColor: Palette.text1,
                          textColor2: isDark ? Colors.white70 : Palette.text2,
                        ),
                      if (formattedOpened != null)
                        RichTextWidget(
                          text: 'Opened: ',
                          text2: formattedOpened,
                          fontSize: kfsVeryTiny,
                          fontSize2: kfsVeryTiny,
                          textColor: Palette.text1,
                          textColor2: isDark ? Colors.white70 : Palette.text2,
                        ),
                      if (formattedExpiry != null)
                        RichTextWidget(
                          text: 'Expires: ',
                          text2: formattedExpiry,
                          fontSize: kfsVeryTiny,
                          fontSize2: kfsVeryTiny,
                          textColor: Palette.text1,
                          textColor2: isDark ? Colors.white70 : Palette.text2,
                        ),
                      if (product.paoMonths != null)
                        RichTextWidget(
                          text: 'PAO: ',
                          text2: '${product.paoMonths}M',
                          fontSize: kfsVeryTiny,
                          fontSize2: kfsVeryTiny,
                          textColor: Palette.text1,
                          textColor2: isDark ? Colors.white70 : Palette.text2,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivesOverviewCard extends StatelessWidget {
  final ActivesOverview overview;
  final bool expanded;
  final bool isDark;
  final VoidCallback onToggle;

  const _ActivesOverviewCard({
    required this.overview,
    required this.expanded,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedSize(
      duration: AmPmMotion.duration(context),
      curve: AmPmMotion.emphasized,
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: kGlobalPadding)
            .copyWith(top: 8.h),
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
            Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                onTap: onToggle,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                  child: Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        size: 20,
                        color: cs.primary,
                      ),
                    8.w.horizontalSpace,
                    Expanded(
                      child: TextWidget(
                        'Actives overview',
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      for (final active in ActiveIngredient.values)
                        _TagChip(
                          label:
                              '${active.label}: ${overview.countsByActive[active] ?? 0}',
                          backgroundColor: (overview.countsByActive[active] ??
                                      0) >
                                  0
                              ? Palette.primaryColor.withValues(alpha: 0.14)
                              : (isDark
                                  ? Palette.darkGrey.withValues(alpha: 0.30)
                                  : Palette.backgroundColor),
                          textColor: (overview.countsByActive[active] ?? 0) > 0
                              ? (isDark ? Colors.white : Palette.text2)
                              : Palette.text1,
                          fontWeight: (overview.countsByActive[active] ?? 0) > 0
                              ? w600
                              : w400,
                        ),
                    ],
                  ),
                  8.h.verticalSpace,
                  TextWidget(
                    'Expired excluded: ${overview.expiredCount}',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  for (final notice in overview.duplicateNotices) ...[
                    6.h.verticalSpace,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Palette.primaryColor,
                          ),
                        ),
                        6.w.horizontalSpace,
                        Expanded(
                          child: TextWidget(
                            notice,
                            fontSize: kfsVeryTiny,
                            fontWeight: w500,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                        ),
                      ],
                    ),
                  ],
                  8.h.verticalSpace,
                  TextWidget(
                    overview.weeklyExposureSummary,
                    fontSize: kfsVeryTiny,
                    fontWeight: w500,
                    textColor: isDark ? Colors.white70 : Palette.text2,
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

class _RoutineGapsCard extends StatelessWidget {
  final List<ShelfGap> gaps;
  final bool expanded;
  final bool isDark;
  final VoidCallback onToggle;

  const _RoutineGapsCard({
    required this.gaps,
    required this.expanded,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    return AnimatedSize(
      duration: AmPmMotion.duration(context),
      curve: AmPmMotion.emphasized,
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: kGlobalPadding)
            .copyWith(top: 8.h),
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
            Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
                onTap: onToggle,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline,
                      size: 20,
                      color: accent,
                    ),
                    8.w.horizontalSpace,
                    Expanded(
                      child: TextWidget(
                        'Routine gaps (${gaps.length})',
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < gaps.length; i++) ...[
                    if (i > 0) 8.h.verticalSpace,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: accent,
                          ),
                        ),
                        6.w.horizontalSpace,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                gaps[i].title,
                                fontSize: kfsVeryTiny,
                                fontWeight: w600,
                                textColor:
                                    isDark ? Colors.white : Palette.text2,
                              ),
                              2.h.verticalSpace,
                              TextWidget(
                                gaps[i].detail,
                                fontSize: kfsVeryTiny,
                                fontWeight: w400,
                                textColor:
                                    isDark ? Colors.white70 : Palette.text1,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final FontWeight fontWeight;

  const _TagChip({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.fontWeight = w500,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextWidget(
        label,
        fontSize: kfsVeryTiny,
        fontWeight: fontWeight,
        textColor: textColor,
      ),
    );
  }
}
