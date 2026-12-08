import 'package:flutter/services.dart';
import 'package:am_pm/cores/cores.dart';

/// Local-only in-app diagnostic log viewer (`AMPM-085`).
/// Displays bounded in-memory session logs from [AppLogger] with level
/// filtering, clipboard copy, and clear actions. Never uploads anything.
class DiagnosticLogsView extends StatefulWidget {
  const DiagnosticLogsView({super.key});

  @override
  State<DiagnosticLogsView> createState() => _DiagnosticLogsViewState();
}

class _DiagnosticLogsViewState extends State<DiagnosticLogsView> {
  DiagnosticLogLevel? _levelFilter;

  List<DiagnosticLogEntry> get _filteredEntries {
    final all = AppLogger.entries.reversed.toList();
    if (_levelFilter == null) return all;
    return [
      for (final e in all)
        if (e.level == _levelFilter) e,
    ];
  }

  Future<void> _copyLogs() async {
    final text = AppLogger.exportPlainText();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic logs copied')),
    );
  }

  void _clearLogs() {
    setState(() {
      AppLogger.clearEntries();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final entries = _filteredEntries;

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
          'Diagnostic logs',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Copy logs',
            icon: Icon(
              Icons.copy_outlined,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: AppLogger.entries.isEmpty ? null : _copyLogs,
          ),
          IconButton(
            tooltip: 'Clear logs',
            icon: Icon(
              Icons.delete_outline,
              color: isDark ? Colors.white : Palette.text2,
            ),
            onPressed: AppLogger.entries.isEmpty ? null : _clearLogs,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                kGlobalPadding,
                12.h,
                kGlobalPadding,
                8.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    'Local session logs only (up to ${AppLogger.maxEntries} entries). Nothing is uploaded.',
                    fontSize: kfsVeryTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                  10.h.verticalSpace,
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _levelFilter == null,
                        onSelected: (_) => setState(() => _levelFilter = null),
                      ),
                      for (final level in DiagnosticLogLevel.values)
                        ChoiceChip(
                          label: Text(level.label),
                          selected: _levelFilter == level,
                          onSelected: (_) =>
                              setState(() => _levelFilter = level),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (entries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kGlobalPadding,
                  ),
                  child: TextWidget(
                    'No diagnostic logs recorded in this session.',
                    fontSize: kfsTiny,
                    fontWeight: w500,
                    textAlign: TextAlign.center,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                kGlobalPadding,
                4.h,
                kGlobalPadding,
                24.h,
              ),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, __) => 8.h.verticalSpace,
                itemBuilder: (_, index) {
                  final entry = entries[index];
                  final levelColor = switch (entry.level) {
                    DiagnosticLogLevel.error => Palette.red,
                    DiagnosticLogLevel.warning =>
                      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                    DiagnosticLogLevel.info => Palette.primaryColor,
                  };
                  return Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(10.h),
                    decoration: BoxDecoration(
                      color: isDark ? Palette.text2 : Palette.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? Palette.darkGrey : Palette.borderColor,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 4.h,
                          children: [
                            TextWidget(
                              entry.level.label.toUpperCase(),
                              fontSize: kfsVeryTiny,
                              fontWeight: w600,
                              textColor: levelColor,
                            ),
                            TextWidget(
                              entry.tag,
                              fontSize: kfsVeryTiny,
                              fontWeight: w600,
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                          ],
                        ),
                        4.h.verticalSpace,
                        TextWidget(
                          entry.message,
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: isDark ? Colors.white70 : Palette.text2,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
