import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

abstract interface class LocationCapability {
  Future<Position> currentPosition();

  Stream<Position> foregroundPositionStream();
}

class GeolocatorLocationCapability implements LocationCapability {
  const GeolocatorLocationCapability();

  @override
  Future<Position> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are unavailable on this device.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw StateError(
        'Location permission was denied. Allow location to continue.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location access is blocked. Change permission in browser settings.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  @override
  Stream<Position> foregroundPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 35,
      ),
    );
  }
}

enum NotificationPermissionState {
  granted,
  denied,
  unavailable,
}

abstract interface class NotificationCapability {
  Future<NotificationPermissionState> requestPermission();

  Future<void> show({
    required String title,
    required String message,
  });
}

class InAppSnackbarNotificationCapability implements NotificationCapability {
  const InAppSnackbarNotificationCapability(this.messenger);

  final ScaffoldMessengerState messenger;

  @override
  Future<NotificationPermissionState> requestPermission() async =>
      NotificationPermissionState.unavailable;

  @override
  Future<void> show({
    required String title,
    required String message,
  }) async {
    messenger.showSnackBar(
      SnackBar(content: Text('$title: $message')),
    );
  }
}

abstract interface class AndroidBackgroundLocationCapability {
  Future<bool> requestBackgroundPermission();

  Future<void> startBackgroundTracking();

  Future<void> stopBackgroundTracking();
}
