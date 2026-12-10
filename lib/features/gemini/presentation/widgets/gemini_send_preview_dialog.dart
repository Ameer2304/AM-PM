import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/domain/gemini_models.dart';

/// Shows the exact ingredient text that will be sent to Google Gemini.
/// Returns `true` only if the user taps **Send**.
Future<bool> showGeminiTextPreviewDialog(
  BuildContext context, {
  required PreparedExplainInput input,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => GeminiSendPreviewDialog.text(input: input),
  );
  return confirmed == true;
}

/// Shows the exact downscaled, EXIF-stripped label JPEG that will be sent to
/// Google Gemini. Returns `true` only if the user taps **Send**.
Future<bool> showGeminiImagePreviewDialog(
  BuildContext context, {
  required PreparedLabelImage image,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => GeminiSendPreviewDialog.image(image: image),
  );
  return confirmed == true;
}

/// Confirmation preview showing exactly what will be sent to Google Gemini.
class GeminiSendPreviewDialog extends StatelessWidget {
  final PreparedExplainInput? textInput;
  final PreparedLabelImage? imageInput;

  const GeminiSendPreviewDialog.text({
    super.key,
    required PreparedExplainInput input,
  })  : textInput = input,
        imageInput = null;

  const GeminiSendPreviewDialog.image({
    super.key,
    required PreparedLabelImage image,
  })  : textInput = null,
        imageInput = image;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final titleColor = isDark ? Colors.white : Palette.text2;
    final bodyColor = isDark ? Colors.white70 : Palette.text1;
    final isImage = imageInput != null;

    return AlertDialog(
      title: TextWidget(
        isImage ? 'Review photo before sending' : 'Review text before sending',
        fontSize: kfsMedium,
        fontWeight: w600,
        textColor: titleColor,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(
              'Exactly this ${isImage ? 'label photo' : 'ingredient list'} will be sent to Google Gemini (${GeminiApiConfig.modelName}) over HTTPS:',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
            10.h.verticalSpace,
            if (textInput != null) ...[
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(10.h),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: TextWidget(
                  textInput!.previewText,
                  fontSize: kfsVeryTiny,
                  fontWeight: w400,
                  textColor: titleColor,
                ),
              ),
              if (textInput!.truncatedCount > 0) ...[
                8.h.verticalSpace,
                TextWidget(
                  'Capped at the first ${GeminiSanitizer.maxExplainIngredients} ingredients (${textInput!.truncatedCount} later ingredient${textInput!.truncatedCount == 1 ? '' : 's'} omitted).',
                  fontSize: kfsVeryTiny,
                  fontWeight: w400,
                  textColor: bodyColor,
                ),
              ],
            ] else if (imageInput != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: Image.memory(
                    imageInput!.jpegBytes,
                    fit: BoxFit.contain,
                    semanticLabel: 'Selected product label photo preview',
                  ),
                ),
              ),
              8.h.verticalSpace,
              TextWidget(
                '${imageInput!.width} × ${imageInput!.height} px · ${(imageInput!.sizeBytes / 1024).ceil()} KB · JPEG re-encoded, EXIF removed',
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: bodyColor,
              ),
            ],
            10.h.verticalSpace,
            TextWidget(
              'No shelf items, routine logs, notes, diary photos, or device IDs are included.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('gemini_preview_cancel_button'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('gemini_preview_send_button'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Send'),
        ),
      ],
    );
  }
}
