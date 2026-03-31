import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/foundation.dart';

class LocationService {
  /// Get current location as a spoken string
  /// Returns something like:
  /// "You are near MG Road, Thiruvananthapuram, Kerala, India"
  Future<String> getCurrentLocationDescription() async {
    try {
      // Check if location services enabled
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return 'Location services are turned off. Please enable GPS.';
      }

      // Check permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return 'Location permission denied. Please allow location access.';
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return 'Location permission permanently denied. Please enable it in phone settings.';
      }

      // Get position
      debugPrint('[Location] Getting position...');
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      debugPrint('[Location] Got: ${position.latitude}, ${position.longitude}');

      // Reverse geocode to address
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isEmpty) {
        return 'Your coordinates are ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      }

      final place = placemarks.first;
      debugPrint('[Location] Placemark: $place');

      // Build a natural spoken address
      final parts = <String>[];

      // Street / road name
      if (place.name != null && place.name!.isNotEmpty && place.name != place.thoroughfare) {
        parts.add(place.name!);
      }
      if (place.thoroughfare != null && place.thoroughfare!.isNotEmpty) {
        parts.add(place.thoroughfare!);
      }
      if (place.subLocality != null && place.subLocality!.isNotEmpty) {
        parts.add(place.subLocality!);
      }
      if (place.locality != null && place.locality!.isNotEmpty) {
        parts.add(place.locality!);
      }
      if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
        parts.add(place.administrativeArea!);
      }
      if (place.country != null && place.country!.isNotEmpty) {
        parts.add(place.country!);
      }

      if (parts.isEmpty) {
        return 'You are at coordinates ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      }

      final address = parts.join(', ');
      return 'You are near $address';
    } catch (e) {
      debugPrint('[Location] Error: $e');
      if (e.toString().contains('timeout') || e.toString().contains('TimeoutException')) {
        return 'Could not get location. GPS signal is weak. Please go outside and try again.';
      }
      return 'Could not get your location. Please check GPS is enabled.';
    }
  }
}