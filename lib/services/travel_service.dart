import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class TravelRoute {
  const TravelRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final int durationSeconds;
}

class TravelDestination {
  const TravelDestination({
    required this.name,
    required this.point,
  });

  final String name;
  final LatLng point;
}

class NearbyPlace {
  const NearbyPlace({
    required this.name,
    required this.category,
    required this.point,
  });

  final String name;
  final String category;
  final LatLng point;
}

abstract interface class TravelCapability {
  Future<TravelDestination> searchDestination(String query);

  Future<TravelRoute> getDrivingRoute({
    required LatLng start,
    required LatLng destination,
  });

  Future<List<NearbyPlace>> getNearbyPlaces({
    required LatLng center,
  });

  double distanceFromRouteMeters(LatLng point, List<LatLng> route);
}

class TravelService implements TravelCapability {
  const TravelService({http.Client? client}) : _client = client;

  final http.Client? _client;

  @override
  Future<TravelDestination> searchDestination(String query) async {
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/search',
      {
        'q': query,
        'format': 'jsonv2',
        'limit': '1',
      },
    );
    final client = _client ?? http.Client();
    try {
      final response = await client.get(
        uri,
        headers: const {'Accept-Language': 'en'},
      );
      if (response.statusCode != 200) {
        throw StateError(
          'Destination search returned status ${response.statusCode}.',
        );
      }
      final results = jsonDecode(response.body) as List<dynamic>;
      if (results.isEmpty) {
        throw StateError('No matching destination was found.');
      }
      final first = results.first as Map<String, dynamic>;
      return TravelDestination(
        name: first['display_name'] as String,
        point: LatLng(
          double.parse(first['lat'] as String),
          double.parse(first['lon'] as String),
        ),
      );
    } finally {
      if (_client == null) client.close();
    }
  }

  @override
  Future<TravelRoute> getDrivingRoute({
    required LatLng start,
    required LatLng destination,
  }) async {
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${start.longitude},${start.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?overview=full&geometries=geojson',
    );
    final client = _client ?? http.Client();
    try {
      final response = await client.get(uri);
      if (response.statusCode != 200) {
        throw StateError(
          'Route provider returned status ${response.statusCode}.',
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') {
        throw StateError('No route could be found.');
      }
      final route =
          (data['routes'] as List<dynamic>).first as Map<String, dynamic>;
      final coordinates = (route['geometry']
          as Map<String, dynamic>)['coordinates'] as List<dynamic>;
      final points = coordinates.map(
        (value) {
          final coordinate = value as List<dynamic>;
          return LatLng(
            (coordinate[1] as num).toDouble(),
            (coordinate[0] as num).toDouble(),
          );
        },
      ).toList(growable: false);
      return TravelRoute(
        points: points,
        distanceMeters: (route['distance'] as num).toDouble(),
        durationSeconds: (route['duration'] as num).round(),
      );
    } finally {
      if (_client == null) {
        client.close();
      }
    }
  }

  @override
  Future<List<NearbyPlace>> getNearbyPlaces({
    required LatLng center,
  }) async {
    final query = '[out:json][timeout:15];'
        '(node(around:1200,${center.latitude},${center.longitude})'
        '[amenity~"cafe|restaurant|pharmacy|hospital|fuel"];'
        'way(around:1200,${center.latitude},${center.longitude})'
        '[amenity~"cafe|restaurant|pharmacy|hospital|fuel"];);'
        'out center tags 12;';
    final client = _client ?? http.Client();
    try {
      final response = await client.post(
        Uri.https('overpass-api.de', '/api/interpreter'),
        body: {'data': query},
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw StateError(
          'Nearby places provider returned status ${response.statusCode}.',
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = data['elements'] as List<dynamic>? ?? const [];
      return elements.map((raw) {
        final element = raw as Map<String, dynamic>;
        final tags = element['tags'] as Map<String, dynamic>? ?? const {};
        final centerData =
            element['center'] as Map<String, dynamic>? ?? element;
        final category = tags['amenity'] as String? ?? 'Nearby place';
        return NearbyPlace(
          name: tags['name'] as String? ?? _formatCategory(category),
          category: _formatCategory(category),
          point: LatLng(
            (centerData['lat'] as num).toDouble(),
            (centerData['lon'] as num).toDouble(),
          ),
        );
      }).toList(growable: false);
    } finally {
      if (_client == null) client.close();
    }
  }

  double distanceMeters(LatLng first, LatLng second) {
    const earthRadius = 6371000.0;
    final lat1 = first.latitude * pi / 180;
    final lat2 = second.latitude * pi / 180;
    final deltaLat = (second.latitude - first.latitude) * pi / 180;
    final deltaLon = (second.longitude - first.longitude) * pi / 180;
    final hav = sin(deltaLat / 2) * sin(deltaLat / 2) +
        cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2);
    return 2 * earthRadius * atan2(sqrt(hav), sqrt(1 - hav));
  }

  @override
  double distanceFromRouteMeters(LatLng point, List<LatLng> route) {
    if (route.isEmpty) return double.infinity;
    if (route.length == 1) return distanceMeters(point, route.first);

    const latitudeScale = 111320.0;
    final longitudeScale = latitudeScale * cos(point.latitude * pi / 180).abs();
    var closest = double.infinity;
    for (var index = 0; index < route.length - 1; index++) {
      final start = route[index];
      final end = route[index + 1];
      final dx = (end.longitude - start.longitude) * longitudeScale;
      final dy = (end.latitude - start.latitude) * latitudeScale;
      final px = (point.longitude - start.longitude) * longitudeScale;
      final py = (point.latitude - start.latitude) * latitudeScale;
      final segmentLengthSquared = dx * dx + dy * dy;
      final projection = segmentLengthSquared == 0
          ? 0.0
          : ((px * dx + py * dy) / segmentLengthSquared).clamp(0.0, 1.0);
      final nearest = LatLng(
        start.latitude + (end.latitude - start.latitude) * projection,
        start.longitude + (end.longitude - start.longitude) * projection,
      );
      closest = min(closest, distanceMeters(point, nearest));
    }
    return closest;
  }

  String _formatCategory(String value) {
    return value
        .split('_')
        .map((part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}
