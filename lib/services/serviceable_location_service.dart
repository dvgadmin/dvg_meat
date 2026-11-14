import 'package:cloud_firestore/cloud_firestore.dart';

class ServiceableLocationService {
  static Future<List<String>> getPinCodes() async {
    final pinCodes = await FirebaseFirestore.instance
        .collection('ServiceArea')
        .doc('pincode')
        .collection('pincode')
        .get();

print("Pin Codes: ${pinCodes.docs.map((doc) => doc.id).toList()}");
    return pinCodes.docs.map((doc) => doc.id).toList();
  }

  static Future<List<String>> getAreas(String pinCode) async {
    final areas = await FirebaseFirestore.instance
        .collection('ServiceArea')
        .doc('pincode')
        .collection('pincode')
        .doc(pinCode)
        .collection(pinCode)
        .where('active', isEqualTo: true)
        .get();

return areas.docs.map((doc) => doc.id).toList();
  //   return areas.docs.map((area) {
  //     final data = area.data();
  //     const locationFieldNames = [
  //       'area',
  //       'areaName',
  //       'village',
  //       'villageName',
  //       'name',
  //       'location',
  //     ];

  //     for (final fieldName in locationFieldNames) {
  //       final value = data[fieldName];
  //       if (value is String && value.trim().isNotEmpty) return value.trim();
  //     }

  //     for (final value in data.values) {
  //       if (value is String && value.trim().isNotEmpty && value != pinCode) {
  //         return value.trim();
  //       }
  //     }

  //     return area.id;
  //   }).toList();
  // }
}
}
