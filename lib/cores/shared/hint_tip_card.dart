import 'package:am_pm/cores/cores.dart';

class HintTipCard extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const HintTipCard({
    super.key,
    required this.message,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(12.w, 10.h, 6.w, 10.h),
      decoration: BoxDecoration(
        color: Palette.primaryColor.withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Palette.primaryColor.withValues(alpha: isDark ? 0.45 : 0.28),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2.h),
            child: const Icon(
              Icons.lightbulb_outline,
              size: 18,
              color: Palette.primaryColor,
            ),
          ),
          10.w.horizontalSpace,
          Expanded(
            child: TextWidget(
              message,
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white : Palette.text2,
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: onDismiss,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.close,
              size: 18,
              color: isDark ? Colors.white70 : Palette.text1,
            ),
          ),
        ],
      ),
    );
  }
}
