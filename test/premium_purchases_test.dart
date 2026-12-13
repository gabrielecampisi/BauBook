import 'package:baubook/premium_purchases.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

GooglePlayPurchaseDetails sample({
  String product = PremiumPurchases.productId,
  String token = 'test-token',
  PurchaseStateWrapper state = PurchaseStateWrapper.purchased,
  PurchaseStatus status = PurchaseStatus.purchased,
}) => GooglePlayPurchaseDetails.fromPurchase(
  PurchaseWrapper(
    orderId: 'test-order',
    packageName: 'it.baubook.app',
    purchaseTime: 0,
    purchaseToken: token,
    signature: 'test-signature',
    products: [product],
    isAutoRenewing: false,
    originalJson: '{}',
    isAcknowledged: false,
    purchaseState: state,
  ),
).single..status = status;

PurchaseDetails appStore({
  String product = PremiumPurchases.productId,
  String receipt = 'app-store-receipt',
  PurchaseStatus status = PurchaseStatus.purchased,
}) => PurchaseDetails(
  productID: product,
  verificationData: PurchaseVerificationData(
    localVerificationData: 'local-receipt',
    serverVerificationData: receipt,
    source: 'app_store',
  ),
  transactionDate: '0',
  status: status,
);

void main() {
  test('Premium test is not exposed in the default build', () {
    expect(premiumTestVisible, isFalse);
    expect(plusPreview, isFalse);
    expect(plusMenuVisible, isFalse);
  });
  test('only completed purchases of the configured product are recognized', () {
    expect(PremiumPurchases.isCompletedPurchase(sample()), isTrue);
    expect(
      PremiumPurchases.isCompletedPurchase(
        sample(status: PurchaseStatus.restored),
      ),
      isTrue,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(sample(product: 'another_product')),
      isFalse,
    );
    expect(PremiumPurchases.isCompletedPurchase(sample(token: '')), isFalse);
    expect(
      PremiumPurchases.isCompletedPurchase(
        sample(status: PurchaseStatus.canceled),
      ),
      isFalse,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(
        sample(status: PurchaseStatus.error),
      ),
      isFalse,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(
        sample(status: PurchaseStatus.pending),
      ),
      isFalse,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(
        sample(
          state: PurchaseStateWrapper.pending,
          status: PurchaseStatus.restored,
        ),
      ),
      isFalse,
    );
  });
  test('App Store purchases are recognized too', () {
    expect(PremiumPurchases.isCompletedPurchase(appStore()), isTrue);
    expect(
      PremiumPurchases.isCompletedPurchase(
        appStore(status: PurchaseStatus.restored),
      ),
      isTrue,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(
        appStore(product: 'another_product'),
      ),
      isFalse,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(appStore(receipt: '')),
      isFalse,
    );
    expect(
      PremiumPurchases.isCompletedPurchase(
        appStore(status: PurchaseStatus.pending),
      ),
      isFalse,
    );
  });
  test('the store checkout is available on Android and iOS only', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(storeSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(storeSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(storeSupported, isFalse);
    expect(PremiumPurchases.instance.plusAccess, isFalse);
  });
}
