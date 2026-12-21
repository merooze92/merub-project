import 'package:cloud_functions/cloud_functions.dart';

abstract interface class AiAssistantService {
  Future<String> ask({required String message});
}

String aiError(Object error) {
  if (error is FirebaseFunctionsException) {
    return switch (error.code) {
      'unauthenticated' => 'Sign in again to use LifeSync AI.',
      'resource-exhausted' => 'AI quota reached. Please try again later.',
      'not-found' => 'This AI service has not been deployed yet.',
      'failed-precondition' ||
      'invalid-argument' =>
        error.message ?? 'Check your request.',
      _ => 'Could not reach LifeSync AI. Check your connection and try again.',
    };
  }
  return 'Could not load a complete answer. Please try again.';
}

class GeminiAssistantService implements AiAssistantService {
  GeminiAssistantService({FirebaseFunctions? functions})
      : _functions = functions;
  final FirebaseFunctions? _functions;
  final _history = <String>[];

  HttpsCallable _call(String name) =>
      (_functions ?? FirebaseFunctions.instance).httpsCallable(name,
          options: HttpsCallableOptions(timeout: const Duration(seconds: 90)));

  @override
  Future<String> ask({required String message}) async {
    final response = (await _call('lifesyncAssistant').call<String>({
      'message': message,
      'history': List.of(_history),
    }))
        .data
        .trim();
    if (response.isEmpty) throw const FormatException();
    _history.addAll(
        [message, response.substring(0, response.length.clamp(0, 16000))]);
    if (_history.length > 12) _history.removeRange(0, 2);
    return response;
  }

  void clear() => _history.clear();

  Future<Map<String, dynamic>> outfit(String id, bool creative) async {
    final result = await _call('lifesyncOutfit')
        .call({'itemId': id, 'creative': creative});
    return Map<String, dynamic>.from(result.data as Map);
  }
}
