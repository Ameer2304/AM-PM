import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/ingredient_guide.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/ingredient_notes_notifier.dart';

/// Offline searchable ingredient reference screen grounded in
/// `docs/ROUTINE_RULES.md`, with optional personal notes per entry.
class IngredientGuideView extends ConsumerStatefulWidget {
  const IngredientGuideView({super.key});

  @override
  ConsumerState<IngredientGuideView> createState() =>
      _IngredientGuideViewState();
}

class _IngredientGuideViewState extends ConsumerState<IngredientGuideView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _editNote(
    IngredientGuideEntry entry,
    String? currentNote,
    bool isDark,
  ) async {
    final controller = TextEditingController(text: currentNote ?? '');
    final result = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: isDark ? Palette.text2 : Palette.white,
          title: TextWidget(
            'Note for ${entry.title}',
            fontSize: kfsMedium,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFieldWidget(
                  textController: controller,
                  hintText: 'Your personal note (optional)',
                  minLines: 2,
                  maxLines: 4,
                  maxLength: maxIngredientNoteLength,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            if (currentNote != null && currentNote.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(''),
                child: const Text('Clear'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final ok = await ref
        .read(ingredientNotesProvider.notifier)
        .setNote(entry.id, result);
    if (!ok && mounted) {
      Toast.showSaveErrorToast();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final notes = ref.watch(ingredientNotesProvider);
    final entries = IngredientGuideRules.search(_query, userNotes: notes);
    final textColor = isDark ? Colors.white : Palette.text2;
    final subColor = isDark ? Colors.white70 : Palette.text1;
    final borderColor = isDark ? Palette.darkGrey : Palette.borderColor;
    final cardColor = isDark ? Palette.text2 : Palette.white;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: TextWidget(
          'Ingredient guide',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: textColor,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          kGlobalPadding,
          12.h,
          kGlobalPadding,
          32.h,
        ),
        children: [
          TextFieldWidget(
            textController: _searchController,
            hintText: 'Search ingredients or your notes',
            onChanged: (value) => setState(() => _query = value),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(Icons.close, size: 18, color: subColor),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
          10.h.verticalSpace,
          TextWidget(
            'General guidelines for personal organization only. Not medical or dermatological advice.',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: subColor,
          ),
          14.h.verticalSpace,
          if (entries.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.h),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: TextWidget(
                'No matching guide entries.',
                fontSize: kfsTiny,
                fontWeight: w400,
                textColor: subColor,
              ),
            )
          else
            for (final entry in entries) ...[
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.h),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.w,
                      runSpacing: 4.h,
                      children: [
                        TextWidget(
                          entry.title,
                          fontSize: kfsMedium,
                          fontWeight: w600,
                          textColor: textColor,
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: Palette.primaryColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: TextWidget(
                            entry.whenUsed,
                            fontSize: kfsVeryTiny,
                            fontWeight: w600,
                            textColor: Palette.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    8.h.verticalSpace,
                    TextWidget(
                      entry.ruleSummary,
                      fontSize: kfsVeryTiny,
                      fontWeight: w400,
                      textColor: subColor,
                    ),
                    if (notes[entry.id] != null) ...[
                      10.h.verticalSpace,
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(10.h),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Palette.primaryColor.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextWidget(
                          'Your note: ${notes[entry.id]}',
                          fontSize: kfsVeryTiny,
                          fontWeight: w500,
                          textColor: textColor,
                        ),
                      ),
                    ],
                    6.h.verticalSpace,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            _editNote(entry, notes[entry.id], isDark),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        icon: const Icon(Icons.edit_note, size: 18),
                        label: Text(
                          notes[entry.id] == null ? 'Add note' : 'Edit note',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              12.h.verticalSpace,
            ],
        ],
      ),
    );
  }
}
