import 'package:am_pm/cores/cores.dart';

/// Neutral placeholder shown when a stored product or skin diary photo file is
/// missing or unreadable (e.g. after a backup restore on another phone or when
/// an old cached photo was purged).
class PhotoUnavailablePlaceholder extends StatelessWidget {
  final bool compact;

  const PhotoUnavailablePlaceholder({
    super.key,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onSurfaceVariant;
    final bg = scheme.surfaceContainerHighest;

    if (compact) {
      return Semantics(
        label: 'Photo not available',
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.image_not_supported_outlined, size: 16, color: fg),
              6.w.horizontalSpace,
              Flexible(
                child: TextWidget(
                  'Photo not available',
                  fontSize: kfsVeryTiny,
                  fontWeight: w500,
                  textColor: fg,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Photo not available',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 18.h),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_not_supported_outlined, size: 28, color: fg),
            6.h.verticalSpace,
            TextWidget(
              'Photo not available',
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textAlign: TextAlign.center,
              textColor: fg,
            ),
          ],
        ),
      ),
    );
  }
}
