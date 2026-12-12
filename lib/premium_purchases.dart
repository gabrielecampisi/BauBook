import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// Checkout sperimentale: non compare nelle build pubbliche.
const premiumTestEnabled = bool.fromEnvironment('BAUBOOK_PREMIUM_TEST');

bool get premiumTestVisible =>
    premiumTestEnabled &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android;

/// Nessun dato sanitario, backup o preferenza locale determina il diritto.
/// Prima del lancio commerciale aggiungere la verifica server-side del token
/// e definire le funzionalità da consegnare agli acquirenti.
class PremiumPurchases extends ChangeNotifier {
  PremiumPurchases._();

  static final instance = PremiumPurchases._();
  static const productId = 'baubook_premium';

  StreamSubscription<void>? _subscription;
  ProductDetails? product;
  bool loading = false;
  bool busy = false;
  bool pending = false;
  bool owned = false;
  bool failed = false;
  bool cancelled = false;
  bool _restoring = false;

  InAppPurchase get _store => InAppPurchase.instance;

  /// Si iscrive una sola volta, anche se la schermata viene chiusa.
  void start() {
    if (!premiumTestVisible || _subscription != null) return;
    _subscription = _store.purchaseStream
        .asyncMap(_handlePurchases)
        .listen(
          (_) {},
          onError: (Object error) {
            busy = false;
            _restoring = false;
            failed = true;
            notifyListeners();
          },
        );
  }

  Future<void> refresh() async {
    if (!premiumTestVisible || loading || busy) return;
    loading = true;
    failed = false;
    product = null;
    notifyListeners();
    try {
      start();
      if (await _store.isAvailable()) {
        final result = await _store.queryProductDetails({productId});
        failed = result.error != null;
        for (final item in result.productDetails) {
          if (item.id == productId) product = item;
        }
        await _restore();
      }
    } catch (_) {
      failed = true;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> buy() async {
    final item = product;
    if (!premiumTestVisible ||
        item == null ||
        loading ||
        busy ||
        pending ||
        owned) {
      return;
    }
    busy = true;
    failed = false;
    cancelled = false;
    notifyListeners();
    try {
      // Non consumabile: lo stesso account non deve acquistarlo due volte.
      if (!await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: item),
      )) {
        busy = false;
        failed = true;
      }
    } catch (_) {
      busy = false;
      failed = true;
    }
    notifyListeners();
  }

  Future<void> restore() async {
    if (!premiumTestVisible || loading || busy) return;
    failed = false;
    cancelled = false;
    await _restore();
  }

  Future<void> _restore() async {
    busy = true;
    _restoring = true;
    notifyListeners();
    try {
      // Android restituisce una lista, anche vuota, sul purchaseStream.
      await _store.restorePurchases();
    } catch (_) {
      busy = false;
      _restoring = false;
      failed = true;
      notifyListeners();
    }
  }

  /// Google Play può etichettare come restored anche una transazione pendente.
  /// Verificare quindi anche lo stato nativo, non solo il PurchaseStatus.
  static bool isCompletedPurchase(PurchaseDetails purchase) =>
      purchase.productID == productId &&
      (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) &&
      purchase is GooglePlayPurchaseDetails &&
      purchase.billingClientPurchase.purchaseState ==
          PurchaseStateWrapper.purchased &&
      purchase.verificationData.serverVerificationData.isNotEmpty;

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    if (_restoring) {
      // Il ripristino interroga lo store, non una cache modificabile dall'utente.
      owned = false;
      pending = false;
      _restoring = false;
      busy = false;
    }
    for (final purchase in purchases) {
      if (purchase.productID != productId) {
        if (busy &&
            purchase.productID.isEmpty &&
            purchase.status == PurchaseStatus.canceled) {
          busy = false;
          cancelled = true;
        }
        if (busy &&
            purchase.productID.isEmpty &&
            purchase.status == PurchaseStatus.error) {
          busy = false;
          failed = true;
        }
        continue;
      }
      busy = false;
      if (purchase.status == PurchaseStatus.pending ||
          (purchase is GooglePlayPurchaseDetails &&
              purchase.billingClientPurchase.purchaseState ==
                  PurchaseStateWrapper.pending)) {
        pending = true;
        continue;
      }
      pending = false;
      if (purchase.status == PurchaseStatus.canceled) {
        cancelled = true;
      } else if (purchase.status == PurchaseStatus.error) {
        failed = true;
      } else if (isCompletedPurchase(purchase)) {
        try {
          // Solo per collaudo interno. Non è una verifica crittografica lato server.
          if (purchase.pendingCompletePurchase) {
            await _store.completePurchase(purchase);
          }
          owned = true;
        } catch (_) {
          failed = true;
        }
      } else {
        failed = true;
      }
    }
    notifyListeners();
  }
}
