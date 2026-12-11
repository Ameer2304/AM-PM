import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/about/diagnostic_logs_view.dart';
import 'package:am_pm/features/about/whats_new.dart';

class AboutView extends StatelessWidget {
  const AboutView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final bullets = whatsNewForVersion(kAppVersion);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.white : Palette.text2,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: TextWidget(
          'About',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          24.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AboutCard(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'AM/PM',
                    fontSize: kfsExtraLarge,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  4.h.verticalSpace,
                  TextWidget(
                    'Version $kAppVersion',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textColor: Palette.primaryColor,
                  ),
                  10.h.verticalSpace,
                  TextWidget(
                    'This app is not medical advice.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white70 : Palette.text2,
                  ),
                ],
              ),
            ),
            16.h.verticalSpace,
            _AboutCard(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    "What's new",
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  10.h.verticalSpace,
                  for (var i = 0; i < bullets.length; i++) ...[
                    if (i > 0) 8.h.verticalSpace,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          '•',
                          fontSize: kfsVeryTiny,
                          fontWeight: w600,
                          textColor: Palette.primaryColor,
                        ),
                        8.w.horizontalSpace,
                        Expanded(
                          child: TextWidget(
                            bullets[i],
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: isDark ? Colors.white70 : Palette.text2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            16.h.verticalSpace,
            _AboutCard(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Privacy',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  10.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Core shelf, routine rules, checklist, reminders, and backups work fully offline with no accounts, no sign-in, no cloud sync, and no telemetry.',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Optional online product lookup (can be turned off in Settings -> Online features) sends only the search text you type to Open Beauty Facts over HTTPS when you tap Search. Nothing runs in the background, and no shelf, log, photo, or note data is sent.',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Optional Gemini assist (requires your own Google AI Studio API key in Settings -> Online features) sends only the ingredient text you choose to explain or the one resized, EXIF-stripped label photo you choose to scan to Google Gemini over HTTPS, only after you confirm a preview. Free-tier requests are subject to Google\'s Gemini API terms. Your key stays in encrypted local storage and is excluded from backups.',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Optional Weather & UV guidance (opt-in in Settings -> Online features) sends only your chosen city name or rounded area coordinates (~1.1 km) to Open-Meteo over HTTPS when you tap Find city or Refresh. No GPS or location permission is used.',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        "All your saved data stays on your device inside the app's private storage.",
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Exported backups and CSV exports are plain, unencrypted files and go wherever you choose to share or save them.',
                    isDark: isDark,
                  ),
                  14.h.verticalSpace,
                  TextWidget(
                    'Permissions used',
                    fontSize: kfsTiny,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Internet: Used only when you tap Search in optional online product lookup or confirm Send in optional Gemini assist (HTTPS only; can be disabled in Settings).',
                    isDark: isDark,
                  ),
                  6.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Notifications: Display Morning/Night routine reminders and product expiry reminders on Android 13+.',
                    isDark: isDark,
                  ),
                  6.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Exact alarms: Deliver routine and expiry notifications at the scheduled local time.',
                    isDark: isDark,
                  ),
                  6.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Vibration: Enable notification vibration on scheduled reminders.',
                    isDark: isDark,
                  ),
                  6.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Boot receiver: Restore pending local alarms after your phone reboots or the app updates.',
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            16.h.verticalSpace,
            _AboutCard(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Data sources & licenses',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  10.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Open Beauty Facts (world.openbeautyfacts.org) — Open Database License (ODbL) v1.0. Optional online product search for names, brands, and ingredient lists.',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Google Gemini API (generativelanguage.googleapis.com) — Optional user-triggered ingredient explanations and label scanning using your own API key (ai.google.dev/gemini-api/terms).',
                    isDark: isDark,
                  ),
                  8.h.verticalSpace,
                  _BulletLine(
                    text:
                        'Open-Meteo (open-meteo.com) — Creative Commons Attribution 4.0 (CC BY 4.0). Optional user-triggered UV index and humidity guidance for a chosen city.',
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            16.h.verticalSpace,
            _AboutCard(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Diagnostics',
                    fontSize: kfsMedium,
                    fontWeight: w600,
                    textColor: isDark ? Colors.white : Palette.text2,
                  ),
                  6.h.verticalSpace,
                  TextWidget(
                    'View local logs from this session for troubleshooting. Nothing is sent over the network.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  10.h.verticalSpace,
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DiagnosticLogsView(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.article_outlined, size: 18),
                    label: const Text('Diagnostic logs'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Palette.primaryColor,
                      side: const BorderSide(color: Palette.primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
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

class _AboutCard extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _AboutCard({
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.h),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: child,
    );
  }
}

class _BulletLine extends StatelessWidget {
  final String text;
  final bool isDark;

  const _BulletLine({
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(
          '•',
          fontSize: kfsVeryTiny,
          fontWeight: w600,
          textColor: Palette.primaryColor,
        ),
        8.w.horizontalSpace,
        Expanded(
          child: TextWidget(
            text,
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text2,
          ),
        ),
      ],
    );
  }
}
