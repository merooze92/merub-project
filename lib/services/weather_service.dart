import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'location_capability.dart';

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperature,
    required this.weatherCode,
    required this.humidity,
    required this.windSpeed,
    required this.dailyHigh,
    required this.dailyLow,
  });

  final double temperature;
  final int weatherCode;
  final int humidity;
  final double windSpeed;
  final double dailyHigh;
  final double dailyLow;

  String get condition => switch (weatherCode) {
        0 => 'Clear',
        1 || 2 || 3 => 'Partly cloudy',
        45 || 48 => 'Foggy',
        51 || 53 || 55 || 56 || 57 => 'Drizzle',
        61 || 63 || 65 || 66 || 67 => 'Rain',
        71 || 73 || 75 || 77 => 'Snow',
        80 || 81 || 82 => 'Rain showers',
        95 || 96 || 99 => 'Thunderstorms',
        _ => 'Unknown',
      };

  String get suggestion {
    final suggestions = <String>[];
    if (temperature <= 10) suggestions.add('Carry a warm layer.');
    if (temperature >= 32) {
      suggestions.add('Stay hydrated and avoid prolonged sun.');
    }
    if (weatherCode >= 51 && weatherCode <= 82) {
      suggestions.add('Carry an umbrella and allow extra travel time.');
    }
    if (weatherCode >= 95) {
      suggestions.add('Avoid unnecessary travel during thunderstorms.');
    }
    return suggestions.isEmpty
        ? 'Weather looks suitable for normal activities.'
        : suggestions.join(' ');
  }
}

class WeatherService {
  const WeatherService({
    http.Client? client,
    LocationCapability location = const GeolocatorLocationCapability(),
  })  : _client = client,
        _location = location;

  final http.Client? _client;
  final LocationCapability _location;

  Future<Position> getCurrentPosition() => _location.currentPosition();

  Stream<Position> watchPosition() => _location.foregroundPositionStream();

  Future<WeatherSnapshot> getWeather({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$latitude&longitude=$longitude'
      '&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m'
      '&daily=temperature_2m_max,temperature_2m_min'
      '&timezone=auto',
    );
    final client = _client ?? http.Client();
    try {
      final response = await client.get(uri);
      if (response.statusCode != 200) {
        throw StateError(
          'Weather provider returned status ${response.statusCode}.',
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>;
      return WeatherSnapshot(
        temperature: (current['temperature_2m'] as num).toDouble(),
        weatherCode: (current['weather_code'] as num).toInt(),
        humidity: (current['relative_humidity_2m'] as num).toInt(),
        windSpeed: (current['wind_speed_10m'] as num).toDouble(),
        dailyHigh: ((daily['temperature_2m_max'] as List<dynamic>).first as num)
            .toDouble(),
        dailyLow: ((daily['temperature_2m_min'] as List<dynamic>).first as num)
            .toDouble(),
      );
    } finally {
      if (_client == null) {
        client.close();
      }
    }
  }

  Future<String> getLocationName({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/reverse',
      {
        'lat': '$latitude',
        'lon': '$longitude',
        'format': 'jsonv2',
        'zoom': '10',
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
          'Location name provider returned status ${response.statusCode}.',
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final address = data['address'] as Map<String, dynamic>? ?? const {};
      final locality = address['city'] ??
          address['town'] ??
          address['village'] ??
          address['county'] ??
          address['state'];
      return locality is String && locality.isNotEmpty
          ? locality
          : 'Current location';
    } finally {
      if (_client == null) {
        client.close();
      }
    }
  }
}
