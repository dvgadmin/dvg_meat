import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorpayService {
  late final Razorpay _razorpay;

  RazorpayService({
    required void Function(PaymentSuccessResponse) onSuccess,
    required void Function(PaymentFailureResponse) onFailure,
    required void Function(ExternalWalletResponse) onWallet,
  }) {
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, onFailure)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, onWallet);
  }

  void openCheckout({
    required String keyId,
    required String orderId,
    required int amount,
    required String customerName,
    required String email,
    required String contact,
  }) {
    final options = {
      'key': keyId,
      'amount': amount,
      'currency': 'INR',
      'order_id': orderId,
      'name': 'DVG Meat',
      'description': 'Order Payment',
      'prefill': {
        'name': customerName,
        'email': email,
        'contact': contact,
      },
      'theme': {
        'color': '#2E7D32',
      },
    };

    _razorpay.open(options);
  }

  void dispose() {
    _razorpay.clear();
  }
}