import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';

class TrackProductView extends ConsumerWidget {
  const TrackProductView({super.key});

  static const String route = '/track_product';

  Future<void> _confirmDelete(
    BuildContext context,
    ProductNotifier notifier,
    SkinCareProduct product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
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
      await notifier.deleteProduct(product.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(skinCareProductProvider);
    final productsNotifier = ref.read(skinCareProductProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: TextWidget(
          'Shelf',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: products.isEmpty
          ? const Center(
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
            )
          : ListView.builder(
              padding: EdgeInsets.only(top: 8.h, bottom: 88.h),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final product = products[index];
                return _ProductCard(
                  product: product,
                  isDark: isDark,
                  onTap: () => showAddProductBottomSheet(
                    context,
                    product: product,
                  ),
                  onDelete: () =>
                      _confirmDelete(context, productsNotifier, product),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddProductBottomSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final SkinCareProduct product;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ProductCard({
    required this.product,
    required this.isDark,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final formattedExpiry = product.expiryDate != null
        ? DateFormat('d, MMM yyyy').format(product.expiryDate!)
        : null;
    final formattedOpened = product.openedDate != null
        ? DateFormat('d, MMM yyyy').format(product.openedDate!)
        : null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kGlobalPadding)
          .copyWith(top: 12.h),
      decoration: BoxDecoration(
        color: isDark ? Palette.text2 : Palette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Palette.darkGrey : Palette.borderColor,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            product.name,
                            fontSize: kfsMedium,
                            fontWeight: w600,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          2.h.verticalSpace,
                          TextWidget(
                            product.type.label,
                            fontSize: kfsVeryTiny,
                            fontWeight: w500,
                            textColor: Palette.text1,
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
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.more_horiz,
                        color: isDark ? Colors.white70 : Palette.text2,
                      ),
                      onSelected: (value) {
                        if (value == 'edit') {
                          onTap();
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
                              TextWidget(
                                'Edit',
                                fontWeight: w500,
                                textColor:
                                    isDark ? Colors.white : Palette.text2,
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
                              const TextWidget(
                                'Delete',
                                fontWeight: w500,
                                textColor: Palette.red,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (product.actives.isNotEmpty) ...[
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: ActiveIngredient.values
                        .where(product.actives.contains)
                        .map(
                          (active) => _TagChip(
                            label: active.label,
                            backgroundColor: isDark
                                ? Palette.darkGrey.withValues(alpha: 0.35)
                                : Palette.bg2.withValues(alpha: 0.65),
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (formattedOpened != null || formattedExpiry != null) ...[
                  8.h.verticalSpace,
                  Wrap(
                    spacing: 14.w,
                    runSpacing: 4.h,
                    children: [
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
