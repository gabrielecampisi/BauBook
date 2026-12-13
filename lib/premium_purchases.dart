import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Checkout di collaudo: mostra la nota di test, non serve alla vendita.
const premiumTestEnabled = bool.fromEnvironment('BAUBOOK_PREMIUM_TEST');

/// Anteprima dedicata: abilita le funzioni Plus senza acquisto reale.
const plusPreviewEnabled = bool.fromEnvironment('BAUBOOK_PLUS_PREVIEW');
bool get plusPreview =>
    (plusPreviewEnabled &&
        (kIsWeb ||
            defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) ||
    (kIsWeb && premiumTestEnabled);

bool get premiumTestVisible =>
    premiumTestEnabled &&
    !plusPreview &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android;
bool get plusMenuVisible => premiumTestVisible || plusPreview;

/// Gli acquisti in-app esistono solo nelle app Android e iOS.
bool get storeSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Finché il prodotto non è configurato in App Store Connect, nell'app iOS
/// Plus viene presentato come disponibile solo su Android.
/// Rimuovere questo avviso dopo la configurazione dello store iOS.
bool get plusAndroidOnly =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Acquisto unico non consumabile di BauBook Plus.
///
/// Il diritto nasce dallo store (acquisto o ripristino) e viene memorizzato
/// localmente per continuare a funzionare offline e dopo un riavvio. La
/// verifica crittografica lato server resta necessaria prima di considerare
/// l'acquisto una prova definitiva contro manomissioni e rimborsi: vedi
/// docs/store/PREMIUM.md.
class PremiumPurchases extends ChangeNotifier {
  PremiumPurchases._();

  static final instance = PremiumPurchases._();
  static const productId = 'baubook_plus';
  static const _ownedKey = 'baubook_plus_owned_v1';

  bool get plusAccess => plusPreview || owned;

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

  /// Rilegge l'acquisto già riconosciuto: le funzioni Plus restano
  /// disponibili senza rete e prima della risposta dello store.
  Future<void> load() async {
    if (!storeSupported) return;
    try {
      // Ascolta subito lo store: completa le transazioni rimaste in sospeso.
      start();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_ownedKey) ?? false) {
        owned = true;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _rememberOwned() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_ownedKey, true);
    } catch (_) {}
  }

  /// Si iscrive una sola volta, anche se la schermata viene chiusa.
  void start() {
    if (!storeSupported || _subscription != null) return;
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

  /// Interroga lo store per prezzo e disponibilità. Non ripristina da solo:
  /// su iOS il ripristino può chiedere le credenziali dell'account Apple.
  Future<void> refresh() async {
    if (!storeSupported || loading || busy) return;
    loading = true;
    failed = false;
    cancelled = false;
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
        if (kDebugMode) {
          debugPrint(
            'BauBook Plus: error=${result.error?.code} '
            'notFound=${result.notFoundIDs} '
            'found=${result.productDetails.map((p) => p.id).toList()} '
            'platform=${defaultTargetPlatform.name}',
          );
        }
      } else {
        failed = true;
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
    if (!storeSupported ||
        item == null ||
        loading ||
        busy ||
        pending ||
        owned) {
      return;
    }
    start();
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

  /// Ripristino esplicito, richiesto dagli store per gli acquisti non
  /// consumabili. Serve dopo una reinstallazione o su un nuovo dispositivo.
  Future<void> restore() async {
    if (!storeSupported || loading || busy) return;
    start();
    failed = false;
    cancelled = false;
    _restoring = true;
    busy = true;
    notifyListeners();
    try {
      await _store.restorePurchases();
    } catch (_) {
      _restoring = false;
      busy = false;
      failed = true;
      notifyListeners();
      return;
    }
    // Gli acquisti ripristinati arrivano sullo stream. Se non ce ne sono non
    // arriva alcun evento: sblocca comunque lo stato dopo qualche secondo.
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!_restoring) return;
    _restoring = false;
    busy = false;
    notifyListeners();
  }

  /// Google Play può etichettare come restored anche una transazione pendente.
  /// Verificare quindi anche lo stato nativo, non solo il PurchaseStatus.
  static bool isCompletedPurchase(PurchaseDetails purchase) {
    if (purchase.productID != productId) return false;
    if (purchase.status != PurchaseStatus.purchased &&
        purchase.status != PurchaseStatus.restored) {
      return false;
    }
    if (purchase.verificationData.serverVerificationData.isEmpty) return false;
    if (purchase is GooglePlayPurchaseDetails) {
      return purchase.billingClientPurchase.purchaseState ==
          PurchaseStateWrapper.purchased;
    }
    return true;
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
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
      _restoring = false;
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
          if (purchase.pendingCompletePurchase) {
            await _store.completePurchase(purchase);
          }
          if (!owned) {
            owned = true;
            await _rememberOwned();
          }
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
