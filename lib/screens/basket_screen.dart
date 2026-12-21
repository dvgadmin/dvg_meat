import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/cart_item_model.dart';
import 'delivery_address_screen.dart';
import 'home_page.dart';
import '../services/cart_service.dart';
import '../services/razorpay_service.dart';
import '../widgets/quantity_selector.dart';

class BasketScreen extends StatefulWidget {
  final bool showAppBar;

  const BasketScreen({super.key, this.showAppBar = true});

  @override
  State<BasketScreen> createState() => _BasketScreenState();
}

class _BasketScreenState extends State<BasketScreen> {
  final CartService _cartService = CartService();
  late final RazorpayService _razorpayService;
  bool _startingCheckout = false;
  String? _pendingAppOrderId;
  String? _checkoutMobileNumber;

  List<CartItemModel> get _items => _cartService.items;
  final String foodType = "";

  @override
  void initState() {
    super.initState();
    _cartService.addListener(_onCartChanged);
    _razorpayService = RazorpayService(
      onSuccess: _handlePaymentSuccess,
      onFailure: _handlePaymentFailure,
      onWallet: _handleExternalWallet,
    );
  }

  @override
  void dispose() {
    _cartService.removeListener(_onCartChanged);
    _razorpayService.dispose();
    super.dispose();
  }

  void _onCartChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _increaseQuantity(int index) {
    setState(() {
      _cartService.increaseQuantity(index);
    });
  }

  void _decreaseQuantity(int index) {
    setState(() {
      _cartService.decreaseQuantity(index);
    });
  }

  void _removeItem(int index) {
    final item = _items[index];

    setState(() {
      _cartService.removeItem(index);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${item.product.nameEn} removed from basket"),
        backgroundColor: Colors.red,
      ),
    );
  }

  bool get _hasNonVegItem {
    return _items.any(
      (item) => item.product.foodType.toLowerCase() == "nonveg",
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,

      // ============================================================
      // APP BAR
      // ============================================================
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text(
                "My Basket",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              elevation: 0,
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.black,
            )
          : null,

      // ============================================================
      // BODY
      // ============================================================
      body: _items.isEmpty
          ? _buildEmptyBasket()
          : Column(
              children: [
                // --------------------------------------------------
                // ITEM COUNT
                // --------------------------------------------------
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Text(
                    "${_cartService.itemCount} item${_cartService.itemCount == 1 ? '' : 's'} in your basket",
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                // --------------------------------------------------
                // CART ITEMS
                // --------------------------------------------------
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      return _buildCartItem(_items[index], index);
                    },
                  ),
                ),

                // --------------------------------------------------
                // SUMMARY
                // --------------------------------------------------
                _buildBasketSummary(),
              ],
            ),
    );
  }

  // ================================================================
  // CART ITEM
  // ================================================================

  Widget _buildCartItem(CartItemModel item, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ------------------------------------------------------
            // IMAGE
            // ------------------------------------------------------
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                item.imageUrl,
                width: 85,
                height: 85,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }

                  return Container(
                    width: 85,
                    height: 85,
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 85,
                    height: 85,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image_not_supported),
                  );
                },
              ),
            ),

            const SizedBox(width: 12),

            // ------------------------------------------------------
            // PRODUCT DETAILS
            // ------------------------------------------------------
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.product.nameEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      IconButton(
                        onPressed: () {
                          _removeItem(index);
                        },
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        tooltip: "Remove",
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  Text(
                    "${item.weightLabel} × ${item.quantity}",
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    "₹${item.unitPrice.toStringAsFixed(2)} each",
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),

                  const SizedBox(height: 10),

                  if (item.cookingOptionName != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      "For ${item.cookingOptionName}",
                      style: TextStyle(
                        color: const Color(0xFF198754),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],

                  Row(
                    children: [
                      QuantitySelector(
                        quantity: item.quantity,
                        onAdd: () {
                          _increaseQuantity(index);
                        },
                        onRemove: () {
                          _decreaseQuantity(index);
                        },
                      ),

                      const Spacer(),

                      Text(
                        "₹${item.totalPrice.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================================
  // BASKET SUMMARY
  // ================================================================

  Widget _buildBasketSummary() {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + bottomInset),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          // --------------------------------------------------------
          // SUBTOTAL
          // --------------------------------------------------------
          Row(
            children: [
              const Text("Subtotal", style: TextStyle(fontSize: 15)),

              const Spacer(),

              Text(
                "₹${_cartService.totalAmount.toStringAsFixed(2)}",
                style: const TextStyle(fontSize: 15),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // --------------------------------------------------------
          // DELIVERY
          // --------------------------------------------------------
          const Row(
            children: [
              Text("Delivery", style: TextStyle(fontSize: 15)),

              Spacer(),

              Text(
                "FREE",
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          const Divider(),

          const SizedBox(height: 8),

          // --------------------------------------------------------
          // TOTAL
          // --------------------------------------------------------
          Row(
            children: [
              const Text(
                "Total",
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),

              const Spacer(),

              Text(
                "₹${_cartService.totalAmount.toStringAsFixed(2)}",
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // --------------------------------------------------------
          // CHECKOUT BUTTON
          // --------------------------------------------------------
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _startingCheckout
                  ? null
                  : () {
                      if (!_hasNonVegItem) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              "Please add at least one meat item to continue.",
                            ),
                            backgroundColor: Colors.orange,
                          ),
                        );

                        return;
                      }

                      _openAddressSelection();
                    },
              // onPressed: () {
              //   // Checkout will be implemented later.
              //   ScaffoldMessenger.of(context).showSnackBar(
              //     const SnackBar(
              //       content: Text(
              //         "Checkout will be available soon.",
              //       ),
              //     ),
              //   );
              // },
              child: const Text(
                "Proceed to Payment",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddressSelection() async {
    final mobileNumber = FirebaseAuth.instance.currentUser?.phoneNumber;
    if (mobileNumber == null || mobileNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to find your verified mobile number.'),
        ),
      );
      return;
    }

    final address = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => DeliveryAddressScreen(mobileNumber: mobileNumber),
      ),
    );

    if (!mounted) return;
    if (address == null) {
      if (kDebugMode) {
        debugPrint(
          '[checkout] Address selection returned without a selection.',
        );
      }
      return;
    }
    final addressId = address['_addressId'];
    if (addressId is! String || addressId.isEmpty) {
      if (kDebugMode) {
        debugPrint('[checkout] Address returned without a valid document ID.');
      }
      _showCheckoutError('The selected address could not be identified.');
      return;
    }

    if (kDebugMode) {
      debugPrint(
        '[checkout] Address returned; creating payment order for ${_items.length} cart lines.',
      );
    }
    setState(() => _startingCheckout = true);
    try {
      if (kDebugMode) {
        debugPrint('[checkout] Calling createPaymentOrder.');
      }
      final result = await FirebaseFunctions.instance
          .httpsCallable('createPaymentOrder')
          .call({
            'addressId': addressId,
            'items': _items
                .map(
                  (item) => {
                    'productId': item.product.id,
                    'selectedWeight': item.selectedWeight,
                    'quantity': item.quantity,
                  },
                )
                .toList(),
          });
      final order = Map<String, dynamic>.from(result.data as Map);
      _pendingAppOrderId = order['appOrderId'] as String?;
      _checkoutMobileNumber = mobileNumber;
      if (kDebugMode) {
        debugPrint(
          '[checkout] Payment order created; amountPaise=${order['amount']}. Opening Razorpay.',
        );
      }
      _razorpayService.openCheckout(
        keyId: order['keyId'] as String,
        orderId: order['orderId'] as String,
        amount: order['amount'] as int,
        customerName: (address['Name'] ?? '').toString(),
        email: '',
        contact: (address['MobileNumber'] ?? mobileNumber).toString(),
      );
    } on FirebaseFunctionsException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[checkout] createPaymentOrder failed: code=${error.code}, message=${error.message}',
        );
      }
      _showCheckoutError(error.message ?? 'Unable to start payment checkout.');
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[checkout] Checkout failed before Razorpay opened: $error');
      }
      _showCheckoutError('Unable to start payment checkout. Please try again.');
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    var verified = false;
    String? verificationError;
    final appOrderId = _pendingAppOrderId;

    if (appOrderId != null &&
        response.paymentId != null &&
        response.orderId != null &&
        response.signature != null) {
      try {
        final result = await FirebaseFunctions.instance
            .httpsCallable('verifyRazorPayPayment')
            .call({
              'appOrderId': appOrderId,
              'paymentId': response.paymentId,
              'orderId': response.orderId,
              'signature': response.signature,
            });
        verified = result.data['status'] == 'paid';
      } catch (error) {
        verificationError = error is FirebaseFunctionsException
            ? error.message
            : 'Payment verification is pending.';
      }
    } else {
      verificationError = 'Payment response is incomplete.';
    }

    if (verified) _cartService.clearCart();
    _returnToHome({
      'status': verified ? 'paid' : 'verification_pending',
      'appOrderId': appOrderId,
      'paymentId': response.paymentId,
      'orderId': response.orderId,
      'signature': response.signature,
      'verified': verified,
      'message': verificationError,
    });
  }

  void _handlePaymentFailure(PaymentFailureResponse response) {
    _returnToHome({
      'status': 'failed',
      'appOrderId': _pendingAppOrderId,
      'code': response.code,
      'message': response.message,
      'error': response.error?.toString(),
    });
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('External wallet selected: ${response.walletName ?? ''}'),
      ),
    );
  }

  void _returnToHome(Map<String, dynamic> paymentResponse) {
    final mobileNumber = _checkoutMobileNumber;
    if (!mounted || mobileNumber == null) return;
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => HomePage(
          mobileNumber: mobileNumber,
          paymentResponse: paymentResponse,
        ),
      ),
      (_) => false,
    );
  }

  void _showCheckoutError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ================================================================
  // EMPTY BASKET
  // ================================================================

  Widget _buildEmptyBasket() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shopping_basket_outlined,
              size: 80,
              color: Colors.grey.shade400,
            ),

            const SizedBox(height: 20),

            const Text(
              "Your basket is empty",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            Text(
              "Add some delicious items to your basket.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
            ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Continue Shopping"),
            ),
          ],
        ),
      ),
    );
  }
}
