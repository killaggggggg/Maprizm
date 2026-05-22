import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/place_model.dart';
import '../services/places_service.dart';
import 'package:url_launcher/url_launcher.dart';

class PlaceDetailScreen extends StatelessWidget {
  final PlaceModel place;
  final PlacesService _placesService = PlacesService();

  PlaceDetailScreen({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(place.name)),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ส่วนแสดงรูปภาพแบบสไลด์
            if (place.photoNames.isNotEmpty)
              SizedBox(
                height: 300,
                child: PageView.builder(
                  itemCount: place.photoNames.length,
                  itemBuilder: (context, index) {
                    return CachedNetworkImage(
                      imageUrl: _placesService.getPhotoUrl(place.photoNames[index]),
                      fit: BoxFit.cover,
                    );
                  },
                ),
              ),
            
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('ที่อยู่: ${place.address ?? 'ไม่มีข้อมูล'}'),
                  const SizedBox(height: 16),
                  _buildDetailRow(Icons.phone, 'เบอร์โทรศัพท์', place.phoneNumber ?? 'ไม่มีข้อมูล', () => launchUrl(Uri.parse("tel:${place.phoneNumber}"))),
                  _buildDetailRow(Icons.language, 'เว็บไซต์', place.website ?? 'ไม่มีข้อมูล', () => launchUrl(Uri.parse(place.website!), mode: LaunchMode.externalApplication)),
                  _buildDetailRow(Icons.map, 'เปิดในแผนที่', 'Google Maps', () => launchUrl(Uri.parse("https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}"))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value, style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline)),
      onTap: value != 'ไม่มีข้อมูล' ? onTap : null,
    );
  }
}