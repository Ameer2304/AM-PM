import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';

class AvoidListView extends ConsumerStatefulWidget {
  const AvoidListView({super.key});

  @override
  ConsumerState<AvoidListView> createState() => _AvoidListViewState();
}

class _AvoidListViewState extends ConsumerState<AvoidListView> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onAdd() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result =
          await ref.read(avoidListProvider.notifier).addEntry(_controller.text);
      if (!mounted) return;
      if (result.error != null) {
        setState(() => _errorText = result.error!.message);
        return;
      }
      if (!result.saved) {
        Toast.showSaveErrorToast();
        return;
      }
      _controller.clear();
      setState(() => _errorText = null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onRemove(String entry) async {
    final ok = await ref.read(avoidListProvider.notifier).removeEntry(entry);
    if (!ok) {
      Toast.showSaveErrorToast();
    }
  }

  Future<void> _onClearAll(int count) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const TextWidget(
          'Clear avoid list?',
          fontWeight: w600,
          fontSize: kfsMedium,
        ),
        content: TextWidget(
          'Remove all $count ${count == 1 ? 'entry' : 'entries'} from your avoid list?',
          fontSize: kfsTiny,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const TextWidget(
              'Clear',
              fontWeight: w600,
              textColor: Palette.red,
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final ok = await ref.read(avoidListProvider.notifier).clearAll();
      if (!ok) {
        Toast.showSaveErrorToast();
      } else if (mounted) {
        setState(() => _errorText = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(avoidListProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final atLimit = entries.length >= maxAvoidListEntries;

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
          'Ingredients to avoid',
          fontSize: kfsExtraLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            kGlobalPadding,
            12.h,
            kGlobalPadding,
            24.h,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                'Entries are matched against product names and notes when adding or editing. Informational only.',
                fontSize: kfsVeryTiny,
                fontWeight: w400,
                textColor: isDark ? Colors.white70 : Palette.text1,
              ),
              12.h.verticalSpace,
              TextFieldWidget(
                textController: _controller,
                hintText: 'e.g. Fragrance, Alcohol denat',
                maxLines: 1,
                maxLength: maxAvoidEntryLength,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                ],
                errorText: _errorText,
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                onSubmit: (_) => _onAdd(),
              ),
              8.h.verticalSpace,
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    ElevatedButton(
                      onPressed: _busy ? null : _onAdd,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Palette.primaryColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(88, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Add'),
                    ),
                    TextWidget(
                      '${entries.length} of $maxAvoidListEntries',
                      fontSize: kfsVeryTiny,
                      fontWeight: w500,
                      textColor: atLimit
                          ? Palette.bg4
                          : (isDark ? Colors.white70 : Palette.text1),
                    ),
                  ],
                ),
              ),
              if (entries.isNotEmpty) ...[
                16.h.verticalSpace,
                for (final entry in entries)
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.only(bottom: 8.h),
                    padding: EdgeInsets.only(
                      left: 14.w,
                      right: 4.w,
                      top: 6.h,
                      bottom: 6.h,
                    ),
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
                    child: Row(
                      children: [
                        Expanded(
                          child: TextWidget(
                            entry,
                            fontSize: kfsTiny,
                            fontWeight: w500,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove $entry',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.close,
                            size: 20,
                            color: isDark ? Colors.white70 : Palette.text1,
                          ),
                          onPressed: () => _onRemove(entry),
                        ),
                      ],
                    ),
                  ),
                8.h.verticalSpace,
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _onClearAll(entries.length),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Palette.red,
                      side: const BorderSide(color: Palette.red),
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Clear avoid list'),
                  ),
                ),
              ] else ...[
                24.h.verticalSpace,
                Center(
                  child: TextWidget(
                    'No ingredients added yet.',
                    fontSize: kfsTiny,
                    fontWeight: w400,
                    textColor: isDark ? Colors.white70 : Palette.text1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
