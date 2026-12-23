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

  static Future<GeoPoint?> getAreaLocation(String pinCode, String area) async {
    final areaDocument = await FirebaseFirestore.instance
        .collection('ServiceArea')
        .doc('pincode')
        .collection('pincode')
        .doc(pinCode)
        .collection(pinCode)
        .doc(area)
        .get();
    final data = areaDocument.data();
    if (data == null) return null;

    for (final fieldName in ['location', 'coordinates']) {
      final location = _toGeoPoint(data[fieldName]);
      if (location != null) return location;
    }

    return _toGeoPoint(data);
  }

  static GeoPoint? _toGeoPoint(Object? value) {
    if (value is GeoPoint) return value;

    if (value is List &&
        value.length >= 2 &&
        value[0] is num &&
        value[1] is num) {
      return GeoPoint(
        (value[0] as num).toDouble(),
        (value[1] as num).toDouble(),
      );
    }

    if (value is Map) {
      final latitude = value['latitude'] ?? value['lat'];
      final longitude = value['longitude'] ?? value['lng'] ?? value['lon'];
      if (latitude is num && longitude is num) {
        return GeoPoint(latitude.toDouble(), longitude.toDouble());
      }
    }

    return null;
  }
}
