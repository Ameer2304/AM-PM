import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';

const String wishlistStorageKey = 'am_pm_wishlist';

final wishlistProvider =
    StateNotifierProvider<WishlistNotifier, List<WishlistItem>>((ref) {
  return WishlistNotifier(ref.read(sessionManagerProvider));
});

/// Persists offline wishlist items (`AMPM-057`) in Hive with corrupt preservation.
class WishlistNotifier extends StateNotifier<List<WishlistItem>> {
  final SessionManager _sessionManager;

  WishlistNotifier(this._sessionManager) : super(const []) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(wishlistStorageKey);
    if (raw == null) return;
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! List) {
        _sessionManager.preserveCorruptValue(name: 'wishlist', rawValue: raw);
        return;
      }
      final items = <WishlistItem>[];
      for (final entry in decoded) {
        final parsed = WishlistItem.tryFromJson(entry);
        if (parsed != null) items.add(parsed);
      }
      state = List<WishlistItem>.unmodifiable(items);
    } catch (e) {
      AppLogger.logWarning('Error loading wishlist: $e', tag: 'WishlistNotifier');
      _sessionManager.preserveCorruptValue(name: 'wishlist', rawValue: raw);
    }
  }

  Future<bool> _persist(List<WishlistItem> next) async {
    try {
      await _sessionManager.storeBuiltInType(
        wishlistStorageKey,
        jsonEncode(next.map((e) => e.toJson()).toList()),
      );
      state = List<WishlistItem>.unmodifiable(next);
      return true;
    } catch (e) {
      AppLogger.logError('Error saving wishlist: $e', tag: 'WishlistNotifier');
      return false;
    }
  }

  Future<bool> addItem(WishlistItem item) async {
    if (state.length >= WishlistItem.maxItems) return false;
    return _persist([item, ...state]);
  }

  Future<bool> removeItem(String id) async {
    final next = state.where((e) => e.id != id).toList();
    return _persist(next);
  }
}
