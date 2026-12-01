import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

import '../../domain/entities/expiry_reminder.dart';

final skinCareProductProvider =
    StateNotifierProvider<ProductNotifier, List<SkinCareProduct>>((ref) {
  final SessionManager sessionManager = ref.read(sessionManagerProvider);
  final LocalNotificationService notificationService =
      ref.read(notificationServiceProvider);
  return ProductNotifier(sessionManager, notificationService);
});

const String productsStorageKey = 'am_pm_products_list';

class ProductNotifier extends StateNotifier<List<SkinCareProduct>> {
  final SessionManager _sessionManager;
  final LocalNotificationService _notificationService;

  ProductNotifier(this._sessionManager, this._notificationService) : super([]) {
    _initializeState();
  }

  Future<void> _initializeState() async {
    bool needsMigration = false;
    final cachedProducts = _sessionManager.getObjectList<SkinCareProduct>(
      productsStorageKey,
      (json) {
        if (json['id'] is! int) {
          needsMigration = true;
        }
        return SkinCareProduct.fromJson(json);
      },
    );

    if (cachedProducts != null && cachedProducts.isNotEmpty) {
      state = cachedProducts;
      if (needsMigration) {
        await _persistState();
      }
    }
  }

  void setState(List<SkinCareProduct> newState) {
    try {
      state = newState;
    } catch (e, stackTrace) {
      AppLogger.log('Error updating ProductNotifier state: $e');
      AppLogger.log('Stack trace: $stackTrace');
    }
  }

  Future<void> _persistState() async {
    await _sessionManager.storeObjectList<SkinCareProduct>(
      productsStorageKey,
      state,
      (obj) => obj.toJson(),
    );
  }

  Future<void> rescheduleExpiryNotifications() async {
    for (final product in state) {
      await _scheduleNotification(product);
    }
  }

  Future<void> addProduct(SkinCareProduct product) async {
    try {
      final newState = [...state, product];
      setState(newState);
      await _persistState();

      await _scheduleNotification(product);
    } catch (e) {
      AppLogger.logError("Error adding product: $e");
    }
  }

  Future<void> updateProduct(SkinCareProduct updatedProduct) async {
    try {
      final index = state.indexWhere((p) => p.id == updatedProduct.id);
      if (index == -1) {
        AppLogger.logWarning(
          'Product with id ${updatedProduct.id} not found for update',
          tag: 'ProductNotifier',
        );
        return;
      }

      final oldProduct = state[index];
      final newState = [
        for (final product in state)
          if (product.id == updatedProduct.id) updatedProduct else product,
      ];
      setState(newState);
      await _persistState();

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
    } catch (e, stackTrace) {
      AppLogger.logWarning(
        'Error updating SkinProduct: $e',
        tag: 'ProductNotifier',
      );
      AppLogger.logWarning('Stack trace: $stackTrace', tag: 'ProductNotifier');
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

  Future<void> deleteProduct(int productId) async {
    try {
      final exists = state.any((p) => p.id == productId);
      if (!exists) {
        AppLogger.logWarning(
          'Product with id $productId not found for deletion',
          tag: 'ProductNotifier',
        );
        return;
      }

      final newProductsList =
          state.where((product) => product.id != productId).toList();
      setState(newProductsList);
      await _persistState();

      await _cancelNotification(productId);
    } catch (e, stackTrace) {
      AppLogger.logWarning(
        'Error deleting SkinProduct: $e',
        tag: "ProductNotifier",
      );
      AppLogger.logWarning('Stack trace: $stackTrace', tag: "ProductNotifier");
    }
  }
}
