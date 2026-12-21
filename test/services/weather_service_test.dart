import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lifesync/services/weather_service.dart';

void main() {
  test('decodes current conditions and produces a rain precaution', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.open-meteo.com');
      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 15.5,
            'relative_humidity_2m': 82,
            'weather_code': 63,
            'wind_speed_10m': 13.2,
          },
          'daily': {
            'temperature_2m_max': [10.0],
            'temperature_2m_min': [5.0],
          },
        }),
        200,
      );
    });

    final weather = await WeatherService(client: client).getWeather(
      latitude: 51.5,
      longitude: -0.12,
    );

    expect(weather.temperature, 15.5);
    expect(weather.condition, 'Rain');
    expect(weather.suggestion, contains('umbrella'));
    expect(weather.dailyHigh, 10);
  });
}
