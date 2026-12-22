import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../application/app_settings_notifier.dart';

/// Optional Support catalog for Board State Companion.
///
/// Create these exact product IDs in Google Play Console & App Store Connect:
/// - One-time support tips: `bsc_unlock_coffee`, `bsc_unlock_supporter`
/// - Monthly support subscriptions: `bsc_sub_monthly_1`, `bsc_sub_monthly_5`
///
/// All gameplay features (including unlimited Deck Token Configs) are 100% free
/// with zero paywalls; any option grants the optional Supporter Badge.
class BillingProductIds {
  const BillingProductIds._();

  static const String subMonthly1 = 'bsc_sub_monthly_1';
  static const String subMonthly5 = 'bsc_sub_monthly_5';
  static const String unlockCoffee4 = 'bsc_unlock_coffee';
  static const String unlockSupporter10 = 'bsc_unlock_supporter';

  static const Set<String> allIds = {
    subMonthly1,
    subMonthly5,
    unlockCoffee4,
    unlockSupporter10,
  };

  static const Map<String, String> fallbackPrices = {
    subMonthly1: '£1 / mo',
    subMonthly5: '£5 / mo',
    unlockCoffee4: '£4',
    unlockSupporter10: '£10',
  };
}

/// Controls whether [BillingNotifier] binds to native StoreKit / Play Billing.
/// Defaults to `true` on Android/iOS; can be overridden to `false` in tests.
final billingEnabledProvider = Provider<bool>((ref) {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
});

@immutable
class BillingState {
  const BillingState({
    this.isAvailable = false,
    this.isLoading = false,
    this.isPurchasePending = false,
    this.productsById = const {},
    this.statusMessage,
    this.purchaseCelebrationTick = 0,
    this.lastCompletedPurchaseProductId,
  });

  final bool isAvailable;
  final bool isLoading;
  final bool isPurchasePending;
  final Map<String, ProductDetails> productsById;
  final String? statusMessage;
  final int purchaseCelebrationTick;
  final String? lastCompletedPurchaseProductId;

  String displayPriceFor(String productId) {
    final live = productsById[productId]?.price;
    if (live != null && live.isNotEmpty) {
      final isSub = productId == BillingProductIds.subMonthly1 ||
          productId == BillingProductIds.subMonthly5;
      return isSub && !live.contains('/') ? '$live / mo' : live;
    }
    return BillingProductIds.fallbackPrices[productId] ?? '';
  }

  BillingState copyWith({
    bool? isAvailable,
    bool? isLoading,
    bool? isPurchasePending,
    Map<String, ProductDetails>? productsById,
    String? statusMessage,
    bool clearStatus = false,
    int? purchaseCelebrationTick,
    String? lastCompletedPurchaseProductId,
  }) {
    return BillingState(
      isAvailable: isAvailable ?? this.isAvailable,
      isLoading: isLoading ?? this.isLoading,
      isPurchasePending: isPurchasePending ?? this.isPurchasePending,
      productsById: productsById ?? this.productsById,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      purchaseCelebrationTick:
          purchaseCelebrationTick ?? this.purchaseCelebrationTick,
      lastCompletedPurchaseProductId:
          lastCompletedPurchaseProductId ?? this.lastCompletedPurchaseProductId,
    );
  }
}

final billingProvider =
    NotifierProvider<BillingNotifier, BillingState>(BillingNotifier.new);

class BillingNotifier extends Notifier<BillingState> {
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  @override
  BillingState build() {
    ref.onDispose(() {
      _purchaseSub?.cancel();
      _purchaseSub = null;
    });

    if (ref.watch(billingEnabledProvider)) {
      Future.microtask(() {
        if (ref.mounted) {
          unawaited(_initializeStore());
        }
      });
      return const BillingState(isLoading: true);
    }

    return const BillingState(isAvailable: false, isLoading: false);
  }

  /// Retries querying product details from the platform store if not already loaded.
  Future<void> refreshProducts() async {
    if (!ref.read(billingEnabledProvider) || state.isLoading) return;
    if (state.productsById.length == BillingProductIds.allIds.length) return;
    state = state.copyWith(isLoading: true, clearStatus: true);
    await _initializeStore();
  }

  Future<void> _initializeStore() async {
    try {
      final iap = InAppPurchase.instance;
      final available = await iap.isAvailable();
      if (!ref.mounted) return;
      if (!available) {
        state = state.copyWith(
          isAvailable: false,
          isLoading: false,
          statusMessage:
              'Store billing unavailable on this device. Install via Play Store / App Store to support.',
        );
        return;
      }

      _purchaseSub?.cancel();
      _purchaseSub = iap.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object err) {
          if (!ref.mounted) return;
          state = state.copyWith(
            isPurchasePending: false,
            statusMessage: 'Store error: $err',
          );
        },
      );

      final response =
          await iap.queryProductDetails(BillingProductIds.allIds);
      if (!ref.mounted) return;
      final map = <String, ProductDetails>{
        for (final p in response.productDetails) p.id: p,
      };
      String? statusMsg;
      if (response.error != null) {
        statusMsg = 'Store query error: ${response.error!.message}';
      } else if (map.isEmpty && response.notFoundIDs.isNotEmpty) {
        statusMsg =
            'Store products not found yet (${response.notFoundIDs.join(', ')}). '
            'Verify they are Active in Play Console / App Store Connect.';
      }
      state = state.copyWith(
        isAvailable: true,
        isLoading: false,
        productsById: map,
        statusMessage: statusMsg,
        clearStatus: statusMsg == null,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isAvailable: false,
        isLoading: false,
        statusMessage: 'Billing unavailable: $e',
      );
    }
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    final iap = InAppPurchase.instance;
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        state = state.copyWith(
          isPurchasePending: true,
          statusMessage: 'Completing purchase...',
        );
      } else {
        if (purchase.status == PurchaseStatus.error) {
          state = state.copyWith(
            isPurchasePending: false,
            statusMessage:
                purchase.error?.message ?? 'Purchase could not be completed.',
          );
        } else if (purchase.status == PurchaseStatus.canceled) {
          state = state.copyWith(
            isPurchasePending: false,
            statusMessage: 'Purchase canceled.',
          );
        } else if ((purchase.status == PurchaseStatus.purchased ||
                purchase.status == PurchaseStatus.restored) &&
            BillingProductIds.allIds.contains(purchase.productID)) {
          ref.read(appSettingsProvider.notifier).setSupporterStatus(true);
          final isNewPurchase = purchase.status == PurchaseStatus.purchased;
          state = state.copyWith(
            isPurchasePending: false,
            statusMessage: isNewPurchase
                ? 'Thank you for supporting Board State Companion! Supporter badge active.'
                : 'Support status restored! Thank you for supporting indie dev.',
            purchaseCelebrationTick: isNewPurchase
                ? state.purchaseCelebrationTick + 1
                : state.purchaseCelebrationTick,
            lastCompletedPurchaseProductId:
                isNewPurchase ? purchase.productID : null,
          );
        }

        if (purchase.pendingCompletePurchase) {
          await iap.completePurchase(purchase);
        }
      }
    }
  }

  /// Launches Google Play Billing / Apple StoreKit purchase flow for [productId].
  Future<String?> buyProduct(String productId) async {
    if (!ref.read(billingEnabledProvider)) {
      const msg =
          'Store checkout is available on Android & iOS builds (use the Debug toggle below to test locally).';
      state = state.copyWith(statusMessage: msg);
      return msg;
    }

    var product = state.productsById[productId];
    if (!state.isAvailable || product == null) {
      await _initializeStore();
      if (!ref.mounted) return null;
      product = state.productsById[productId];
    }
    if (!state.isAvailable || product == null) {
      final msg =
          'Store product "$productId" not loaded yet. Make sure it is Active in Play Console / App Store Connect.';
      state = state.copyWith(statusMessage: msg);
      return msg;
    }

    try {
      state = state.copyWith(isPurchasePending: true, clearStatus: true);
      final param = PurchaseParam(productDetails: product);
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
      return null;
    } catch (e) {
      final msg = 'Could not start purchase: $e';
      state = state.copyWith(isPurchasePending: false, statusMessage: msg);
      return msg;
    }
  }

  /// Triggers the purchase celebration popup state (used for tests / debug preview).
  @visibleForTesting
  void triggerPurchaseCelebration(String productId) {
    state = state.copyWith(
      isPurchasePending: false,
      purchaseCelebrationTick: state.purchaseCelebrationTick + 1,
      lastCompletedPurchaseProductId: productId,
    );
  }

  /// Restores prior one-time unlocks or active subscriptions from the platform store.
  Future<String?> restorePurchases() async {
    if (!ref.read(billingEnabledProvider)) {
      const msg = 'Restore Purchases is available on Android & iOS builds.';
      state = state.copyWith(statusMessage: msg);
      return msg;
    }

    try {
      state = state.copyWith(
        isPurchasePending: true,
        statusMessage: 'Checking store for previous purchases...',
      );
      await InAppPurchase.instance.restorePurchases();
      state = state.copyWith(isPurchasePending: false);
      return null;
    } catch (e) {
      final msg = 'Could not restore purchases: $e';
      state = state.copyWith(isPurchasePending: false, statusMessage: msg);
      return msg;
    }
  }
}
