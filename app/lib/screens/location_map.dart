import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../config/brand.dart';

/// Set to false in tests so no network tiles are requested.
bool mapTilesEnabled = true;

/// Small embedded map with a pin at the customer's saved location (OpenStreetMap tiles).
class LocationMap extends StatelessWidget {
  final double lat, lng;
  final double height;
  const LocationMap({super.key, required this.lat, required this.lng, this.height = 220});

  @override
  Widget build(BuildContext context) {
    final p = LatLng(lat, lng);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: height,
        child: !mapTilesEnabled
            ? Container(color: Brand.softBlue, alignment: Alignment.center, child: const Icon(Icons.map, size: 48, color: Brand.primary))
            : FlutterMap(
                options: MapOptions(initialCenter: p, initialZoom: 16, minZoom: 3, maxZoom: 19),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.tervina.care',
                    maxNativeZoom: 19,
                  ),
                  MarkerLayer(markers: [
                    Marker(point: p, width: 44, height: 44, alignment: Alignment.topCenter,
                        child: const Icon(Icons.location_on, color: Brand.heartRed, size: 44)),
                  ]),
                  const RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap contributors')]),
                ],
              ),
      ),
    );
  }
}
