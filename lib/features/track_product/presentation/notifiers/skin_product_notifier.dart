import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

import '../../domain/entities/expiry_reminder.dart';

final skinCareProductProvider =
    StateNotifierProvider<ProductNotifier, List<SkinCareProduct>>((ref) {
  final SessionManager sessionManager = ref.read(sessionManagerProvider);
  final LocalNotificationService notificationService =
      ref.read(notificationServiceProvider);
  final PhotoStorageService photoStorage =
      ref.read(photoStorageServiceProvider);
  return ProductNotifier(
    sessionManager,
    notificationService,
    photoStorage: photoStorage,
  );
});

const String productsStorageKey = 'am_pm_products_list';

class ProductNotifier extends StateNotifier<List<SkinCareProduct>> {
  final SessionManager _sessionManager;
  final LocalNotificationService _notificationService;
  final PhotoStorageService _photoStorage;

  ProductNotifier(
    this._sessionManager,
    this._notificationService, {
    PhotoStorageService? photoStorage,
  })  : _photoStorage = photoStorage ?? PhotoStorageService(),
        super([]) {
    _initializeState();
  }

  void _initializeState() {
    final raw = _sessionManager.getRaw(productsStorageKey);
    if (raw == null) return;

    bool needsMigration = false;
    final usedIds = <int>{};
    try {
      final cachedProducts = _sessionManager.getObjectList<SkinCareProduct>(
        productsStorageKey,
        (json) {
          final rawId = json['id'];
          final hasValidUniqueId = rawId is int &&
              SkinCareProduct.isValidId(rawId) &&
              usedIds.add(rawId);
          if (!hasValidUniqueId) {
            needsMigration = true;
            final nextId = SkinCareProduct.generateId(existingIds: usedIds);
            usedIds.add(nextId);
            return SkinCareProduct.fromJson({...json, 'id': nextId});
          }
          return SkinCareProduct.fromJson(json);
        },
      );

      if (cachedProducts != null && cachedProducts.isNotEmpty) {
        state = cachedProducts;
        if (needsMigration) {
          _persistProducts(cachedProducts).catchError((Object e) {
            AppLogger.logWarning(
              'Error saving migrated product IDs: $e',
              tag: 'ProductNotifier',
            );
          });
        }
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading products: $e',
        tag: 'ProductNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'products',
        rawValue: raw,
      );
    }
  }

  Future<void> _persistProducts(List<SkinCareProduct> products) async {
    await _sessionManager.storeObjectList<SkinCareProduct>(
      productsStorageKey,
      products,
      (obj) => obj.toJson(),
    );
  }

  Future<void> rescheduleExpiryNotifications() async {
    for (final product in state) {
      await _scheduleNotification(product);
    }
  }

  Future<bool> addProduct(SkinCareProduct product) async {
    try {
      final existingIds = state.map((p) => p.id).toSet();
      final safeProduct = SkinCareProduct.isValidId(product.id) &&
              !existingIds.contains(product.id)
          ? product
          : product.copyWith(
              id: SkinCareProduct.generateId(existingIds: existingIds),
            );
      final newState = [...state, safeProduct];
      await _persistProducts(newState);
      state = newState;

      await _scheduleNotification(safeProduct);
      return true;
    } catch (e) {
      AppLogger.logError('Error adding product: $e', tag: 'ProductNotifier');
      return false;
    }
  }

  Future<bool> updateProduct(SkinCareProduct updatedProduct) async {
    try {
      final index = state.indexWhere((p) => p.id == updatedProduct.id);
      if (index == -1) {
        AppLogger.logWarning(
          'Product with id ${updatedProduct.id} not found for update',
          tag: 'ProductNotifier',
        );
        return false;
      }

      final oldProduct = state[index];
      final newState = [
        for (final product in state)
          if (product.id == updatedProduct.id) updatedProduct else product,
      ];
      await _persistProducts(newState);
      state = newState;

      if (oldProduct.photoPath != null &&
          oldProduct.photoPath != updatedProduct.photoPath) {
        await _photoStorage.deleteIfManaged(
          oldProduct.photoPath,
          stillReferenced: newState.map((p) => p.photoPath),
        );
      }

      final expiryChanged = oldProduct.expiryDate != updatedProduct.expiryDate;
      final reminderChanged =
          oldProduct.expiryReminder != updatedProduct.expiryReminder;
      final nameChangedWithExpiry =
          updatedProduct.expiryDate != null &&
          oldProduct.name != updatedProduct.name;

      if (expiryChanged || reminderChanged || nameChangedWithExpiry) {
        await _cancelNotification(updatedProduct.id);
        await _scheduleNotification(updatedProduct);
      }
      return true;
    } catch (e, stackTrace) {
      AppLogger.logWarning(
        'Error updating SkinProduct: $e',
        tag: 'ProductNotifier',
      );
      AppLogger.logWarning('Stack trace: $stackTrace', tag: 'ProductNotifier');
      return false;
    }
  }

  Future<void> _scheduleNotification(SkinCareProduct product) async {
    final expiryDate = product.expiryDate;
    final reminder = product.expiryReminder;
    if (expiryDate == null || reminder == null) {
      return;
    }

    const String notificationTitle = 'Product Expiry Reminder';
    final String notificationBody = '${product.name} will expire soon!';

    try {
      switch (reminder) {
        case ExpiryReminder.oneWeekBefore:
          await _notificationService.scheduleOneWeekBefore(
            id: product.id,
            title: notificationTitle,
            body: notificationBody,
            targetDate: expiryDate,
          );
          break;
        case ExpiryReminder.twoWeeksBefore:
          await _notificationService.scheduleTwoWeeksBefore(
            id: product.id,
            title: notificationTitle,
            body: notificationBody,
            targetDate: expiryDate,
          );
          break;
        case ExpiryReminder.oneMonthBefore:
          await _notificationService.scheduleOneMonthBefore(
            id: product.id,
            title: notificationTitle,
            body: notificationBody,
            targetDate: expiryDate,
          );
          break;
      }
    } catch (e) {
      AppLogger.logWarning(
        'Failed to schedule expiry notification for product ${product.id}: $e',
        tag: 'ProductNotifier',
      );
    }
  }

  Future<void> _cancelNotification(int productId) async {
    try {
      await _notificationService.cancelNotificationById(productId);
    } catch (e) {
      AppLogger.logWarning(
        'Failed to cancel expiry notification for product $productId: $e',
        tag: 'ProductNotifier',
      );
    }
  }

  Future<bool> deleteProduct(int productId) async {
    try {
      final index = state.indexWhere((p) => p.id == productId);
      if (index == -1) {
        AppLogger.logWarning(
          'Product with id $productId not found for deletion',
          tag: 'ProductNotifier',
        );
        return false;
      }

      final removed = state[index];
      final newProductsList =
          state.where((product) => product.id != productId).toList();
      await _persistProducts(newProductsList);
      state = newProductsList;

      await _cancelNotification(productId);
      if (removed.photoPath != null) {
        await _photoStorage.deleteIfManaged(
          removed.photoPath,
          stillReferenced: newProductsList.map((p) => p.photoPath),
        );
      }
      return true;
    } catch (e, stackTrace) {
      AppLogger.logWarning(
        'Error deleting SkinProduct: $e',
        tag: 'ProductNotifier',
      );
      AppLogger.logWarning('Stack trace: $stackTrace', tag: 'ProductNotifier');
      return false;
    }
  }

  /// Atomically updates migrated `photoPath` values on matching products,
  /// preserving state if Hive persistence fails.
  Future<bool> applyPhotoMigration(Map<int, String?> photoUpdates) async {
    if (photoUpdates.isEmpty) return true;
    try {
      final newState = [
        for (final product in state)
          if (photoUpdates.containsKey(product.id))
            product.copyWith(
              photoPath: photoUpdates[product.id],
              clearPhotoPath: photoUpdates[product.id] == null,
            )
          else
            product,
      ];
      await _persistProducts(newState);
      state = newState;
      return true;
    } catch (e) {
      AppLogger.logWarning(
        'Error persisting migrated product photo paths: $e',
        tag: 'ProductNotifier',
      );
      return false;
    }
  }
}
