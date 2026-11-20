import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:dvg_meat/screens/home_page.dart';
import 'package:dvg_meat/screens/mobile_login_screen.dart';
import 'package:dvg_meat/screens/registration_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleAppAttestWithDeviceCheckFallbackProvider(),
  );
  print("Project ID: ${Firebase.app().options.projectId}");
  print("App ID: ${Firebase.app().options.appId}");
  print("API Key: ${Firebase.app().options.apiKey}");
  print("Storage Bucket: ${Firebase.app().options.storageBucket}");

  // Run only once when you want to import
  //  await FirestoreImporter().importProducts();
  //  await FirestoreImporterRecommendation().importProducts();
  //  await CookingOptionsImporter().importCookingOptions(); // Replace with the actual product ID you want to import cooking options for
  //    await RecommendationImporter().importRecommendations(); // Import recommendations for all products
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => MobileLoginScreen(
          onVerified: (mobileNumber) async {
            final customerId = mobileNumber.replaceFirst(RegExp(r'^\+91'), '');
            final customer = await FirebaseFirestore.instance
                .collection('CustomerDetails')
                .doc(customerId)
                .get();

            if (!context.mounted) return;

            final destination = customer.exists
                ? HomePage(mobileNumber: mobileNumber)
                : RegistrationScreen(mobileNumber: mobileNumber);

            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute<void>(builder: (_) => destination),
              (_) => false,
            );
          },
        ),
      ),
    );
  }
}
