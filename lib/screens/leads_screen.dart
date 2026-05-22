import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/place_model.dart';
import '../services/places_service.dart';
import 'place_detail_screen.dart';

class LeadsScreen extends StatefulWidget {
  final List<PlaceModel> searchResults;
  const LeadsScreen({super.key, required this.searchResults});

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen> {
  final PlacesService _placesService = PlacesService();
  String _selectedCategory = 'all';

  @override
  Widget build(BuildContext context) {
    // ดึงรายการที่บันทึกไว้จาก Firebase
    return StreamBuilder<List<PlaceModel>>(
      stream: _placesService.streamSavedLeads(),
      builder: (context, snapshot) {
        final savedLeads = snapshot.data ?? [];
        final savedIds = savedLeads.map((e) => e.id).toSet();
        
        // รวบรวมหมวดหมู่จากผลการค้นหา
        final categories = {'all', ...widget.searchResults.map((e) => e.primaryType ?? 'other')};

        return DefaultTabController(
          length: 2, // กำหนดจำนวนแท็บเป็น 2
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Leads Dashboard'),
              bottom: const TabBar(
                tabs: [
                  Tab(icon: Icon(Icons.search), text: 'ผลการค้นหา'),
                  Tab(icon: Icon(Icons.bookmark), text: 'บันทึกไว้'),
                ],
              ),
            ),
            body: Column(
              children: [
                // แถบกรองหมวดหมู่
                _buildCategoryFilter(categories),
                
                // เนื้อหาของแต่ละแท็บ
                Expanded(
                  child: TabBarView(
                    children: [
                      // แท็บที่ 1: ผลการค้นหา
                      _buildPlaceList(widget.searchResults, savedIds),
                      // แท็บที่ 2: รายการที่บันทึกไว้
                      _buildPlaceList(savedLeads, savedIds),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCategoryFilter(Set<String> categories) {
    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: categories.map((cat) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(cat == 'all' ? 'ทั้งหมด' : cat.replaceAll('_', ' ')),
            selected: _selectedCategory == cat,
            onSelected: (_) => setState(() => _selectedCategory = cat),
          ),
        )).toList(),
      ),
    );
  }

  Widget _buildPlaceList(List<PlaceModel> items, Set<String> savedIds) {
    // กรองตามหมวดหมู่
    final filtered = _selectedCategory == 'all' 
        ? items 
        : items.where((i) => (i.primaryType ?? 'other') == _selectedCategory).toList();

    if (filtered.isEmpty) {
      return const Center(child: Text('ไม่มีข้อมูลในหมวดหมู่นี้'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final item = filtered[index];
        final isSaved = savedIds.contains(item.id);
        
        return GestureDetector(
          onTap: () => Navigator.push(
            context, 
            MaterialPageRoute(builder: (_) => PlaceDetailScreen(place: item))
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor, 
              borderRadius: BorderRadius.circular(20), 
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]
            ),
            child: Column(
              children: [
                if (item.photoNames.isNotEmpty)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    child: CachedNetworkImage(
                      imageUrl: _placesService.getPhotoUrl(item.photoNames[0]),
                      height: 150, width: double.infinity, fit: BoxFit.cover,
                      placeholder: (_, _) => const Center(child: CircularProgressIndicator()),
                      errorWidget: (_, _, __) => const Icon(Icons.error),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(item.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: Icon(
                          isSaved ? Icons.bookmark : Icons.bookmark_border, 
                          color: isSaved ? Colors.blue : null
                        ),
                        onPressed: () => _placesService.toggleBookmark(item, isSaved),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}