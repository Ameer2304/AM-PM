import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';

/// Local-only skin diary timeline with zone tags, notes, and a before/after
/// photo comparison slider (`AMPM-013`).
class SkinDiaryView extends ConsumerWidget {
  const SkinDiaryView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(skinDiaryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final photoEntries = entries
        .where((e) => e.photoPath != null && File(e.photoPath!).existsSync())
        .toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56 + 24 * (textScale - 1.0).clamp(0.0, 1.5),
        title: TextWidget(
          'Skin diary',
          fontSize: kfsLarge,
          fontWeight: w600,
          textColor: isDark ? Colors.white : Palette.text2,
        ),
        actions: [
          if (photoEntries.length >= 2)
            IconButton(
              tooltip: 'Compare before & after',
              icon: Icon(
                Icons.compare,
                color: isDark ? Colors.white : Palette.text2,
              ),
              onPressed: () => _openCompareDialog(
                context,
                photoEntries: photoEntries,
                isDark: isDark,
              ),
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      size: 44,
                      color: isDark ? Colors.white54 : Palette.text1,
                    ),
                    12.h.verticalSpace,
                    TextWidget(
                      'No diary entries yet',
                      fontSize: kfsMedium,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    6.h.verticalSpace,
                    TextWidget(
                      'Save local-only weekly photos, zone tags, and notes. Photos stay on your device.',
                      fontSize: kfsVeryTiny,
                      textAlign: TextAlign.center,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: EdgeInsets.all(kGlobalPadding),
              itemCount: entries.length,
              separatorBuilder: (_, __) => 12.h.verticalSpace,
              itemBuilder: (context, index) {
                final entry = entries[index];
                final hasFile = entry.photoPath != null &&
                    File(entry.photoPath!).existsSync();
                final showMissingPhoto = (entry.photoPath != null && !hasFile) ||
                    (entry.photoPath == null && entry.note.isEmpty);
                final rowCacheWidth = (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context))
                    .round()
                    .clamp(1, PhotoStorageService.maxLongSide);
                return Container(
                  padding: EdgeInsets.all(14.h),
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
                      Row(
                        children: [
                          Expanded(
                            child: TextWidget(
                              DateFormat('EEEE, d MMM yyyy').format(entry.date),
                              fontSize: kfsTiny,
                              fontWeight: w600,
                              textColor: isDark ? Colors.white : Palette.text2,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete entry',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: Palette.red,
                            ),
                            onPressed: () async {
                              final ok = await ref
                                  .read(skinDiaryProvider.notifier)
                                  .deleteEntry(entry.id);
                              if (!ok) Toast.showSaveErrorToast();
                            },
                          ),
                        ],
                      ),
                      if (entry.sortedZones.isNotEmpty) ...[
                        6.h.verticalSpace,
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 6.h,
                          children: [
                            for (final z in entry.sortedZones)
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 3.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Palette.primaryColor
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: TextWidget(
                                  z,
                                  fontSize: 11,
                                  fontWeight: w500,
                                  textColor: Palette.primaryColor,
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (hasFile) ...[
                        10.h.verticalSpace,
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(entry.photoPath!),
                            width: double.infinity,
                            height: 200,
                            cacheWidth: rowCacheWidth,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const PhotoUnavailablePlaceholder(),
                          ),
                        ),
                      ] else if (showMissingPhoto) ...[
                        10.h.verticalSpace,
                        const PhotoUnavailablePlaceholder(),
                      ],
                      if (entry.note.isNotEmpty) ...[
                        8.h.verticalSpace,
                        TextWidget(
                          entry.note,
                          fontSize: kfsVeryTiny,
                          fontWeight: w400,
                          textColor: isDark ? Colors.white70 : Palette.text2,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add diary entry',
        onPressed: () => _openAddEntrySheet(context, ref, isDark),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _openAddEntrySheet(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) {
    final noteController = TextEditingController();
    final photoStorage = ref.read(photoStorageServiceProvider);
    DateTime selectedDate = DateTime.now();
    final selectedZones = <String>{'Full face'};
    String? photoPath;
    bool savedEntry = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                kGlobalPadding,
                16.h,
                kGlobalPadding,
                MediaQuery.of(context).viewInsets.bottom + 20.h,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      'New diary entry',
                      fontSize: kfsMedium,
                      fontWeight: w600,
                      textColor: isDark ? Colors.white : Palette.text2,
                    ),
                    12.h.verticalSpace,
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 4.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextWidget(
                          'Date: ${DateFormat('d MMM yyyy').format(selectedDate)}',
                          fontSize: kfsTiny,
                          fontWeight: w500,
                          textColor: isDark ? Colors.white : Palette.text2,
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setSheetState(() => selectedDate = picked);
                            }
                          },
                          child: const Text('Change date'),
                        ),
                      ],
                    ),
                    8.h.verticalSpace,
                    TextWidget(
                      'Zones',
                      fontSize: kfsTiny,
                      fontWeight: w500,
                      textColor: isDark ? Colors.white70 : Palette.text1,
                    ),
                    6.h.verticalSpace,
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 6.h,
                      children: [
                        for (final z in kSkinDiaryZones)
                          FilterChip(
                            label: Text(z),
                            selected: selectedZones.contains(z),
                            onSelected: (checked) {
                              setSheetState(() {
                                if (checked) {
                                  selectedZones.add(z);
                                } else {
                                  selectedZones.remove(z);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    12.h.verticalSpace,
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (photoPath != null && File(photoPath!).existsSync())
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(photoPath!),
                              width: 52,
                              height: 52,
                              cacheWidth: (52 *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const PhotoUnavailablePlaceholder(
                                compact: true,
                              ),
                            ),
                          )
                        else if (photoPath != null)
                          const PhotoUnavailablePlaceholder(compact: true),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await FilePicker.pickFile(
                              type: FileType.image,
                            );
                            final path = picked?.path;
                            if (path == null) return;
                            final savedPath =
                                await photoStorage.importPickedPhoto(path);
                            if (savedPath == null) {
                              Toast.showWarningToast(
                                message:
                                    'Could not save that photo. Try another image.',
                              );
                              return;
                            }
                            final previous = photoPath;
                            if (previous != null) {
                              unawaited(photoStorage.deleteIfManaged(previous));
                            }
                            if (sheetContext.mounted) {
                              setSheetState(() => photoPath = savedPath);
                            } else {
                              unawaited(
                                photoStorage.deleteIfManaged(savedPath),
                              );
                            }
                          },
                          icon: const Icon(Icons.photo_outlined, size: 18),
                          label: Text(
                            photoPath == null ? 'Add photo' : 'Change photo',
                          ),
                        ),
                        if (photoPath != null)
                          TextButton(
                            onPressed: () {
                              final current = photoPath;
                              if (current != null) {
                                unawaited(
                                  photoStorage.deleteIfManaged(current),
                                );
                              }
                              setSheetState(() => photoPath = null);
                            },
                            child: const Text('Remove'),
                          ),
                      ],
                    ),
                    12.h.verticalSpace,
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      maxLength: SkinDiaryEntry.maxNoteLength,
                      decoration: const InputDecoration(
                        hintText: 'Notes (optional, stays on this device)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    12.h.verticalSpace,
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (photoPath == null &&
                              noteController.text.trim().isEmpty) {
                            Toast.showWarningToast(
                              message: 'Add a photo or a short note first.',
                            );
                            return;
                          }
                          final entry = SkinDiaryEntry(
                            id: 'diary_${DateTime.now().microsecondsSinceEpoch}',
                            date: selectedDate,
                            photoPath: photoPath,
                            zones: selectedZones,
                            note: noteController.text,
                          );
                          final ok = await ref
                              .read(skinDiaryProvider.notifier)
                              .addEntry(entry);
                          if (!ok) {
                            Toast.showSaveErrorToast();
                          } else {
                            savedEntry = true;
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          }
                        },
                        child: const Text('Save entry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      noteController.dispose();
      if (!savedEntry && photoPath != null) {
        unawaited(photoStorage.deleteIfManaged(photoPath));
      }
    });
  }

  void _openCompareDialog(
    BuildContext context, {
    required List<SkinDiaryEntry> photoEntries,
    required bool isDark,
  }) {
    // Default Before = oldest photo, After = newest photo.
    SkinDiaryEntry before = photoEntries.last;
    SkinDiaryEntry after = photoEntries.first;
    double split = 0.5;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final fmt = DateFormat('d MMM yyyy');
          return AlertDialog(
            scrollable: true,
            title: const TextWidget(
              'Before & after',
              fontSize: kfsMedium,
              fontWeight: w600,
            ),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<SkinDiaryEntry>(
                          isExpanded: true,
                          value: before,
                          items: photoEntries
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e,
                                  child: Text(
                                    'Before: ${fmt.format(e.date)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => before = v);
                          },
                        ),
                      ),
                      8.w.horizontalSpace,
                      Expanded(
                        child: DropdownButton<SkinDiaryEntry>(
                          isExpanded: true,
                          value: after,
                          items: photoEntries
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e,
                                  child: Text(
                                    'After: ${fmt.format(e.date)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => after = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  10.h.verticalSpace,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 260,
                      width: double.infinity,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compareCacheWidth =
                              (MediaQuery.sizeOf(context).width *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round()
                                  .clamp(1, PhotoStorageService.maxLongSide);
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                File(after.photoPath!),
                                cacheWidth: compareCacheWidth,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const PhotoUnavailablePlaceholder(),
                              ),
                              ClipRect(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: split,
                                  child: SizedBox(
                                    width: constraints.maxWidth,
                                    height: 260,
                                    child: Image.file(
                                      File(before.photoPath!),
                                      cacheWidth: compareCacheWidth,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const PhotoUnavailablePlaceholder(),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  8.h.verticalSpace,
                  Slider(
                    value: split,
                    onChanged: (v) => setDialogState(() => split = v),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: TextWidget(
                          'Before (${fmt.format(before.date)})',
                          fontSize: 11,
                          textColor: isDark ? Colors.white70 : Palette.text1,
                        ),
                      ),
                      8.w.horizontalSpace,
                      Expanded(
                        child: TextWidget(
                          'After (${fmt.format(after.date)})',
                          fontSize: 11,
                          textAlign: TextAlign.end,
                          textColor: isDark ? Colors.white70 : Palette.text1,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }
}
