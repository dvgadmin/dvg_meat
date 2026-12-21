import 'package:dvg_meat/widgets/cooking_assistant_popup.dart';
import 'package:flutter/material.dart';
import '../models/product_model.dart';
import '../services/recommendation_service.dart';
import '../services/cart_service.dart';

class ProductDetailsPage extends StatefulWidget {
  final ProductModel product;
  final String language;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onLogoutPressed;

  const ProductDetailsPage({
    super.key,
    required this.product,
    required this.language,
    required this.onTabSelected,
    required this.onLogoutPressed,
  });

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  int quantity = 1;
  String selectedWeight = "1 Kg";
  late String selectedLanguage;
  // final RecommendationService _recommendationService =
  // RecommendationService();
  List<ProductModel> recommendations = [];
  late ProductModel currentProduct;
  final CartService _cartService = CartService();

  @override
  void initState() {
    super.initState();

    selectedLanguage = widget.language;
    currentProduct = widget.product;
  }

  void onRecommendationSelected(ProductModel product) {
    print("=================================");
    print("Selected Product : ${product.nameEn}");
    print("ID : ${product.id}");
    print("Unit : ${product.unit}");
    print("Purchase Options : ${product.purchaseOptions}");
    print("=================================");

    setState(() {
      currentProduct = product;
      quantity = 1;
      selectedWeight = "";
    });
  }

  // Future<void> loadRecommendations() async {

  //   recommendations = await _recommendationService
  //       .getRecommendations(currentProduct.id);

  // }

  Future<void> _testRecommendations() async {
    final service = RecommendationService();

    final products = await service.getRecommendationsForCooking(
      productId: "Broiler Without Skin", // Change if needed
      cookingOptionId: "biryani", // Change if needed
    );

    print("==================================");
    print("Recommendations Found: ${products.length}");
    print("==================================");

    for (final product in products) {
      print(product.nameEn);
    }
  }

  String getDeliveryDate() {
    final now = DateTime.now();

    // Saturday after 6 PM
    if (now.weekday == DateTime.saturday && now.hour >= 18) {
      final nextSunday = now.add(const Duration(days: 8));
      return "${nextSunday.day}/${nextSunday.month}/${nextSunday.year}";
    }

    // Sunday
    if (now.weekday == DateTime.sunday) {
      return "${now.day}/${now.month}/${now.year}";
    }

    // Days until Sunday
    final daysUntilSunday = DateTime.sunday - now.weekday;
    final sunday = now.add(Duration(days: daysUntilSunday));

    return "${sunday.day}/${sunday.month}/${sunday.year}";
  }

  int _weightToGrams(String weight) {
    final value = weight
        .replaceAll("Kg", "")
        .replaceAll("kg", "")
        .replaceAll("g", "")
        .trim();

    if (weight.toLowerCase().contains("kg")) {
      return (double.parse(value) * 1000).toInt();
    }

    return int.parse(value);
  }

  Future<void> _addToCartAndOpenAssistant() async {
    await showCookingAssistantPopup(
      context,
      currentProduct,
      selectedWeight: _weightToGrams(selectedWeight),
      quantity: quantity,
      onViewBasket: () => widget.onTabSelected(1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = currentProduct;
    print("BUILD -> ${product.nameEn}");
    print("BUILD Purchase Options -> ${product.purchaseOptions}");
    final displayWeights = product.purchaseOptions.map((option) {
      if (product.unit == "g") {
        return "${option}g";
      }

      if (option >= 1000) {
        return "${option ~/ 1000} Kg";
      }

      return "${option}g";
    }).toList();
    print("Current Product : ${product.nameEn}");
    print("Purchase Options : ${product.purchaseOptions}");
    print("Display Weights : $displayWeights");
    if (displayWeights.isNotEmpty) {
      if (!displayWeights.contains(selectedWeight)) {
        selectedWeight = displayWeights.first;
      }
    } else {
      selectedWeight = "";
    }
    //     final displayWeights =
    //     product.unit.toLowerCase() == "g"
    //         ? gweights
    //         : weights;
    // double selectedMultiplier = 1.0;

    // switch (selectedWeight) {
    //     case "100g":
    //     selectedMultiplier = 0.10;
    //     break;

    //   case "200g":
    //     selectedMultiplier = 0.20;
    //     break;

    //   case "250g":
    //     selectedMultiplier = 0.25;
    //     break;

    //   case "500g":
    //     selectedMultiplier = 0.5;
    //     break;

    //   case "1 Kg":
    //     selectedMultiplier = 1.0;
    //     break;

    //   case "2 Kg":
    //     selectedMultiplier = 2.0;
    //     break;
    // }
    double selectedMultiplier;

    if (selectedWeight.contains("Kg")) {
      selectedMultiplier = double.parse(
        selectedWeight.replaceAll("Kg", "").trim(),
      );
    } else {
      selectedMultiplier =
          double.parse(selectedWeight.replaceAll("g", "").trim()) / 1000;
    }
    final double totalWeight = selectedMultiplier * quantity;
    final double totalPrice = product.price * totalWeight;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 0,
        backgroundColor: const Color(0xFF198754),
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'DVG Meat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: widget.onLogoutPressed,
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SafeArea(
            bottom: false,
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(blurRadius: 8, color: Colors.black12)],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _addToCartAndOpenAssistant,
                      icon: const Icon(Icons.shopping_cart_outlined),
                      label: const Text("Add to Cart"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF198754),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 55),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _addToCartAndOpenAssistant,
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: const Text("Buy Now"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF198754),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 55),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          BottomNavigationBar(
            currentIndex: 0,
            type: BottomNavigationBarType.fixed,
            backgroundColor: const Color(0xFF24543B),
            selectedItemColor: const Color(0xFFB7E4C7),
            unselectedItemColor: Colors.white70,
            onTap: widget.onTabSelected,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.shopping_basket_outlined),
                label: 'Basket',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.notifications_outlined),
                label: 'Notifications',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.receipt_long_outlined),
                label: 'Order History',
              ),
            ],
          ),
        ],
      ),

      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 320,
              child: Hero(
                tag: product.id,
                child: product.imageUrl.isNotEmpty
                    ? Image.network(product.imageUrl, fit: BoxFit.cover)
                    : Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: Icon(Icons.image_not_supported, size: 70),
                        ),
                      ),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedLanguage == "ta" ? product.nameTa : product.nameEn,
                    style: const TextStyle(
                      fontSize: 24,
                      height: 1.15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(Icons.star, color: Colors.orange, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        product.rating.toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        "(${product.ratingCount} Reviews)",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          "₹${product.price.toStringAsFixed(0)}/${product.unit}",
                          style: const TextStyle(
                            color: Colors.green,
                            fontSize: 26,
                            height: 1.1,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 9,
                            color: product.stock ? Colors.green : Colors.red,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            product.stock ? "In Stock" : "Out of Stock",
                            style: TextStyle(
                              color: product.stock ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const Divider(height: 20),

                  const Text(
                    "Description",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    selectedLanguage == "ta"
                        ? product.descriptionTa
                        : product.descriptionEn,
                    style: TextStyle(
                      height: 1.45,
                      color: Colors.grey.shade700,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // const Text(
                  //   "Select Weight",
                  //   style: TextStyle(
                  //     fontWeight: FontWeight.bold,
                  //     fontSize: 18,
                  //   ),
                  // ),

                  // const SizedBox(height: 15),

                  // Wrap(
                  //   spacing: 10,
                  //   children: weights.map((weight) {
                  //     final selected =
                  //         selectedWeight == weight;

                  //     return ChoiceChip(
                  //       label: Text(weight),
                  //       selected: selected,
                  //       onSelected: (_) {
                  //         setState(() {
                  //           selectedWeight = weight;
                  //         });
                  //       },
                  //     );
                  //   }).toList(),
                  // ),

                  // const SizedBox(height: 30),
                  if (product.unit == "kg" || product.unit == "g") ...[
                    const Text(
                      "Select Weight",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),

                    const SizedBox(height: 15),

                    Wrap(
                      spacing: 10,
                      children: displayWeights.map((weight) {
                        final selected = selectedWeight == weight;

                        return ChoiceChip(
                          label: Text(weight),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              selectedWeight = weight;
                            });
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 25),
                  ],
                  const Text(
                    "Quantity",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),

                  const SizedBox(height: 15),

                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () {
                            if (quantity > 1) {
                              setState(() {
                                quantity--;
                              });
                            }
                          },
                          icon: const Icon(Icons.remove),
                        ),

                        Text(
                          quantity.toString(),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        IconButton(
                          onPressed: () {
                            setState(() {
                              quantity++;
                            });
                          },
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),

                  Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Order Summary",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 15),

                          // Row(
                          //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          //   children: [
                          //     const Text("Selected Weight"),
                          //     Text(selectedWeight),
                          //   ],
                          // ),
                          if (product.unit.toLowerCase() == "kg")
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    "Selected Weight",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    selectedWeight,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 10),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Quantity"),
                              Text(quantity.toString()),
                            ],
                          ),

                          // const Divider(height: 25),

                          // Row(
                          //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          //   children: [
                          //     const Text(
                          //       "Total Weight",
                          //       style: TextStyle(fontWeight: FontWeight.bold),
                          //     ),
                          //     Text("${totalWeight.toStringAsFixed(2)} Kg"),
                          //   ],
                          // ),
                          if (product.unit.toLowerCase() == "kg") ...[
                            const Divider(height: 25),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Total Weight",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  product.unit == "g"
                                      ? "${(totalWeight * 1000).toInt()} g"
                                      : "${totalWeight.toStringAsFixed(2)} Kg",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "Total Amount",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                              Text(
                                "₹${totalPrice.toStringAsFixed(0)}",
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // const SizedBox(height: 30),

                  // Card(
                  //   elevation: 0,
                  //   color: Colors.green.shade50,
                  //   child: ListTile(
                  //     leading: const Icon(
                  //       Icons.delivery_dining,
                  //       color: Colors.green,
                  //     ),
                  //     title: const Text("Delivery"),
                  //     subtitle: const Text(
                  //       "Delivered in 30-45 mins",
                  //     ),
                  //   ),
                  // ),
                  Card(
                    elevation: 1,
                    child: ListTile(
                      leading: const Icon(
                        Icons.local_shipping,
                        color: Colors.green,
                      ),
                      title: const Text(
                        "Next Delivery",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        "Sunday (${getDeliveryDate()})\nOrder before Saturday 6:00 PM",
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    "Why choose DVG Meat?",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 15),

                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 8),
                      Text("Farm Fresh"),
                    ],
                  ),

                  SizedBox(height: 10),

                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 8),
                      Text("Hygienically Packed"),
                    ],
                  ),

                  SizedBox(height: 10),

                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 8),
                      Text("Premium Quality"),
                    ],
                  ),

                  SizedBox(height: 10),

                  const Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green),
                      SizedBox(width: 8),
                      Text("Fresh Everyday"),
                    ],
                  ),

                  // RecommendationSection(
                  //   productId: currentProduct.id,
                  //   onProductSelected: onRecommendationSelected,
                  // ),
                  // const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
