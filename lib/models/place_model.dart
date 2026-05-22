class PlaceModel {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final String? phoneNumber;
  final String? website;
  final double? rating;
  final bool? isOpenNow;
  final String? address;
  final String? primaryType;
  final List<String> photoNames;

  PlaceModel({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.phoneNumber,
    this.website,
    this.rating,
    this.isOpenNow,
    this.address,
    this.primaryType,
    required this.photoNames,
  });

  // สำหรับอ่านค่าจาก Google Maps API (เหมือนเดิม)
  factory PlaceModel.fromJson(Map<String, dynamic> json) {
    return PlaceModel(
      id: json['id'] ?? '',
      name: json['displayName']?['text'] ?? 'ไม่ระบุชื่อร้าน',
      lat: (json['location']?['latitude'] as num?)?.toDouble() ?? 0.0,
      lng: (json['location']?['longitude'] as num?)?.toDouble() ?? 0.0,
      phoneNumber: json['nationalPhoneNumber'],
      website: json['websiteUri'],
      rating: (json['rating'] as num?)?.toDouble(),
      isOpenNow: json['regularOpeningHours']?['openNow'],
      address: json['shortFormattedAddress'],
      primaryType: json['primaryType'],
      photoNames: (json['photos'] as List?)?.map((p) => p['name'] as String).toList() ?? [],
    );
  }

  // เพิ่ม Factory สำหรับอ่านค่าจาก Firebase (สำคัญมาก!)
  factory PlaceModel.fromFirestore(Map<String, dynamic> data) {
    return PlaceModel(
      id: data['id'] ?? '',
      name: data['name'] ?? 'ไม่ระบุชื่อร้าน',
      lat: (data['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0.0,
      phoneNumber: data['phoneNumber'],
      website: data['website'],
      rating: (data['rating'] as num?)?.toDouble(),
      isOpenNow: data['isOpenNow'],
      address: data['address'],
      primaryType: data['primaryType'],
      photoNames: (data['photoNames'] as List?)?.map((e) => e.toString()).toList() ?? [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'lat': lat,
      'lng': lng,
      'phoneNumber': phoneNumber,
      'website': website,
      'rating': rating,
      'isOpenNow': isOpenNow,
      'address': address,
      'primaryType': primaryType,
      'photoNames': photoNames,
    };
  }
}