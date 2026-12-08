import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/active_rules.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/wishlist_notifier.dart';

/// Offline "What if I buy this?" checker and wishlist screen (`AMPM-057`).
class WishlistCheckerView extends ConsumerStatefulWidget {
  const WishlistCheckerView({super.key});

  @override
  ConsumerState<WishlistCheckerView> createState() =>
      _WishlistCheckerViewState();
}

class _WishlistCheckerViewState extends ConsumerState<WishlistCheckerView> {
  final _nameController = TextEditingController();
  final _ingredientsController = TextEditingController();
  ProductType _type = ProductType.serum;
  UseTime _useTime = UseTime.both;

  @override
  void dispose() {
    _nameController.dispose();
    _ingredientsController.dispose();
    super.dispose();
  }

  Future<void> _saveToWishlist(PurchaseCheckResult result) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Toast.showErrorToast(message: 'Enter a product name first.');
      return;
    }
    final item = WishlistItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      type: _type,
      useTime: _useTime,
      actives: result.effectiveActives,
      ingredientsText: _ingredientsController.text.trim().isEmpty
          ? null
          : _ingredientsController.text.trim(),
    );
    final saved = await ref.read(wishlistProvider.notifier).addItem(item);
    if (!mounted) return;
    if (saved) {
      _nameController.clear();
      _ingredientsController.clear();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to wishlist.')),
      );
    } else {
      Toast.showErrorToast(message: 'Could not save wishlist item.');
    }
  }

  Future<void> _moveToShelf(WishlistItem item) async {
    final added = await ref.read(skinCareProductProvider.notifier).addProduct(
          SkinCareProduct(
            name: item.name,
            type: item.type,
            useTime: item.useTime,
            actives: item.actives,
          ),
        );
    if (added) {
      await ref.read(wishlistProvider.notifier).removeItem(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added "${item.name}" to your shelf.')),
        );
      }
    } else if (mounted) {
      Toast.showErrorToast(message: 'Could not add product to shelf.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final shelf = ref.watch(skinCareProductProvider);
    final avoidList = ref.watch(avoidListProvider);
    final config = ref.watch(routineConfigProvider);
    final wishlist = ref.watch(wishlistProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final hasInput = _nameController.text.trim().isNotEmpty ||
        _ingredientsController.text.trim().isNotEmpty;
    final result = hasInput
        ? PurchaseChecker.check(
            name: _nameController.text,
            type: _type,
            useTime: _useTime,
            shelf: shelf,
            ingredientsText: _ingredientsController.text,
            avoidList: avoidList,
            config: config,
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Buy checker & wishlist',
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
            TextWidget(
              'What if I buy this?',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            4.h.verticalSpace,
            const TextWidget(
              'Check how a product fits your shelf and overlaps with what you already own.',
              fontSize: kfsVeryTiny,
              textColor: Palette.text1,
            ),
            12.h.verticalSpace,
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Product name',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            10.h.verticalSpace,
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: [
                for (final t in ProductType.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            8.h.verticalSpace,
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: [
                for (final u in UseTime.values)
                  ChoiceChip(
                    label: Text(u.label),
                    selected: _useTime == u,
                    onSelected: (_) => setState(() => _useTime = u),
                  ),
              ],
            ),
            10.h.verticalSpace,
            TextField(
              controller: _ingredientsController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Paste ingredient list (optional)',
                hintText: 'e.g. Aqua, Niacinamide, Salicylic Acid',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (result != null) ...[
              14.h.verticalSpace,
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.h),
                decoration: BoxDecoration(
                  color: isDark ? Palette.text2 : Palette.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? Palette.darkGrey : Palette.borderColor,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      result.fitSummary,
                      fontSize: kfsTiny,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    if (result.effectiveActives.isNotEmpty) ...[
                      6.h.verticalSpace,
                      TextWidget(
                        'Detected actives: ${result.effectiveActives.map((a) => a.label).join(', ')}',
                        fontSize: kfsVeryTiny,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                    ],
                    if (result.sameTypeOverlaps.isNotEmpty) ...[
                      6.h.verticalSpace,
                      TextWidget(
                        'Same type on shelf: ${result.sameTypeOverlaps.map((p) => p.name).join(', ')}',
                        fontSize: kfsVeryTiny,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                    ],
                    if (result.sameActiveOverlaps.isNotEmpty) ...[
                      6.h.verticalSpace,
                      TextWidget(
                        'Overlapping actives on shelf: ${result.sameActiveOverlaps.map((p) => p.name).join(', ')}',
                        fontSize: kfsVeryTiny,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                    ],
                    if (result.avoidMatches.isNotEmpty) ...[
                      6.h.verticalSpace,
                      TextWidget(
                        'Matches your avoid list: ${result.avoidMatches.join(', ')}',
                        fontSize: kfsVeryTiny,
                        fontWeight: w600,
                        textColor: Palette.red,
                      ),
                    ],
                    if (result.interactionNotices.isNotEmpty) ...[
                      6.h.verticalSpace,
                      for (final n in result.interactionNotices.take(3))
                        TextWidget(
                          '${n.level.label}: ${n.title}',
                          fontSize: kfsVeryTiny,
                          textColor: n.level == ActiveRuleLevel.block
                              ? Palette.red
                              : (isDark ? Colors.white70 : Palette.text1),
                        ),
                    ],
                    10.h.verticalSpace,
                    OutlinedButton.icon(
                      onPressed: () => _saveToWishlist(result),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text('Save to wishlist'),
                    ),
                  ],
                ),
              ),
            ],
            20.h.verticalSpace,
            TextWidget(
              'Wishlist (${wishlist.length})',
              fontSize: kfsMedium,
              fontWeight: w600,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
            8.h.verticalSpace,
            if (wishlist.isEmpty)
              const TextWidget(
                'No saved wishlist items yet.',
                fontSize: kfsTiny,
                textColor: Palette.text1,
              )
            else
              for (final item in wishlist)
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.only(bottom: 10.h),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        item.name,
                        fontSize: kfsTiny,
                        fontWeight: w600,
                        textColor: isDark ? Colors.white : Palette.text2,
                      ),
                      2.h.verticalSpace,
                      TextWidget(
                        '${item.type.label} · ${item.useTime.label}${item.actives.isEmpty ? '' : ' · ${item.actives.map((a) => a.label).join(', ')}'}',
                        fontSize: kfsVeryTiny,
                        textColor: isDark ? Colors.white70 : Palette.text1,
                      ),
                      8.h.verticalSpace,
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 6.h,
                        children: [
                          OutlinedButton(
                            onPressed: () => _moveToShelf(item),
                            child: const Text('Move to shelf'),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(wishlistProvider.notifier)
                                .removeItem(item.id),
                            child: const Text('Remove'),
                          ),
                        ],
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
