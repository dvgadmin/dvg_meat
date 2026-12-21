import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/cart_service.dart';
import '../widgets/banner_slider.dart';
import '../widgets/category_section.dart';
import '../widgets/product_grid.dart';
import 'basket_screen.dart';
import 'mobile_login_screen.dart';
import 'notifications_screen.dart';
import 'order_history_screen.dart';

class HomePage extends StatefulWidget {
  final String mobileNumber;
  final Map<String, dynamic>? paymentResponse;
  final String? initialCustomerName;
  final bool isNewCustomer;

  const HomePage({
    super.key,
    required this.mobileNumber,
    this.paymentResponse,
    this.initialCustomerName,
    this.isNewCustomer = false,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedCategory = "Broiler";
  int _selectedTabIndex = 0;

  /// en / ta
  String selectedLanguage = "en";

  String get _customerId =>
      widget.mobileNumber.replaceFirst(RegExp(r'^\+91'), '');

  Stream<DocumentSnapshot<Map<String, dynamic>>> get _customerStream =>
      FirebaseFirestore.instance
          .collection('CustomerDetails')
          .doc(_customerId)
          .snapshots();

  @override
  void initState() {
    super.initState();
    final response = widget.paymentResponse;
    if (response != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final status = response['status'];
        final paymentId = response['paymentId'];
        final message = switch (status) {
          'paid' =>
            'Payment successful${paymentId == null ? '' : ' ($paymentId)'}',
          'failed' =>
            'Payment failed: ${response['message'] ?? 'Please try again.'}',
          _ => 'Payment received; verification is pending.',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 6),
          ),
        );
      });
    }
  }

  Future<void> _logout() async {
    final navigator = Navigator.of(context);
    try {
      await FirebaseAuth.instance.signOut();
      CartService().clearCart();
      if (!mounted) return;

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => MobileLoginScreen(
            onVerified: (mobileNumber, customerName, isNewCustomer) async {
              navigator.pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => HomePage(
                    mobileNumber: mobileNumber,
                    initialCustomerName: customerName,
                    isNewCustomer: isNewCustomer,
                  ),
                ),
                (_) => false,
              );
            },
          ),
        ),
        (_) => false,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Unable to log out.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      appBar: AppBar(
        backgroundColor: const Color(0xFF063B24),
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: SizedBox(
          width: 240,
          height: kToolbarHeight,
          child: Center(
            child: SizedBox(
              width: 166,
              height: 40,
              child: ClipRect(
                child: Image.asset(
                  'assets/images/dvg-nexora-logo-transparent.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF24543B),
        selectedItemColor: const Color(0xFFB7E4C7),
        unselectedItemColor: Colors.white70,
        onTap: (index) => setState(() => _selectedTabIndex = index),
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

      body: IndexedStack(
        index: _selectedTabIndex,
        children: [
          SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: _customerStream,
                    builder: (context, snapshot) {
                      final data = snapshot.data?.data();
                      final name = data?['Name']?.toString().trim();
                      final initialName = widget.initialCustomerName?.trim();
                      final displayName = name?.isNotEmpty == true
                          ? name!
                          : initialName?.isNotEmpty == true
                          ? initialName!
                          : 'Customer';

                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 22,
                                backgroundColor: Color(0xFF198754),
                                child: Icon(
                                  Icons.person_outline,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.isNewCustomer
                                          ? 'Welcome to DVG Meat, $displayName!'
                                          : 'Welcome back, $displayName!',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF30363B),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    const Text(
                                      'DVG Meat • Fresh Orders',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF198754),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  const BannerSlider(),

                  const SizedBox(height: 20),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3EC),
                        borderRadius: BorderRadius.circular(8),
                        border: const Border(
                          left: BorderSide(color: Color(0xFF198754), width: 4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            selectedLanguage == "en"
                                ? "Product List"
                                : "பொருட்கள்",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.arrow_forward_ios, size: 16),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  CategorySection(
                    //                language: selectedLanguage,
                    onCategorySelected: (category) {
                      debugPrint("Selected Category = $category");
                      setState(() {
                        selectedCategory = category;
                      });
                    },
                  ),

                  const SizedBox(height: 20),

                  ProductGrid(
                    folderName: selectedCategory,
                    language: selectedLanguage,
                    onTabSelected: (index) {
                      setState(() => _selectedTabIndex = index);
                      Navigator.of(context).pop();
                    },
                    onLogoutPressed: _logout,
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          const BasketScreen(showAppBar: false),
          const NotificationsScreen(),
          const OrderHistoryScreen(showAppBar: false),
        ],
      ),
    );
  }
}

// import 'package:flutter/material.dart';
// import '../widgets/category_section.dart';
// import '../widgets/product_grid.dart';
// import '../widgets/banner_slider.dart';

// class HomePage extends StatefulWidget {
//   const HomePage({super.key});

//   @override
//   State<HomePage> createState() => _HomePageState();
// }

// class _HomePageState extends State<HomePage> {

//   /// Default folder
//   String selectedCategory = "Broiler";

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.white,

//       bottomNavigationBar: BottomNavigationBar(
//         type: BottomNavigationBarType.fixed,
//         selectedItemColor: Colors.green,
//         unselectedItemColor: Colors.grey,
//         items: const [
//           BottomNavigationBarItem(icon: Icon(Icons.home), label: ''),
//           BottomNavigationBarItem(icon: Icon(Icons.explore), label: ''),
//           BottomNavigationBarItem(icon: Icon(Icons.shopping_cart), label: ''),
//           BottomNavigationBarItem(icon: Icon(Icons.notifications), label: ''),
//           BottomNavigationBarItem(icon: Icon(Icons.person), label: ''),
//         ],
//       ),

//       body: SafeArea(
//         child: SingleChildScrollView(
//           child: Column(
//             children: [

//               /// Search Bar
//               Padding(
//                 padding: const EdgeInsets.all(16),
//                 child: TextField(
//                   decoration: InputDecoration(
//                     hintText: "Search",
//                     prefixIcon: const Icon(Icons.search),
//                     border: OutlineInputBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                   ),
//                 ),
//               ),

//               const SizedBox(height: 15),

//               /// Banner
//                const BannerSlider(),

//               const SizedBox(height: 20),

//               const Padding(
//                 padding: EdgeInsets.symmetric(horizontal: 16),
//                 child: Row(
//                   children: [
//                     Text(
//                       "Product List",
//                       style: TextStyle(
//                         fontWeight: FontWeight.bold,
//                         fontSize: 18,
//                       ),
//                     ),
//                     Spacer(),
//                     Icon(Icons.arrow_forward_ios, size: 16),
//                   ],
//                 ),
//               ),

//               const SizedBox(height: 15),

//               /// Categories from Firebase
//               CategorySection(
//                 onCategorySelected: (category) {
//                   setState(() {
//                     selectedCategory = category;
//                   });
//                 },
//               ),

//               const SizedBox(height: 20),

//               /// Dynamic products
//               ProductGrid(
//                 folderName: selectedCategory,
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
