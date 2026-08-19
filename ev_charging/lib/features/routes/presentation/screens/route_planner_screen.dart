import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_service.dart';

class RoutePlannerScreen extends StatefulWidget {
  const RoutePlannerScreen({super.key});

  @override
  State<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends State<RoutePlannerScreen> {
  final Completer<GoogleMapController> _mapController = Completer();
  LatLng? _currentLocation;
  LatLng? _destination;
  Set<Polyline> _routePolylines = {};
  Set<Marker> _stationMarkers = {};
  List<Map<String, dynamic>> _suggestedStations = [];
  bool _isLoading = false;
  String? _error;

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(13.0827, 80.2707), // Chennai
    zoom: 11,
  );

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
      });
      _moveCamera(_currentLocation!);
    } catch (e) {
      setState(() => _error = 'Failed to get location: $e');
    }
  }

  Future<void> _moveCamera(LatLng position) async {
    final controller = await _mapController.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(position, 12));
  }

  Future<void> _searchDestination(String query) async {
    // Simple place search using Google Places API
    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/place/findplacefromtext/json'
      '?input=$query&inputtype=textquery&fields=geometry,name&key=YOUR_API_KEY',
    );

    final res = await http.get(url);
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final candidates = data['candidates'] as List?;
      if (candidates != null && candidates.isNotEmpty) {
        final loc = candidates[0]['geometry']['location'];
        setState(() {
          _destination = LatLng(loc['lat'], loc['lng']);
        });
        _calculateRoute();
      }
    }
  }

  Future<void> _calculateRoute() async {
    if (_currentLocation == null || _destination == null) return;

    setState(() => _isLoading = true);

    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=${_currentLocation!.latitude},${_currentLocation!.longitude}'
      '&destination=${_destination!.latitude},${_destination!.longitude}'
      '&key=YOUR_API_KEY',
    );

    final res = await http.get(url);
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final routes = data['routes'] as List?;
      if (routes != null && routes.isNotEmpty) {
        final polylinePoints = _decodePolyline(routes[0]['overview_polyline']['points']);
        setState(() {
          _routePolylines = {
            Polyline(
              polylineId: const PolylineId('route'),
              points: polylinePoints,
              color: AppColors.primaryGreen,
              width: 5,
            )
          };
        });

        // Fit route to screen
        final bounds = _getBounds(polylinePoints);
        final controller = await _mapController.future;
        controller.animateCamera(CameraUpdate.fitBounds(bounds, padding: 100));

        // Find stations along route
        _findStationsAlongRoute(polylinePoints);
      }
    }

    setState(() => _isLoading = false);
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return points;
  }

  LatLngBounds _getBounds(List<LatLng> points) {
    double south = points[0].latitude;
    double west = points[0].longitude;
    double north = points[0].latitude;
    double east = points[0].longitude;

    for (var point in points) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }

    return LatLngBounds(
      southwest: LatLng(south, west),
      northeast: LatLng(north, east),
    );
  }

  Future<void> _findStationsAlongRoute(List<LatLng> routePoints) async {
    try {
      final api = ApiService();
      final response = await api.getChargingStations();

      if (response['success'] == true) {
        final stations = response['stations'] as List<dynamic>? ?? [];
        final List<Map<String, dynamic>> nearRoute = [];

        for (var station in stations) {
          final lat = double.tryParse(station['latitude']?.toString() ?? '0');
          final lng = double.tryParse(station['longitude']?.toString() ?? '0');
          if (lat == null || lng == null) continue;

          final stationPos = LatLng(lat, lng);

          // Simple check: is station within 10km of any route point?
          bool isNear = false;
          for (var point in routePoints) {
            final distance = Geolocator.distanceBetween(
              point.latitude, point.longitude, stationPos.latitude, stationPos.longitude,
            );
            if (distance <= 10000) { // 10 km
              isNear = true;
              break;
            }
          }

          if (isNear) {
            nearRoute.add(station);
          }
        }

        setState(() {
          _suggestedStations = nearRoute;
          _stationMarkers = nearRoute.map((s) {
            final lat = double.parse(s['latitude'].toString());
            final lng = double.parse(s['longitude'].toString());
            return Marker(
              markerId: MarkerId(s['id'].toString()),
              position: LatLng(lat, lng),
              infoWindow: InfoWindow(title: s['name']),
              onTap: () => context.go('/station/${s['id']}'),
            );
          }).toSet();
        });
      }
    } catch (e) {
      _showError('Failed to find stations along route');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Plan Route')),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _defaultPosition,
            polylines: _routePolylines,
            markers: _stationMarkers,
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            onMapCreated: (controller) => _controller.complete(controller),
          ),

          // Search UI overlay
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Starting point (current location)',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.location_on),
                  ),
                  readOnly: true,
                  onTap: () {}, // Optional: allow editing start point
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Destination',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.flag),
                  ),
                  onSubmitted: _searchDestination,
                ),
              ],
            ),
          ),

          if (_isLoading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}