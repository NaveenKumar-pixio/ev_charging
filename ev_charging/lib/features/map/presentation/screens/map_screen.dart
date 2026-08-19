import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  Set<Marker> _markers = {};
  LatLng? _currentPosition;
  bool _isLoading = true;
  String? _errorMessage;

  // Default Chennai center
  static const LatLng _chennaiCenter = LatLng(13.0827, 80.2707);
  static const CameraPosition _defaultPosition = CameraPosition(
    target: _chennaiCenter,
    zoom: 12,
  );

  @override
  void initState() {
    super.initState();
    developer.log('MapScreen initialized', name: 'MapDebug');
    _initializeMap();
  }

  Future<void> _initializeMap() async {
    developer.log('Starting map initialization', name: 'MapDebug');

    try {
      // 1. Check & request location permission
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        developer.log('Location services disabled', name: 'MapDebug');
        _showError('Location services are disabled. Map will use default Chennai location.');
      } else {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) {
            _showError('Location permission denied. Map will use default Chennai location.');
            return;
          }
        }

        if (permission == LocationPermission.deniedForever) {
          _showError('Location permission permanently denied. Enable in settings.');
          return;
        }

        // 2. Get current location
        developer.log('Fetching current position...', name: 'MapDebug');
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        if (mounted) {
          setState(() {
            _currentPosition = LatLng(position.latitude, position.longitude);
          });
          developer.log('Current position acquired: $_currentPosition', name: 'MapDebug');
        }
      }

      // 3. Load stations
      await _loadStations();
    } catch (e, stack) {
      developer.log('Initialization error', name: 'MapDebug', error: e, stackTrace: stack);
      _showError('Error loading map: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadStations() async {
    try {
      developer.log('Fetching stations...', name: 'MapDebug');
      final api = ApiService();
      final response = await api.getChargingStations();

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to load stations');
      }

      final List<Marker> markers = [];

      for (var station in (response['stations'] as List<dynamic>? ?? [])) {
        final lat = double.tryParse(station['latitude']?.toString() ?? '0');
        final lng = double.tryParse(station['longitude']?.toString() ?? '0');

        if (lat != null && lng != null && lat != 0 && lng != 0) {
          markers.add(
            Marker(
              markerId: MarkerId(station['id'].toString()),
              position: LatLng(lat, lng),
              infoWindow: InfoWindow(
                title: station['name'] ?? 'Station',
                snippet: 'Tap for details • ₹${station['price_per_hour'] ?? '?'} /hr',
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
              onTap: () {
                developer.log('Marker tapped: ${station['name']}', name: 'MapDebug');
                context.go('/station/${station['id']}');
              },
            ),
          );
          developer.log('Added marker: ${station['name']}', name: 'MapDebug');
        }
      }

      if (mounted) {
        setState(() {
          _markers = markers.toSet();
        });
      }
    } catch (e) {
      developer.log('Stations load failed: $e', name: 'MapDebug');
      _showError('Failed to load stations: $e');
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      setState(() => _errorMessage = message);
    }
  }

  Future<void> _centerOnMyLocation() async {
    if (_currentPosition == null) {
      await _initializeMap(); // Re-fetch location if missing
      return;
    }

    if (_controller.isCompleted) {
      final controller = await _controller.future;
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(_currentPosition!, 15),
      );
      developer.log('Centered on user location', name: 'MapDebug');
    }
  }

  @override
  Widget build(BuildContext context) {
    developer.log('Building Map UI', name: 'MapDebug');

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _currentPosition != null
                ? CameraPosition(target: _currentPosition!, zoom: 14)
                : _defaultPosition,
            markers: _markers,
            myLocationEnabled: true,              // Enables blue dot
            myLocationButtonEnabled: false,       // We use custom FAB instead
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (GoogleMapController controller) async {
              _controller.complete(controller);
              developer.log('Map created successfully', name: 'MapDebug');

              // Force camera move to current location after map ready
              final target = _currentPosition ?? _chennaiCenter;
              await controller.animateCamera(
                CameraUpdate.newLatLngZoom(target, 14),
              );

              // Extra delay to ensure location layer renders (fixes missing blue dot)
              await Future.delayed(const Duration(milliseconds: 800));
              await controller.animateCamera(CameraUpdate.newCameraPosition(
                CameraPosition(target: target, zoom: 14),
              ));
            },
          ),

          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(child: CircularProgressIndicator()),
            ),

          // Error overlay
          if (_errorMessage != null)
            Center(
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 60, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Error', style: Theme.of(context).textTheme.titleLarge),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _errorMessage = null;
                        });
                        _initializeMap();
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),

      // Custom My Location button
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primaryGreen,
        child: const Icon(Icons.my_location, color: Colors.white),
        onPressed: _centerOnMyLocation,
      ),
    );
  }
}