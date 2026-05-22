import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/place_model.dart';

class PlacesService {
  final String apiKey = "AIzaSyCmejxP0vUls5iKBv2BxZ9i7UsatSjrWT0"; // ◄ API Key ของคุณ
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  Future<List<PlaceModel>> searchNearbyPlaces({
    required double latitude,
    required double longitude,
    required double radiusInMeters,
    List<String>? includedTypes, // เปลี่ยนจากบังคับส่ง เป็นส่งค่าว่างได้เพื่อสแกนทั้งหมด
    bool requirePhone = false,
    bool requireWebsite = false,
    bool requireOpenNow = false,
  }) async {
    
    final String url = 'https://places.googleapis.com/v1/places:searchNearby';
    
    final Map<String, dynamic> requestBody = {
      "maxResultCount": 20, // ดึงมาสูงสุด 20 หมุดรอบตัว
      "locationRestriction": {
        "circle": {
          "center": {"latitude": latitude, "longitude": longitude},
          "radius": radiusInMeters
        }
      }
    };

    // ถ้ามีระบุหมวดหมู่ค่อยใส่ ถ้าไม่มีมันจะดึงทุกประเภทที่เจอ
    if (includedTypes != null && includedTypes.isNotEmpty) {
      requestBody["includedTypes"] = includedTypes;
    }

    final Map<String, String> headers = {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': apiKey,
      // เพิ่ม places.primaryType ใน FieldMask
      'X-Goog-FieldMask': 'places.id,places.displayName,places.location,places.nationalPhoneNumber,places.websiteUri,places.rating,places.regularOpeningHours.openNow,places.shortFormattedAddress,places.primaryType,places.photos'
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> placesJson = data['places'] ?? [];

        List<PlaceModel> results = [];

        for (var item in placesJson) {
          final place = PlaceModel.fromJson(item);

          if (requirePhone && (place.phoneNumber == null || place.phoneNumber!.isEmpty)) continue;
          if (requireWebsite && (place.website == null || place.website!.isEmpty)) continue;
          if (requireOpenNow && (place.isOpenNow == null || place.isOpenNow == false)) continue;

          results.add(place);

          // อัปเดต Cache เงียบๆ
          _firestore.collection('maprizm_cache').doc(place.id).set(
            {
              ...place.toMap(),
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
        return results;
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // ฟังก์ชันดึง URL รูปภาพ
  String getPhotoUrl(String photoName, {int maxWidth = 400}) {
    return 'https://places.googleapis.com/v1/$photoName/media?key=$apiKey&maxWidthPx=$maxWidth';
  }

  Future<void> toggleBookmark(PlaceModel place, bool isCurrentlySaved) async {
    final docRef = _firestore.collection('saved_leads').doc(place.id);
    if (isCurrentlySaved) {
      await docRef.delete();
    } else {
      await docRef.set({
        ...place.toMap(),
        'savedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Stream<List<PlaceModel>> streamSavedLeads() {
    return _firestore.collection('saved_leads')
        .orderBy('savedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => PlaceModel.fromFirestore(doc.data())).toList();
    });
  }
}