import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'weather_service.dart';
import 'package:cloud_functions/cloud_functions.dart';

abstract interface class AiAssistantService {
  Future<String> ask({required String message});
}

String aiError(Object error) {
  if (error is TimeoutException) return 'The AI request timed out. Try again.';
  if (error is http.ClientException) {
    return 'Cannot reach the AI server. Check your connection and backend URL.';
  }
  if (error is FirebaseFunctionsException) {
    return switch (error.code) {
      'unauthenticated' => 'Sign in again to use LifeSync AI.',
      'resource-exhausted' => 'AI quota reached. Please try again later.',
      'not-found' => 'This AI service has not been deployed yet.',
      'data-loss' ||
      'deadline-exceeded' ||
      'failed-precondition' ||
      'invalid-argument' =>
        error.message ?? 'Check your request.',
      _ => 'Could not reach LifeSync AI. Check your connection and try again.',
    };
  }
  return 'Could not load a complete answer. Please try again.';
}

class GeminiAssistantService implements AiAssistantService {
  GeminiAssistantService(
      {FirebaseFunctions? functions, this.weather, this.occasion})
      : _functions = functions;
  final FirebaseFunctions? _functions;
  final _history = <String>[];

  final WeatherSnapshot? Function()? weather;
  final String? occasion;
  static const endpoint = String.fromEnvironment('LIFESYNC_AI_URL');
  Future<dynamic> _request(String name, Map<String, dynamic> input) async {
    final current = weather?.call();
    final data = {
      ...input,
      if (current != null)
        'weather': {
          'temperature': current.temperature,
          'condition': current.condition
        },
      if (occasion != null) 'occasion': occasion
    };
    if (endpoint.isEmpty) {
      return (await (_functions ?? FirebaseFunctions.instance)
              .httpsCallable(name,
                  options: HttpsCallableOptions(
                      timeout: const Duration(seconds: 90)))
              .call(data))
          .data;
    }
    final url = Uri.parse('${endpoint.replaceFirst(RegExp(r"/+$"), "")}/$name');
    if (url.scheme != 'https' &&
        !['localhost', '127.0.0.1', '10.0.2.2'].contains(url.host)) {
      throw FirebaseFunctionsException(
          code: 'failed-precondition', message: 'Use HTTPS for the AI server.');
    }
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      throw FirebaseFunctionsException(
          code: 'unauthenticated', message: 'Please sign in.');
    }
    final response = await http
        .post(url,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json'
            },
            body: jsonEncode(data))
        .timeout(const Duration(seconds: 90));
    if (response.statusCode == 404) {
      throw FirebaseFunctionsException(
          code: 'not-found', message: 'Missing AI route.');
    }
    final result = jsonDecode(response.body) as Map;
    if (result['error'] != null) {
      throw FirebaseFunctionsException(
          code: result['error']['code'], message: result['error']['message']);
    }
    return result['result'];
  }

  Future<Map<String, String>> detect(String image) async =>
      Map<String, String>.from(
          await _request('lifesyncDetect', {'image': image}));
  @override
  Future<String> ask({required String message}) async {
    final response = (await _request('lifesyncAssistant', {
      'message': message,
      'history': List.of(_history),
    }) as String)
        .trim();
    if (response.isEmpty) throw const FormatException();
    _history.addAll(
        [message, response.substring(0, response.length.clamp(0, 16000))]);
    if (_history.length > 12) _history.removeRange(0, 2);
    return response;
  }

  void clear() => _history.clear();

  Future<Map<String, dynamic>> outfit(String id, bool creative) async {
    final result =
        await _request('lifesyncOutfit', {'itemId': id, 'creative': creative});
    return Map<String, dynamic>.from(result as Map);
  }
}
