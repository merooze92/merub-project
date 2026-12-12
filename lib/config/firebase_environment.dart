class FirebaseEnvironment {
  const FirebaseEnvironment._();

  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  static const requiredValues = <String, String>{
    'FIREBASE_API_KEY': apiKey,
    'FIREBASE_APP_ID': appId,
    'FIREBASE_MESSAGING_SENDER_ID': messagingSenderId,
    'FIREBASE_PROJECT_ID': projectId,
  };

  static bool get hasRequiredValues =>
      requiredValues.values.every((value) => value.isNotEmpty);

  static List<String> get missingRequiredValues => requiredValues.entries
      .where((entry) => entry.value.isEmpty)
      .map((entry) => entry.key)
      .toList(growable: false);
}
