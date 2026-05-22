import 'package:geolocator/geolocator.dart';

class LocationService {
  // ฟังก์ชันหลักในการดึงพิกัดปัจจุบันของเครื่อง
  Future<Position?> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 1. ตรวจสอบว่าเครื่องผู้ใช้เปิดใช้งาน GPS อยู่หรือไม่
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    // 2. ตรวจสอบและขอสิทธิ์การเข้าถึงตำแหน่ง (Location Permission)
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    // 3. ดึงพิกัดความละเอียดระดับสูง (High Accuracy) กลับไปใช้งาน
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // อัปเดตพิกัดเมื่อขยับตัวเกิน 10 เมตร
        ),
      );
    } catch (e) {
      return null;
    }
  }
}