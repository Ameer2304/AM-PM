import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/utils/logger.dart';

const String _photoBridgeChannelName = 'com.example.am_pm/widget';

typedef PhotoJpegEncoder = Future<Uint8List?> Function(
  String sourcePath, {
  required int maxLongSide,
  required int quality,
});

/// Outcome of the startup cache-to-durable photo migration.
class PhotoMigrationResult {
  final int migratedCount;
  final int clearedMissingCount;
  final bool succeeded;

  const PhotoMigrationResult({
    this.migratedCount = 0,
    this.clearedMissingCount = 0,
    this.succeeded = true,
  });

  bool get hadChanges => migratedCount > 0 || clearedMissingCount > 0;
}

/// Manages local-only product and skin diary photos inside the app's durable
/// support directory (`<filesDir>/photos/`), downscaling to <= 1600 px and
/// re-encoding as EXIF-free JPEG.
class PhotoStorageService {
  static const int maxLongSide = 1600;
  static const int jpegQuality = 85;
  static const String photosFolderName = 'photos';
  static const MethodChannel _channel = MethodChannel(_photoBridgeChannelName);

  static int _sequence = 0;

  final Future<Directory?> Function()? _photosDirProvider;
  final Future<List<Directory>> Function()? _cacheDirsProvider;
  final PhotoJpegEncoder? _jpegEncoder;

  Directory? _cachedPhotosDir;
  List<Directory>? _cachedCacheDirs;

  PhotoStorageService({
    Future<Directory?> Function()? photosDirProvider,
    Future<List<Directory>> Function()? cacheDirsProvider,
    PhotoJpegEncoder? jpegEncoder,
  })  : _photosDirProvider = photosDirProvider,
        _cacheDirsProvider = cacheDirsProvider,
        _jpegEncoder = jpegEncoder;

  Future<void> _ensureDirsLoaded() async {
    if (_cachedPhotosDir != null && _cachedCacheDirs != null) return;
    if (_photosDirProvider != null && _cacheDirsProvider != null) {
      _cachedPhotosDir = await _photosDirProvider();
      _cachedCacheDirs = await _cacheDirsProvider();
      return;
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getStorageDirs',
      );
      if (raw != null) {
        final filesDir = raw['filesDir'] as String?;
        final cacheDir = raw['cacheDir'] as String?;
        final extCacheDir = raw['externalCacheDir'] as String?;
        if (filesDir != null && filesDir.isNotEmpty) {
          _cachedPhotosDir = Directory(
            '$filesDir${Platform.pathSeparator}$photosFolderName',
          );
        }
        final caches = <Directory>[];
        if (cacheDir != null && cacheDir.isNotEmpty) {
          caches.add(Directory(cacheDir));
        }
        if (extCacheDir != null && extCacheDir.isNotEmpty) {
          caches.add(Directory(extCacheDir));
        }
        _cachedCacheDirs = caches;
        return;
      }
    } catch (e) {
      AppLogger.logWarning(
        'Could not resolve app storage directories: $e',
        tag: 'PhotoStorage',
      );
    }

    _cachedCacheDirs ??= [Directory.systemTemp];
  }

  Future<Directory?> getPhotosDir() async {
    await _ensureDirsLoaded();
    return _cachedPhotosDir;
  }

  Future<List<Directory>> getCacheDirs() async {
    await _ensureDirsLoaded();
    return _cachedCacheDirs ?? const [];
  }

  static String _normalizePath(String path) {
    final normalized = path.trim().replaceAll('\\', '/');
    return normalized.endsWith('/') && normalized.length > 1
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
  }

  static bool _isWithinDirectory(String filePath, String dirPath) {
    final normFile = _normalizePath(filePath);
    final normDir = _normalizePath(dirPath);
    if (normFile.isEmpty || normDir.isEmpty) return false;
    return normFile.startsWith('$normDir/');
  }

  Future<bool> isManagedPhoto(String? path) async {
    if (path == null || path.trim().isEmpty) return false;
    final dir = await getPhotosDir();
    if (dir == null) return false;
    return _isWithinDirectory(path, dir.path);
  }

  Future<bool> isInCache(String? path) async {
    if (path == null || path.trim().isEmpty) return false;
    if (await isManagedPhoto(path)) return false;
    final cacheDirs = await getCacheDirs();
    for (final dir in cacheDirs) {
      if (_isWithinDirectory(path, dir.path)) return true;
    }
    return false;
  }

  Future<Uint8List?> _encodeJpeg(String sourcePath) async {
    if (_jpegEncoder != null) {
      return _jpegEncoder(
        sourcePath,
        maxLongSide: maxLongSide,
        quality: jpegQuality,
      );
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'prepareLabelImage',
        <String, Object>{
          'path': sourcePath,
          'maxLongSide': maxLongSide,
          'quality': jpegQuality,
        },
      );
      final bytes = result?['bytes'];
      if (bytes is Uint8List && bytes.isNotEmpty) return bytes;
      return null;
    } catch (e) {
      AppLogger.logWarning(
        'Native JPEG re-encode failed: $e',
        tag: 'PhotoStorage',
      );
      return null;
    }
  }

  /// Downscales [sourcePath] to <= 1600 px long side, re-encodes as EXIF-free
  /// JPEG into `<filesDir>/photos/`, and removes [sourcePath] if it lives in
  /// app cache. Returns the durable path, or `null` on failure.
  Future<String?> importPickedPhoto(
    String sourcePath, {
    bool deleteCacheSource = true,
  }) async {
    final trimmed = sourcePath.trim();
    if (trimmed.isEmpty) return null;
    final srcFile = File(trimmed);
    if (!srcFile.existsSync()) return null;

    if (await isManagedPhoto(trimmed)) return trimmed;

    final photosDir = await getPhotosDir();
    if (photosDir == null) return null;

    try {
      await photosDir.create(recursive: true);
      final encoded = await _encodeJpeg(trimmed);
      if (encoded == null || encoded.isEmpty) return null;

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final seq = _sequence++;
      final fileName = 'photo_${stamp}_$seq.jpg';
      final destPath = '${photosDir.path}${Platform.pathSeparator}$fileName';
      final tmpFile = File('$destPath.tmp');
      await tmpFile.writeAsBytes(encoded, flush: true);
      await tmpFile.rename(destPath);

      if (deleteCacheSource && await isInCache(trimmed)) {
        await _safeDeleteFile(srcFile);
      }

      if (kDebugMode) {
        AppLogger.log(
          'Saved durable photo: $destPath (${encoded.length} bytes)',
          tag: 'PhotoStorage',
        );
      }
      return destPath;
    } catch (e) {
      AppLogger.logWarning(
        'Failed to import photo into durable storage: $e',
        tag: 'PhotoStorage',
      );
      return null;
    }
  }

  /// Deletes [path] only when it resides inside the durable `photos/` folder
  /// and is not still referenced by another record.
  Future<bool> deleteIfManaged(
    String? path, {
    Iterable<String?> stillReferenced = const [],
  }) async {
    if (path == null || path.trim().isEmpty) return false;
    if (!await isManagedPhoto(path)) return false;

    final targetNorm = _normalizePath(path);
    for (final refPath in stillReferenced) {
      if (refPath != null && _normalizePath(refPath) == targetNorm) {
        return false;
      }
    }

    final file = File(path);
    if (!file.existsSync()) return false;
    final deleted = await _safeDeleteFile(file);
    if (deleted && kDebugMode) {
      AppLogger.log('Deleted managed photo: $path', tag: 'PhotoStorage');
    }
    return deleted;
  }

  /// One-time, idempotent startup migration for records whose `photoPath`
  /// points into app cache. Copies existing cache files into durable storage,
  /// clears missing cache paths to `null`, applies updates atomically with
  /// rollback if persistence fails, and never throws.
  Future<PhotoMigrationResult> migrateCachePhotos({
    required Map<int, String?> productPhotoPaths,
    required Map<String, String?> diaryPhotoPaths,
    required Future<bool> Function(Map<int, String?> updates) saveProducts,
    required Future<bool> Function(Map<String, String?> updates)
        saveDiaryEntries,
  }) async {
    final createdFiles = <String>[];
    final cacheFilesToDelete = <String>[];
    final productUpdates = <int, String?>{};
    final diaryUpdates = <String, String?>{};
    final priorProductPaths = <int, String?>{};
    var migratedCount = 0;
    var clearedMissingCount = 0;

    try {
      for (final entry in productPhotoPaths.entries) {
        final path = entry.value;
        if (path == null || !await isInCache(path)) continue;
        priorProductPaths[entry.key] = path;
        if (File(path).existsSync()) {
          final durable = await importPickedPhoto(
            path,
            deleteCacheSource: false,
          );
          if (durable != null) {
            createdFiles.add(durable);
            cacheFilesToDelete.add(path);
            productUpdates[entry.key] = durable;
            migratedCount++;
          }
        } else {
          productUpdates[entry.key] = null;
          clearedMissingCount++;
        }
      }

      for (final entry in diaryPhotoPaths.entries) {
        final path = entry.value;
        if (path == null || !await isInCache(path)) continue;
        if (File(path).existsSync()) {
          final durable = await importPickedPhoto(
            path,
            deleteCacheSource: false,
          );
          if (durable != null) {
            createdFiles.add(durable);
            cacheFilesToDelete.add(path);
            diaryUpdates[entry.key] = durable;
            migratedCount++;
          }
        } else {
          diaryUpdates[entry.key] = null;
          clearedMissingCount++;
        }
      }

      if (productUpdates.isEmpty && diaryUpdates.isEmpty) {
        return const PhotoMigrationResult();
      }

      var productsSaved = false;
      if (productUpdates.isNotEmpty) {
        productsSaved = await saveProducts(productUpdates);
        if (!productsSaved) {
          await _rollbackFiles(createdFiles);
          return const PhotoMigrationResult(succeeded: false);
        }
      }

      if (diaryUpdates.isNotEmpty) {
        final diarySaved = await saveDiaryEntries(diaryUpdates);
        if (!diarySaved) {
          if (productsSaved && priorProductPaths.isNotEmpty) {
            // Best-effort rollback of products if diary persistence failed.
            await saveProducts(priorProductPaths);
          }
          await _rollbackFiles(createdFiles);
          return const PhotoMigrationResult(succeeded: false);
        }
      }

      for (final cachePath in cacheFilesToDelete) {
        await _safeDeleteFile(File(cachePath));
      }

      if (kDebugMode) {
        AppLogger.log(
          'Photo migration complete: $migratedCount migrated, $clearedMissingCount missing cleared',
          tag: 'PhotoStorage',
        );
      }
      return PhotoMigrationResult(
        migratedCount: migratedCount,
        clearedMissingCount: clearedMissingCount,
        succeeded: true,
      );
    } catch (e) {
      await _rollbackFiles(createdFiles);
      AppLogger.logWarning(
        'Photo migration failed and rolled back: $e',
        tag: 'PhotoStorage',
      );
      return const PhotoMigrationResult(succeeded: false);
    }
  }

  /// Removes files in `<filesDir>/photos/` that no product or diary entry
  /// references. Safe, idempotent, and logs only in debug mode.
  Future<int> cleanupOrphanPhotos({
    required Iterable<String?> referencedPaths,
  }) async {
    try {
      final photosDir = await getPhotosDir();
      if (photosDir == null || !photosDir.existsSync()) return 0;

      final referenced = <String>{
        for (final p in referencedPaths)
          if (p != null && p.trim().isNotEmpty) _normalizePath(p),
      };

      var removed = 0;
      await for (final entity in photosDir.list(followLinks: false)) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.tmp')) continue;
        if (!referenced.contains(_normalizePath(entity.path))) {
          if (await _safeDeleteFile(entity)) {
            removed++;
          }
        }
      }

      if (removed > 0 && kDebugMode) {
        AppLogger.log(
          'Removed $removed orphan photo(s) from durable storage',
          tag: 'PhotoStorage',
        );
      }
      return removed;
    } catch (e) {
      if (kDebugMode) {
        AppLogger.logWarning(
          'Orphan photo cleanup failed: $e',
          tag: 'PhotoStorage',
        );
      }
      return 0;
    }
  }

  Future<void> _rollbackFiles(List<String> paths) async {
    for (final path in paths) {
      await _safeDeleteFile(File(path));
    }
  }

  Future<bool> _safeDeleteFile(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
        return true;
      }
    } catch (_) {
      // Best-effort cleanup; never crash user flows.
    }
    return false;
  }
}

final photoStorageServiceProvider = Provider<PhotoStorageService>(
  (ref) => PhotoStorageService(),
);
