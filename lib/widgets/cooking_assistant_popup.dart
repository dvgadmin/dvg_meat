import 'package:confetti/confetti.dart';
import 'package:dvg_meat/models/product_model.dart';
import 'package:dvg_meat/widgets/recommendation_header.dart';
import 'package:dvg_meat/widgets/recommendation_product_card.dart';
import 'package:flutter/material.dart';
import 'package:dvg_meat/models/cooking_option_model.dart';
import 'package:dvg_meat/services/cooking_option_service.dart';
import 'package:dvg_meat/services/recommendation_service.dart';
import 'package:dvg_meat/services/cart_service.dart';

class CookingAssistantPopup extends StatefulWidget {
  final ProductModel product;
  final int selectedWeight;
  final int quantity;
  final VoidCallback onViewBasket;

  const CookingAssistantPopup({
    super.key,
    required this.product,
    required this.selectedWeight,
    required this.quantity,
    required this.onViewBasket,
  });

  @override
  State<CookingAssistantPopup> createState() =>
      _CookingAssistantPopupState();
}

class _CookingAssistantPopupState
    extends State<CookingAssistantPopup> {
final CookingOptionService _service = CookingOptionService();
late Future<List<CookingOptionModel>> _futureCookingOptions;
bool _showRecommendations = false;
final bool _loadingRecommendations = false;
int? _expandedRecommendationIndex;

final RecommendationService _recommendationService =
    RecommendationService();
List<ProductModel> _recommendations = [];

final ConfettiController _confettiController =
    ConfettiController(duration: const Duration(seconds: 2));

  String? _selectedCookingOptionId;
  String? _selectedCookingOptionName;

final CartService _cartService = CartService();

@override
void initState() {
  super.initState();

  _futureCookingOptions =
      _service.getCookingOptions(widget.product.id);

  WidgetsBinding.instance.addPostFrameCallback((_) {
    _confettiController.play();
  });
}

@override
void dispose() {
  _confettiController.dispose();
  super.dispose();
}

Future<void> _onCookingOptionSelected(
    CookingOptionModel option) async {

  try {

    print("========== OPTION CLICKED ==========");
    print(option.nameEn);

    setState(() {
      _showRecommendations = true;
    });

    _confettiController.play();

    print("UI Updated");

    _selectedCookingOptionId = option.id;
    _selectedCookingOptionName = option.nameEn;

    final isAlreadyAdded = _cartService.containsItem(
      product: widget.product,
      selectedWeight: widget.selectedWeight,
      cookingOptionId: option.id,
    );

    if (isAlreadyAdded) {
      await _showAlreadyAddedDialog(context, widget.product, option.nameEn);
    } else {
      _cartService.addItem(
        product: widget.product,
        imageUrl: widget.product.imageUrl,
        selectedWeight: widget.selectedWeight,
        quantity: widget.quantity,
        cookingOptionId: option.id,
        cookingOptionName: option.nameEn,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "${widget.product.nameEn} added to basket",
            softWrap: true,
            maxLines: null,
            overflow: TextOverflow.visible,
          ),
          backgroundColor: const Color(0xFF198754),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }

    print("Loading recommendations...");

    final products =
        await _recommendationService.getRecommendationsForCooking(
      productId: widget.product.id,
      cookingOptionId: option.id,
    );

for (final p in products) {
  print("======================");
  print(p.nameEn);
  print("Image URL: ${p.imageUrl}");
}

    print("Recommendations loaded");
    print(products.length);

    setState(() {
      _recommendations = products;
      _showRecommendations = true;
    });

    _confettiController.play();

    print("UI Updated");
  } catch (e, stack) {
    print("ERROR OCCURRED");
    print(e);
    print(stack);
  }
}

Widget _option(CookingOptionModel option) {

  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _onCookingOptionSelected(option),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: Colors.grey.shade300,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [

            Text(
  option.icon,
  style: const TextStyle(fontSize: 24),
),

            const SizedBox(width: 15),

            Expanded(
              child: Text(
                option.nameEn,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
            ),

            const Icon(Icons.arrow_forward_ios,size:16)

          ],
        ),
      ),
    ),
  );
}

Widget _othersOption() {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        const cookingOptionId = "others";
        const cookingOptionName = "Others";

        setState(() {
          _selectedCookingOptionId = cookingOptionId;
          _selectedCookingOptionName = cookingOptionName;
          _recommendations = [];
          _showRecommendations = true;
        });

        final isAlreadyAdded = _cartService.containsItem(
          product: widget.product,
          selectedWeight: widget.selectedWeight,
          cookingOptionId: cookingOptionId,
        );

        if (isAlreadyAdded) {
          await _showAlreadyAddedDialog(context, widget.product, cookingOptionName);
        } else {
          _cartService.addItem(
            product: widget.product,
            imageUrl: widget.product.imageUrl,
            selectedWeight: widget.selectedWeight,
            quantity: widget.quantity,
            cookingOptionId: cookingOptionId,
            cookingOptionName: cookingOptionName,
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: [
            Text("🍽️", style: TextStyle(fontSize: 24)),
            SizedBox(width: 15),
            Expanded(
              child: Text(
                "Others",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    ),
  );
}

// Widget _buildRecommendationScreen() {
//   return Column(
//     mainAxisSize: MainAxisSize.min,
//     children: [
//       RecommendationHeader(
//   productName: widget.product.nameEn,
// ),
//       // const Text(
//       //   "🎉 Added to Basket",
//       //   style: TextStyle(
//       //     fontSize: 22,
//       //     fontWeight: FontWeight.bold,
//       //     color: Colors.green,
//       //   ),
//       // ),

//       // const SizedBox(height: 10),

//       // Text(
//       //   "${widget.product.nameEn} has been added.",
//       //   textAlign: TextAlign.center,
//       // ),

//       // const SizedBox(height: 25),

//       // const Text(
//       //   "Recommended for your recipe",
//       //   style: TextStyle(
//       //     fontSize: 20,
//       //     fontWeight: FontWeight.bold,
//       //   ),
//       // ),

//       // const SizedBox(height: 15),

// //       ..._recommendations.map((product) {
// //         return Card(
// //           margin: const EdgeInsets.only(bottom: 10),
// //           child: ListTile(
// //             leading: ClipRRect(
// //   borderRadius: BorderRadius.circular(8),
// //   child: Image.network(
// //     product.imageUrl,
// //     width: 60,
// //     height: 60,
// //     fit: BoxFit.cover,
// //     loadingBuilder: (context, child, loadingProgress) {
// //       if (loadingProgress == null) return child;

// //       return const SizedBox(
// //         width: 60,
// //         height: 60,
// //         child: Center(
// //           child: CircularProgressIndicator(strokeWidth: 2),
// //         ),
// //       );
// //     },
// //     errorBuilder: (context, error, stackTrace) {
// //       return Container(
// //         width: 60,
// //         height: 60,
// //         color: Colors.grey.shade200,
// //         child: const Icon(Icons.image_not_supported),
// //       );
// //     },
// //   ),
// // ),
// //             title: Text(product.nameEn),
// //             subtitle: Text("₹${product.price}"),
// //             trailing: ElevatedButton(
// //               onPressed: () {
// //                 // We'll implement this later
// //               },
// //               child: const Text("Add"),
// //             ),
// //           ),
// //         );
// //       })
// ..._recommendations.map((product) {
//   return RecommendationProductCard(
//     product: product,
//     onAddToCart: () {
//       // Cart integration later
//     },
//   );
// }).toList(),

//       const SizedBox(height: 20),

//       Row(
//         children: [
//           Expanded(
//             child: OutlinedButton(
//               onPressed: () {
//                 Navigator.pop(context);
//               },
//               child: const Text("Continue Shopping"),
//             ),
//           ),

//           const SizedBox(width: 10),

//           Expanded(
//             child: ElevatedButton(
//               onPressed: () {
//                 // Basket screen later
//                 Navigator.pop(context);
//               },
//               child: const Text("View Basket"),
//             ),
//           ),
//         ],
//       ),
//     ],
//   );
// }
Widget _buildRecommendationScreen() {
  return SizedBox(
    width: MediaQuery.of(context).size.width * 0.95,
    height: MediaQuery.of(context).size.height * 0.85,
    child: Column(
      children: [
        // ==============================
        // HEADER - FIXED
        // ==============================
        RecommendationHeader(
          productName: widget.product.nameEn,
          productImageUrl: widget.product.imageUrl,
        ),

        const Divider(
          height: 1,
        ),

        // ==============================
        // RECOMMENDATIONS - SCROLLABLE
        // ==============================
        Expanded(
          child: _recommendations.isEmpty
              ? const Center(
                  child: Text(
                    "No recommendations available.",
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _recommendations.length,
                  itemBuilder: (context, index) {
                    final product = _recommendations[index];

                    // return RecommendationProductCard(
                    //   product: product,
                    //   onAddToCart: () {
                    //     // Cart integration later
                    //   },
                    // );
                    return RecommendationProductCard(
                            product: product,
                            isExpanded: _expandedRecommendationIndex == index,
                            cookingOptionId: _selectedCookingOptionId,
                            cookingOptionName: _selectedCookingOptionName,
                            onTap: () {
                              setState(() {
                                if (_expandedRecommendationIndex == index) {
                                  _expandedRecommendationIndex = null;
                                } else {
                                  _expandedRecommendationIndex = index;
                                }
                              });
                            },
                            onAddToCart: () {
                              // Cart integration later
                            },
                          );
                  },
                ),
        ),

        // ==============================
        // BOTTOM BUTTONS - FIXED
        // ==============================
        const Divider(
          height: 1,
        ),

        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: const Text("Continue Shopping"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF198754),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onViewBasket();
                  },
                  icon: const Icon(Icons.shopping_cart_outlined),
                  label: const Text("View Basket"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF198754),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      child: Stack(
        children: [
          Center(
            child: Container(
              width: MediaQuery.of(context).size.width * .90,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: _showRecommendations
    ? _buildRecommendationScreen()
    : Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            const Text(
              "🍗 How are you cooking today?",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              "Select your cooking style",
              style: TextStyle(
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 25),

FutureBuilder<List<CookingOptionModel>>(
  future: _futureCookingOptions,
  builder: (context, snapshot) {

    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (snapshot.hasError) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          "Error : ${snapshot.error}",
          style: const TextStyle(color: Colors.red),
        ),
      );
    }

    final options = snapshot.data ?? [];

    if (options.isEmpty) {
      return Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text("No cooking options available."),
          ),
          _othersOption(),
        ],
      );
    }

    return Column(
      children: [
        ...options.map((option) => _option(option)),
        _othersOption(),
      ],
    );
  },
),

          ],
        ),
            ),
          ),

          // ==============================
          // CONFETTI - ANIMATED BURST
          // ==============================
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              particleDrag: 0.05,
              emissionFrequency: 0.05,
              numberOfParticles: 20,
              gravity: 0.1,
              shouldLoop: false,
              colors: const [
                Colors.red,
                Colors.green,
                Colors.blue,
                Colors.yellow,
                Colors.purple,
                Colors.orange,
              ],
              child: const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
  
}

Future<void> showCookingAssistantPopup(
  BuildContext context,
  ProductModel product, {
  required int selectedWeight,
  required int quantity,
  required VoidCallback onViewBasket,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: "",
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),

    pageBuilder: (context, animation, secondaryAnimation) {
      return CookingAssistantPopup(
        product: product,
        selectedWeight: selectedWeight,
        quantity: quantity,
        onViewBasket: onViewBasket,
      );
    },

    transitionBuilder: (
      context,
      animation,
      secondaryAnimation,
      child,
    ) {
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: 0.90,
            end: 1.0,
          ).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
          ),
          child: child,
        ),
      );
    },
  );
}

Future<void> _showAlreadyAddedDialog(
  BuildContext context,
  ProductModel product,
  String purpose,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5EC),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.shopping_basket_outlined,
                  color: Color(0xFF198754),
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                "Already in Basket",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF198754),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "${product.nameEn} for $purpose is already added to the basket.",
                textAlign: TextAlign.center,
                softWrap: true,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                "To change the quantity, increase or decrease it in the basket.",
                textAlign: TextAlign.center,
                softWrap: true,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF198754),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "OK",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
