import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/skin_diary_view.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/track_product_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool throwOnWrite = false;

  _FakeStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) throw StateError('Simulated write failure');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _FakeNotificationService extends LocalNotificationService {
  @override
  Future<void> cancelNotificationById(int id) async {}

  @override
  Future<bool> requestNotificationPermission() async => true;
}

/// Minimal valid JPEG SOI + EOI payload (no EXIF APP1 segment).
final Uint8List _fakeCleanJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);

void main() {
  group('PhotoStorageService (durable storage, deletion, migration, orphans)',
      () {
    late Directory rootDir;
    late Directory photosDir;
    late Directory cacheDir;
    late Directory externalDir;
    late List<({String path, int maxLongSide, int quality})> encodeCalls;
    late PhotoStorageService service;

    setUp(() {
      rootDir = Directory.systemTemp.createTempSync('am_pm_photo_test_');
      photosDir = Directory('${rootDir.path}/files/photos');
      cacheDir = Directory('${rootDir.path}/cache')..createSync(recursive: true);
      externalDir = Directory('${rootDir.path}/external')
        ..createSync(recursive: true);
      encodeCalls = [];
      service = PhotoStorageService(
        photosDirProvider: () async => photosDir,
        cacheDirsProvider: () async => [cacheDir],
        jpegEncoder: (path, {required maxLongSide, required quality}) async {
          encodeCalls.add(
            (path: path, maxLongSide: maxLongSide, quality: quality),
          );
          return _fakeCleanJpeg;
        },
      );
    });

    tearDown(() {
      if (rootDir.existsSync()) {
        rootDir.deleteSync(recursive: true);
      }
    });

    test('importPickedPhoto saves JPEG to durable folder and deletes cache copy',
        () async {
      final cachedFile = File('${cacheDir.path}/picker_temp.jpg')
        ..writeAsBytesSync([1, 2, 3, 4]);

      final durablePath = await service.importPickedPhoto(cachedFile.path);
      expect(durablePath, isNotNull);
      expect(await service.isManagedPhoto(durablePath), isTrue);
      expect(File(durablePath!).existsSync(), isTrue);
      expect(File(durablePath).readAsBytesSync(), _fakeCleanJpeg);
      expect(cachedFile.existsSync(), isFalse);
      expect(encodeCalls, hasLength(1));
      expect(encodeCalls.single.maxLongSide, PhotoStorageService.maxLongSide);
      expect(encodeCalls.single.maxLongSide, 1600);
    });

    test('importPickedPhoto preserves non-cache source file', () async {
      final externalFile = File('${externalDir.path}/gallery_photo.jpg')
        ..writeAsBytesSync([9, 8, 7]);

      final durablePath = await service.importPickedPhoto(externalFile.path);
      expect(durablePath, isNotNull);
      expect(File(durablePath!).existsSync(), isTrue);
      expect(externalFile.existsSync(), isTrue);
    });

    test('deleteIfManaged deletes only unreferenced managed files', () async {
      final cached = File('${cacheDir.path}/a.jpg')..writeAsBytesSync([1, 2]);
      final external = File('${externalDir.path}/keep.jpg')
        ..writeAsBytesSync([3, 4]);
      final durable = (await service.importPickedPhoto(cached.path))!;

      // Refuses to delete outside durable folder.
      expect(await service.deleteIfManaged(external.path), isFalse);
      expect(external.existsSync(), isTrue);

      // Refuses to delete while still referenced.
      expect(
        await service.deleteIfManaged(durable, stillReferenced: [durable]),
        isFalse,
      );
      expect(File(durable).existsSync(), isTrue);

      // Deletes when unreferenced.
      expect(await service.deleteIfManaged(durable), isTrue);
      expect(File(durable).existsSync(), isFalse);
    });

    test('notifiers delete managed photos on delete/update and keep on rollback',
        () async {
      final store = _FakeStore();
      final session = SessionManager(store: store);
      final productNotifier = ProductNotifier(
        session,
        _FakeNotificationService(),
        photoStorage: service,
      );
      final diaryNotifier = SkinDiaryNotifier(session, photoStorage: service);

      final c1 = File('${cacheDir.path}/p1.jpg')..writeAsBytesSync([1]);
      final c2 = File('${cacheDir.path}/p2.jpg')..writeAsBytesSync([2]);
      final c3 = File('${cacheDir.path}/d1.jpg')..writeAsBytesSync([3]);
      final p1 = (await service.importPickedPhoto(c1.path))!;
      final p2 = (await service.importPickedPhoto(c2.path))!;
      final d1 = (await service.importPickedPhoto(c3.path))!;

      final product = SkinCareProduct(
        id: 101,
        name: 'Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
        photoPath: p1,
      );
      expect(await productNotifier.addProduct(product), isTrue);
      expect(
        await diaryNotifier.addEntry(
          SkinDiaryEntry(
            id: 'diary_1',
            date: DateTime(2026, 12, 12),
            photoPath: d1,
          ),
        ),
        isTrue,
      );

      // Replacing product photo deletes p1.
      expect(
        await productNotifier.updateProduct(product.copyWith(photoPath: p2)),
        isTrue,
      );
      expect(File(p1).existsSync(), isFalse);
      expect(File(p2).existsSync(), isTrue);

      // Write failure keeps p2 and d1 intact.
      store.throwOnWrite = true;
      expect(await productNotifier.deleteProduct(101), isFalse);
      expect(await diaryNotifier.deleteEntry('diary_1'), isFalse);
      expect(File(p2).existsSync(), isTrue);
      expect(File(d1).existsSync(), isTrue);

      // Successful delete removes both managed files.
      store.throwOnWrite = false;
      expect(await productNotifier.deleteProduct(101), isTrue);
      expect(await diaryNotifier.deleteEntry('diary_1'), isTrue);
      expect(File(p2).existsSync(), isFalse);
      expect(File(d1).existsSync(), isFalse);
    });

    test('migrateCachePhotos copies existing cache files, clears missing, and is idempotent',
        () async {
      final existingProdCache = File('${cacheDir.path}/old_prod.jpg')
        ..writeAsBytesSync([5, 6]);
      final existingDiaryCache = File('${cacheDir.path}/old_diary.jpg')
        ..writeAsBytesSync([7, 8]);
      final missingProdCache = '${cacheDir.path}/purged_prod.jpg';
      final missingDiaryCache = '${cacheDir.path}/purged_diary.jpg';

      final store = _FakeStore();
      final session = SessionManager(store: store);
      final productNotifier = ProductNotifier(
        session,
        _FakeNotificationService(),
        photoStorage: service,
      );
      final diaryNotifier = SkinDiaryNotifier(session, photoStorage: service);

      await productNotifier.addProduct(
        SkinCareProduct(
          id: 1,
          name: 'Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          photoPath: existingProdCache.path,
        ),
      );
      await productNotifier.addProduct(
        SkinCareProduct(
          id: 2,
          name: 'Missing Photo Serum',
          type: ProductType.serum,
          useTime: UseTime.pm,
          photoPath: missingProdCache,
        ),
      );
      await diaryNotifier.addEntry(
        SkinDiaryEntry(
          id: 'd_ok',
          date: DateTime(2026, 12, 11),
          photoPath: existingDiaryCache.path,
          note: 'Existing cache photo',
        ),
      );
      await diaryNotifier.addEntry(
        SkinDiaryEntry(
          id: 'd_gone',
          date: DateTime(2026, 12, 10),
          photoPath: missingDiaryCache,
        ),
      );

      final first = await service.migrateCachePhotos(
        productPhotoPaths: {
          for (final p in productNotifier.state) p.id: p.photoPath,
        },
        diaryPhotoPaths: {
          for (final e in diaryNotifier.state) e.id: e.photoPath,
        },
        saveProducts: productNotifier.applyPhotoMigration,
        saveDiaryEntries: diaryNotifier.applyPhotoMigration,
      );

      expect(first.succeeded, isTrue);
      expect(first.migratedCount, 2);
      expect(first.clearedMissingCount, 2);

      final migratedProd = productNotifier.state.firstWhere((p) => p.id == 1);
      final clearedProd = productNotifier.state.firstWhere((p) => p.id == 2);
      final migratedDiary =
          diaryNotifier.state.firstWhere((e) => e.id == 'd_ok');
      final clearedDiary =
          diaryNotifier.state.firstWhere((e) => e.id == 'd_gone');

      expect(await service.isManagedPhoto(migratedProd.photoPath), isTrue);
      expect(File(migratedProd.photoPath!).existsSync(), isTrue);
      expect(clearedProd.photoPath, isNull);
      expect(await service.isManagedPhoto(migratedDiary.photoPath), isTrue);
      expect(File(migratedDiary.photoPath!).existsSync(), isTrue);
      expect(clearedDiary.photoPath, isNull);
      expect(existingProdCache.existsSync(), isFalse);
      expect(existingDiaryCache.existsSync(), isFalse);

      // Re-running migration is an idempotent no-op.
      final second = await service.migrateCachePhotos(
        productPhotoPaths: {
          for (final p in productNotifier.state) p.id: p.photoPath,
        },
        diaryPhotoPaths: {
          for (final e in diaryNotifier.state) e.id: e.photoPath,
        },
        saveProducts: productNotifier.applyPhotoMigration,
        saveDiaryEntries: diaryNotifier.applyPhotoMigration,
      );
      expect(second.succeeded, isTrue);
      expect(second.hadChanges, isFalse);
    });

    test('migrateCachePhotos rolls back durable copies if Hive write fails',
        () async {
      final cachedFile = File('${cacheDir.path}/rollback.jpg')
        ..writeAsBytesSync([4, 5, 6]);
      final store = _FakeStore();
      final session = SessionManager(store: store);
      final productNotifier = ProductNotifier(
        session,
        _FakeNotificationService(),
        photoStorage: service,
      );
      await productNotifier.addProduct(
        SkinCareProduct(
          id: 7,
          name: 'Toner',
          type: ProductType.toner,
          useTime: UseTime.both,
          photoPath: cachedFile.path,
        ),
      );

      store.throwOnWrite = true;
      final res = await service.migrateCachePhotos(
        productPhotoPaths: {7: cachedFile.path},
        diaryPhotoPaths: const {},
        saveProducts: productNotifier.applyPhotoMigration,
        saveDiaryEntries: (_) async => true,
      );

      expect(res.succeeded, isFalse);
      expect(productNotifier.state.single.photoPath, cachedFile.path);
      expect(cachedFile.existsSync(), isTrue);
      final leftoverFiles = photosDir.existsSync()
          ? photosDir.listSync().whereType<File>().toList()
          : const <File>[];
      expect(leftoverFiles, isEmpty);
    });

    test('cleanupOrphanPhotos removes only unreferenced durable photos',
        () async {
      photosDir.createSync(recursive: true);
      final kept = File('${photosDir.path}/kept.jpg')..writeAsBytesSync([1]);
      final orphan = File('${photosDir.path}/orphan.jpg')
        ..writeAsBytesSync([2]);
      final tmp = File('${photosDir.path}/inflight.jpg.tmp')
        ..writeAsBytesSync([3]);

      final removed = await service.cleanupOrphanPhotos(
        referencedPaths: [kept.path],
      );
      expect(removed, 1);
      expect(kept.existsSync(), isTrue);
      expect(orphan.existsSync(), isFalse);
      expect(tmp.existsSync(), isTrue);

      // Idempotent on second run.
      expect(
        await service.cleanupOrphanPhotos(referencedPaths: [kept.path]),
        0,
      );
    });
  });

  group('PhotoUnavailablePlaceholder widget tests at textScale 2.0 (light & dark)',
      () {
    Future<void> pumpScaled(
      WidgetTester tester,
      Widget child, {
      required bool dark,
      _FakeStore? store,
    }) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sessionManagerProvider
                .overrideWithValue(SessionManager(store: store ?? _FakeStore())),
            notificationServiceProvider
                .overrideWithValue(_FakeNotificationService()),
          ],
          child: MaterialApp(
            theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
            home: child,
            builder: (context, widget) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(textScaler: const TextScaler.linear(2.0)),
                child: Overlay(
                  initialEntries: [OverlayEntry(builder: (_) => widget!)],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';

      testWidgets(
          'SkinDiaryView, TrackProductView, and AddProductBottomSheet show Photo not available cleanly at 2.0x ($mode)',
          (tester) async {
        final missingPath = '/nonexistent/am_pm_missing_photo.jpg';
        final productWithMissingPhoto = SkinCareProduct(
          id: 55,
          name: 'Barrier Cream',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          photoPath: missingPath,
        );
        final diaryEntries = [
          SkinDiaryEntry(
            id: 'd_missing_path',
            date: DateTime(2026, 12, 12),
            photoPath: missingPath,
            note: 'Restored from backup on new phone',
          ),
          SkinDiaryEntry(
            id: 'd_cleared_photo_only',
            date: DateTime(2026, 12, 11),
            zones: const ['Full face'],
          ),
        ];

        final store = _FakeStore({
          productsStorageKey: jsonEncode([productWithMissingPhoto.toJson()]),
          skinDiaryStorageKey:
              jsonEncode(diaryEntries.map((e) => e.toJson()).toList()),
        });

        await pumpScaled(tester, const SkinDiaryView(), dark: dark, store: store);
        expect(find.text('Photo not available'), findsNWidgets(2));
        expect(tester.takeException(), isNull);

        await pumpScaled(
          tester,
          const TrackProductView(),
          dark: dark,
          store: store,
        );
        expect(find.text('Photo not available'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await pumpScaled(
          tester,
          Scaffold(
            body: AddProductBottomSheet(product: productWithMissingPhoto),
          ),
          dark: dark,
          store: store,
        );
        await tester.scrollUntilVisible(
          find.text('Photo not available'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Photo not available'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
