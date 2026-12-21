import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';

abstract interface class AiAssistantService {
  Future<String> ask({
    required String message,
  });
}

class GeminiAssistantService implements AiAssistantService {
  GeminiAssistantService({FirebaseFunctions? functions})
      : _functions = functions;

  final FirebaseFunctions? _functions;

  @override
  Future<String> ask({required String message}) async {
    if (Firebase.apps.isEmpty) {
      throw StateError(
        'AI assistant requires Firebase Cloud Functions configuration.',
      );
    }
    final functions = _functions ?? FirebaseFunctions.instance;
    final callable = functions.httpsCallable('lifesyncAssistant');
    final result = await callable.call<String>({
      'message': message,
    });
    final response = result.data;
    if (response.trim().isEmpty) {
      throw StateError('The AI assistant returned an empty response.');
    }
    return response;
  }
}
