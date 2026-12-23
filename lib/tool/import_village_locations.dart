import 'package:cloud_firestore/cloud_firestore.dart';

/// Imports village locations into:
/// ServiceArea/pincode/pincode/639005/639005/{VillageName}
///
/// Call importAll() after Firebase.initializeApp() has completed.
class ImportVillageLocations {
  ImportVillageLocations._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const Map<String, Map<String, dynamic>> _villages = {
    'Avuthipalayam': {
      'active': true,
      'location': [10.848003892666007, 78.04387863360014],
    },
    'Chinnakulathupatti': {
      'active': true,
      'location': [10.840403947170651, 78.05292498211705],
    },
    'Nochipatti': {
      'active': true,
      'location': [10.856471372982414, 78.05824744080702],
    },
    'Paganatham': {
      'active': true,
      'location': [10.849582158294997, 78.04392747140174],
    },
    'Rengapalayam': {
      'active': true,
      'location': [10.860984360072157, 78.03101631143856],
    },
    'Vedikaranpatti': {
      'active': true,
      'location': [10.863026844949736, 78.04907810692119],
    },
  };

  /// Creates or updates all six village documents.
  /// Existing fields not listed here are preserved.
  static Future<void> importAll() async {
    final villageCollection = _firestore
        .collection('ServiceArea')
        .doc('pincode')
        .collection('pincode')
        .doc('639005')
        .collection('639005');

    final batch = _firestore.batch();

    for (final entry in _villages.entries) {
      batch.set(
        villageCollection.doc(entry.key),
        entry.value,
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }
}
