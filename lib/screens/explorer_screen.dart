import 'dart:async';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/place_model.dart';
import '../services/location_service.dart';
import '../services/places_service.dart';
import '../main.dart'; 
import 'leads_screen.dart';

class ExplorerScreen extends StatefulWidget {
  const ExplorerScreen({super.key});

  @override
  State<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends State<ExplorerScreen> {
  final LocationService _locationService = LocationService();
  final PlacesService _placesService = PlacesService();

  GoogleMapController? _mapController;
  LatLng? _searchCenter; 
  
  final Set<Marker> _markers = {};
  Set<Circle> _circles = {};
  
  List<PlaceModel> _allScannedPlaces = [];
  List<PlaceModel> _filteredPlaces = [];
  
  bool _isLoading = false;
  Set<String> _savedPlaceIds = {};
  bool _isMapLocked = false;
  MapType _currentMapType = MapType.normal; 
  double _radius = 3000;
  
  bool _filterHasPhone = false;
  bool _filterHasWebsite = false;
  bool _filterIsOpen = false;

  bool _isMenuVisible = false;
  Timer? _menuTimer;
  Offset? _menuPosition;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Set<String> _foundCategories = {};
  String _selectedCategory = 'all'; 

  final Map<String, Map<String, dynamic>> _categoryDict = {
    'restaurant': {'label': 'ร้านอาหาร', 'icon': Icons.restaurant},
    'cafe': {'label': 'คาเฟ่', 'icon': Icons.local_cafe},
    'coffee_shop': {'label': 'ร้านกาแฟ', 'icon': Icons.local_cafe},
    'lodging': {'label': 'ที่พัก', 'icon': Icons.hotel},
    'hotel': {'label': 'โรงแรม', 'icon': Icons.hotel},
    'school': {'label': 'โรงเรียน', 'icon': Icons.school},
    'hospital': {'label': 'โรงพยาบาล', 'icon': Icons.local_hospital},
    'supermarket': {'label': 'ซูเปอร์มาร์เก็ต', 'icon': Icons.local_grocery_store},
    'gas_station': {'label': 'ปั๊มน้ำมัน', 'icon': Icons.local_gas_station},
    'convenience_store': {'label': 'สะดวกซื้อ', 'icon': Icons.store},
    'shopping_mall': {'label': 'ห้างสรรพสินค้า', 'icon': Icons.shopping_bag},
    'store': {'label': 'ร้านค้า', 'icon': Icons.storefront},
    'clothing_store': {'label': 'ร้านเสื้อผ้า', 'icon': Icons.checkroom},
    'pharmacy': {'label': 'ร้านขายยา', 'icon': Icons.local_pharmacy},
    'bank': {'label': 'ธนาคาร', 'icon': Icons.account_balance},
    'atm': {'label': 'ตู้ ATM', 'icon': Icons.atm},
    'tourist_attraction': {'label': 'สถานที่ท่องเที่ยว', 'icon': Icons.attractions},
    'place_of_worship': {'label': 'ศาสนสถาน', 'icon': Icons.temple_buddhist},
    'bakery': {'label': 'เบเกอรี่', 'icon': Icons.cake},
    'bar': {'label': 'บาร์/ผับ', 'icon': Icons.local_bar},
    'beauty_salon': {'label': 'ร้านเสริมสวย', 'icon': Icons.content_cut},
  };

  BitmapDescriptor? _blueDotIcon;

  final String _darkMapStyle = '''
  [
    {"elementType":"geometry","stylers":[{"color":"#212121"}]},
    {"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
    {"elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},
    {"elementType":"labels.text.stroke","stylers":[{"color":"#212121"}]},
    {"featureType":"administrative","elementType":"geometry","stylers":[{"color":"#757575"}]},
    {"featureType":"poi","elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},
    {"featureType":"road","elementType":"geometry.fill","stylers":[{"color":"#2c2c2c"}]},
    {"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#8a8a8a"}]},
    {"featureType":"water","elementType":"geometry","stylers":[{"color":"#000000"}]}
  ]
  ''';

  @override
  void initState() {
    super.initState();
    _initCustomMarker();
    _getUserLocation();
    _listenToSavedLeads();
    themeNotifier.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    themeNotifier.removeListener(_onThemeChanged);
    _menuTimer?.cancel();
    super.dispose();
  }

  void _toggleMenu() {
    setState(() {
      _isMenuVisible = !_isMenuVisible;
    });

    _menuTimer?.cancel();
    if (_isMenuVisible) {
      _updateMenuPosition();
      _menuTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _isMenuVisible = false);
      });
    }
  }

  Future<void> _updateMenuPosition() async {
    if (_mapController != null && _searchCenter != null) {
      ScreenCoordinate screenCoordinate = await _mapController!.getScreenCoordinate(_searchCenter!);
      if (mounted) {
        setState(() {
          _menuPosition = Offset(screenCoordinate.x.toDouble(), screenCoordinate.y.toDouble());
        });
      }
    }
  }

  // ฟังก์ชันใหม่: โฟกัสไปที่ตำแหน่งของหมุด (Pin)
  void _centerMapToPin() {
    if (_searchCenter != null) {
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(_searchCenter!, 17.0));
    }
  }

  Future<void> _initCustomMarker() async {
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    const double size = 40.0; 

    final Paint haloPaint = Paint()
      ..color = const Color(0xFF4285F4).withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, haloPaint);

    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawShadow(
      Path()..addOval(Rect.fromCircle(center: const Offset(size / 2, size / 2), radius: 10.0)),
      Colors.black, 2, true
    );
    canvas.drawCircle(const Offset(size / 2, size / 2), 10.0, borderPaint);

    final Paint corePaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(size / 2, size / 2), 7.0, corePaint);

    final ui.Image image = await pictureRecorder.endRecording().toImage(size.toInt(), size.toInt());
    final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    
    if (byteData != null) {
      setState(() {
        _blueDotIcon = BitmapDescriptor.fromBytes(byteData.buffer.asUint8List());
      });
      _updateVisuals();
    }
  }

  void _onThemeChanged() {
    _updateMapStyle();
    _applyLocalFilters();
    _updateVisuals(); 
  }

  void _updateMapStyle() {
    if (themeNotifier.value == ThemeMode.dark) {
      _mapController?.setMapStyle(_darkMapStyle);
    } else {
      _mapController?.setMapStyle("[]");
    }
  }

  void _listenToSavedLeads() {
    _placesService.streamSavedLeads().listen((savedPlaces) {
      if(mounted) {
        setState(() {
          _savedPlaceIds = savedPlaces.map((p) => p.id).toSet();
        });
      }
    });
  }

  Future<void> _getUserLocation() async {
    setState(() => _isLoading = true);
    final pos = await _locationService.getCurrentLocation();
    if (pos != null) {
      final latLng = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _searchCenter = latLng; 
      });
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(latLng, 15.0));
      _updateVisuals();
    }
    setState(() => _isLoading = false);
  }

  void _updateVisuals() {
    if (_searchCenter == null) return;
    
    final isDark = themeNotifier.value == ThemeMode.dark;
    final primaryColor = isDark ? const Color(0xFF00E676) : const Color(0xFF2962FF);

    setState(() {
      _markers.removeWhere((m) => m.markerId.value == 'search_center' || m.markerId.value == 'my_location');
      
      if (_blueDotIcon != null) {
        _markers.add(
          Marker(
            markerId: const MarkerId('search_center'),
            position: _searchCenter!,
            icon: _blueDotIcon!,
            anchor: const Offset(0.5, 0.5),
            zIndexInt: 90,
            onTap: _toggleMenu,
          ),
        );
      }

      _circles = {
        Circle(
          circleId: const CircleId('radar'),
          center: _searchCenter!,
          radius: _radius,
          fillColor: primaryColor.withValues(alpha: 0.1),
          strokeColor: primaryColor.withValues(alpha: 0.6),
          strokeWidth: 1,
        )
      };
    });
  }

  Future<void> _performSearch() async {
    if (_searchCenter == null) return;
    FocusScope.of(context).unfocus(); 
    setState(() => _isLoading = true);

    final results = await _placesService.searchNearbyPlaces(
      latitude: _searchCenter!.latitude,
      longitude: _searchCenter!.longitude,
      radiusInMeters: _radius,
      includedTypes: null, 
      requirePhone: _filterHasPhone,
      requireWebsite: _filterHasWebsite,
      requireOpenNow: _filterIsOpen,
    );

    setState(() {
      _allScannedPlaces = results;
      _foundCategories = results.map((p) => p.primaryType ?? 'other').toSet();
      _selectedCategory = 'all'; 
      _isLoading = false;
    });

    _applyLocalFilters();
  }

  void _applyLocalFilters() {
    setState(() {
      _filteredPlaces = _allScannedPlaces.where((p) {
        if (_searchQuery.isNotEmpty) {
          bool matchName = p.name.toLowerCase().contains(_searchQuery.toLowerCase());
          bool matchAddress = p.address?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false;
          if (!matchName && !matchAddress) return false;
        }
        if (_selectedCategory != 'all') {
          if ((p.primaryType ?? 'other') != _selectedCategory) return false;
        }
        return true;
      }).toList();

      _markers.removeWhere((m) => m.markerId.value != 'search_center' && m.markerId.value != 'my_location');
      _markers.addAll(_filteredPlaces.map((p) => Marker(
        markerId: MarkerId(p.id),
        position: LatLng(p.lat, p.lng),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          themeNotifier.value == ThemeMode.dark ? BitmapDescriptor.hueGreen : BitmapDescriptor.hueRed
        ),
        infoWindow: InfoWindow(title: p.name),
      )));
    });
  }

  Widget _buildSolidGlassContainer({required Widget child, required Color bgColor, EdgeInsetsGeometry? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: padding ?? const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.value == ThemeMode.dark;
    final primaryColor = isDark ? const Color(0xFF00E676) : const Color(0xFF2962FF);
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    List<String> displayCategories = ['all'];
    displayCategories.addAll(_foundCategories);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF0F0F0),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(target: LatLng(13.75, 100.5), zoom: 10),
            myLocationEnabled: true, 
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            mapType: _currentMapType,
            scrollGesturesEnabled: !_isMapLocked,
            zoomGesturesEnabled: !_isMapLocked,
            onCameraIdle: _updateMenuPosition,
            onTap: (point) {
              if (!_isMapLocked) {
                FocusScope.of(context).unfocus();
                setState(() => _searchCenter = point);
                _updateVisuals();
              }
            },
            markers: _markers,
            circles: _circles,
            onMapCreated: (controller) {
              _mapController = controller;
              _updateMapStyle();
            },
          ),

          if (_isMenuVisible && _menuPosition != null)
            Positioned(
              left: _menuPosition!.dx + 25,
              top: _menuPosition!.dy - 40,
              child: _buildSolidGlassContainer(
                bgColor: bgColor,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: IconButton(
                  icon: Icon(_isMapLocked ? Icons.lock : Icons.lock_open_rounded, color: _isMapLocked ? Colors.orange : textColor),
                  onPressed: () { setState(() => _isMapLocked = !_isMapLocked); _toggleMenu(); }
                ),
              ),
            ),

          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSolidGlassContainer(
                      bgColor: bgColor,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          setState(() => _searchQuery = val);
                          _applyLocalFilters();
                        },
                        style: TextStyle(color: textColor),
                        decoration: InputDecoration(
                          hintText: 'ค้นหาในผลลัพธ์...',
                          hintStyle: TextStyle(color: textColor.withValues(alpha: 0.5)),
                          border: InputBorder.none,
                          icon: Icon(Icons.search, color: primaryColor),
                          suffixIcon: _searchQuery.isNotEmpty 
                              ? IconButton(
                                  icon: Icon(Icons.clear, color: textColor), 
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                    _applyLocalFilters();
                                  }
                                ) 
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_allScannedPlaces.isNotEmpty)
                      SizedBox(
                        height: 40,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: displayCategories.length,
                          itemBuilder: (context, index) {
                            final catType = displayCategories[index];
                            final isSelected = _selectedCategory == catType;
                            String label = 'ทั้งหมด';
                            IconData icon = Icons.list;
                            if (catType != 'all') {
                              label = _categoryDict[catType]?['label'] ?? catType.replaceAll('_', ' ');
                              icon = _categoryDict[catType]?['icon'] ?? Icons.place;
                            }
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, size: 16, color: isSelected ? (isDark ? Colors.black : Colors.white) : primaryColor),
                                    const SizedBox(width: 6),
                                    Text(label, style: TextStyle(color: isSelected ? (isDark ? Colors.black : Colors.white) : textColor, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                                  ],
                                ),
                                selected: isSelected,
                                selectedColor: primaryColor,
                                backgroundColor: bgColor.withValues(alpha: 0.95),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() => _selectedCategory = catType);
                                    _applyLocalFilters();
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            right: 16,
            bottom: _filteredPlaces.isNotEmpty ? 300 : 180, 
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHUDButton(
                  icon: isDark ? Icons.light_mode : Icons.dark_mode, 
                  tooltip: 'สลับธีม',
                  color: Colors.amber,
                  bgColor: bgColor,
                  onTap: () => themeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark,
                ),
                const SizedBox(height: 12),
                _buildHUDButton(
                  icon: _currentMapType == MapType.satellite ? Icons.map : Icons.satellite_alt, 
                  tooltip: 'ดาวเทียม',
                  color: Colors.pinkAccent,
                  bgColor: bgColor,
                  onTap: () => setState(() => _currentMapType = _currentMapType == MapType.satellite ? MapType.normal : MapType.satellite),
                ),
                const SizedBox(height: 12),
                _buildHUDButton(
                  icon: Icons.dashboard_customize_rounded, 
                  tooltip: 'Leads',
                  color: Colors.blueAccent,
                  bgColor: bgColor,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LeadsScreen(searchResults: _filteredPlaces)))
                ),
                const SizedBox(height: 12),
                // ปุ่ม "ไปที่หมุด"
                _buildHUDButton(
                  icon: Icons.center_focus_strong, 
                  tooltip: 'ไปที่หมุด',
                  color: Colors.purpleAccent,
                  bgColor: bgColor,
                  onTap: _centerMapToPin
                ),
                const SizedBox(height: 12),
                // ปุ่ม "ตำแหน่งปัจจุบัน"
                _buildHUDButton(
                  icon: Icons.my_location_rounded, 
                  tooltip: 'ตำแหน่งปัจจุบัน',
                  color: primaryColor,
                  bgColor: bgColor,
                  onTap: _getUserLocation
                ),
              ],
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: _buildSolidGlassContainer(
                      bgColor: bgColor,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.radar, color: primaryColor, size: 20),
                                  const SizedBox(width: 8),
                                  Text('รัศมี: ${(_radius / 1000).toStringAsFixed(1)} กม.', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14)),
                                ],
                              ),
                              ElevatedButton.icon(
                                onPressed: _isLoading ? null : _performSearch,
                                icon: _isLoading ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: isDark ? Colors.black : Colors.white)) : Icon(Icons.search, size: 16, color: isDark ? Colors.black : Colors.white),
                                label: Text('สแกนเลย', style: TextStyle(color: isDark ? Colors.black : Colors.white, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), minimumSize: Size.zero),
                              ),
                            ],
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: primaryColor,
                              inactiveTrackColor: isDark ? Colors.white24 : Colors.black12,
                              thumbColor: primaryColor,
                              overlayColor: primaryColor.withValues(alpha: 0.2),
                              trackHeight: 3,
                            ),
                            child: Slider(
                              value: _radius, min: 500, max: 20000, divisions: 39,
                              onChanged: (v) { setState(() => _radius = v); _updateVisuals(); },
                            ),
                          ),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildFilterChip('มีเบอร์โทร', _filterHasPhone, (v) { setState(() => _filterHasPhone = v); _performSearch(); }, primaryColor, textColor, isDark),
                                const SizedBox(width: 8),
                                _buildFilterChip('มีเว็บ', _filterHasWebsite, (v) { setState(() => _filterHasWebsite = v); _performSearch(); }, primaryColor, textColor, isDark),
                                const SizedBox(width: 8),
                                _buildFilterChip('เปิดอยู่', _filterIsOpen, (v) { setState(() => _filterIsOpen = v); _performSearch(); }, primaryColor, textColor, isDark),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_filteredPlaces.isNotEmpty)
                    Container(
                      height: 150,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredPlaces.length,
                        itemBuilder: (context, index) {
                          final place = _filteredPlaces[index];
                          final isSaved = _savedPlaceIds.contains(place.id);
                          return GestureDetector(
                            onTap: () {
                              _mapController?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(place.lat, place.lng), 17.0));
                              _mapController?.showMarkerInfoWindow(MarkerId(place.id));
                            },
                            child: Container(
                              width: 280,
                              margin: const EdgeInsets.only(right: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: bgColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: isSaved ? primaryColor : (isDark ? Colors.white12 : Colors.black12)),
                                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(child: Text(place.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                      GestureDetector(
                                        onTap: () => _placesService.toggleBookmark(place, isSaved),
                                        child: Icon(isSaved ? Icons.bookmark : Icons.bookmark_outline, color: isSaved ? primaryColor : Colors.grey, size: 24),
                                      )
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(place.address ?? 'ไม่มีข้อมูลที่อยู่', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[700], fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                                  const Spacer(),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
                                          const SizedBox(width: 4),
                                          Text(place.rating?.toString() ?? '-', style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          if (place.phoneNumber != null)
                                            _buildActionBtn(Icons.phone, Colors.green, () => launchUrl(Uri.parse("tel:${place.phoneNumber!}"))),
                                          if (place.website != null)
                                            _buildActionBtn(Icons.language, Colors.blueAccent, () => launchUrl(Uri.parse(place.website!), mode: LaunchMode.externalApplication)),
                                        ],
                                      )
                                    ],
                                  )
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, Function(bool) onSelected, Color primaryColor, Color textColor, bool isDark) {
    return FilterChip(
      label: Text(label, style: TextStyle(color: isSelected ? (isDark ? Colors.black : Colors.white) : textColor, fontSize: 12)),
      selected: isSelected,
      showCheckmark: false,
      backgroundColor: isDark ? Colors.white10 : Colors.grey[200],
      selectedColor: primaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isSelected ? primaryColor : Colors.transparent)
      ),
      onSelected: onSelected,
    );
  }

  Widget _buildHUDButton({required IconData icon, required Color color, required Color bgColor, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: _buildSolidGlassContainer(
            bgColor: bgColor,
            padding: const EdgeInsets.all(10),
            child: Icon(icon, color: color, size: 24),
          ),
        ),
      ),
    );
  }

  Widget _buildActionBtn(IconData icon, Color color, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}