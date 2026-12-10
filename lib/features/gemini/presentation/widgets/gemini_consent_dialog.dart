import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';

/// First-use consent dialog shown once before any Gemini preview/request (`AMPM-018`).
///
/// Explains in plain language what is sent to Google, when, and honestly
/// summarizes Google's current free-tier ("Unpaid Services") terms from
/// `https://ai.google.dev/gemini-api/terms`. Returns `true` only if the user
/// explicitly taps **Continue**.
Future<bool> showGeminiConsentDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => const GeminiConsentDialog(),
  );
  return result == true;
}

class GeminiConsentDialog extends StatelessWidget {
  const GeminiConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bodyColor = isDark ? Colors.white70 : Palette.text1;
    final titleColor = isDark ? Colors.white : Palette.text2;

    return AlertDialog(
      title: TextWidget(
        'Before using Gemini assist',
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
              'What is sent to Google',
              fontSize: kfsTiny,
              fontWeight: w600,
              textColor: titleColor,
            ),
            4.h.verticalSpace,
            TextWidget(
              'Only the ingredient text you ask to explain, or the one product label photo you choose to scan (resized and JPEG re-encoded with EXIF metadata removed).',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
            10.h.verticalSpace,
            TextWidget(
              'Never sent',
              fontSize: kfsTiny,
              fontWeight: w600,
              textColor: titleColor,
            ),
            4.h.verticalSpace,
            TextWidget(
              'Skin or diary photos, routine logs, History, notes, prices, shelf contents, stored product photos, and device IDs are never sent.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
            10.h.verticalSpace,
            TextWidget(
              'When it is sent',
              fontSize: kfsTiny,
              fontWeight: w600,
              textColor: titleColor,
            ),
            4.h.verticalSpace,
            TextWidget(
              'Only after you tap a Gemini button, review the exact preview, and tap Send. Nothing is sent automatically or in the background.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
            10.h.verticalSpace,
            TextWidget(
              'Google free-tier terms',
              fontSize: kfsTiny,
              fontWeight: w600,
              textColor: titleColor,
            ),
            4.h.verticalSpace,
            TextWidget(
              'Under Google\'s Gemini API Additional Terms (${GeminiApiConfig.termsUrl}), on the free tier (Unpaid Services) Google uses submitted prompts, images, and responses to improve Google products and machine learning technologies, and human reviewers may read them (disconnected from your account and API key). Do not send sensitive, confidential, or personal information. (EEA, Switzerland, UK, and Cloud-billed Paid accounts use Paid Services terms.)',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: bodyColor,
            ),
            10.h.verticalSpace,
            TextWidget(
              '${GeminiApiConfig.disclaimer}.',
              fontSize: kfsVeryTiny,
              fontWeight: w600,
              textColor: titleColor,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('gemini_consent_cancel_button'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('gemini_consent_continue_button'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
