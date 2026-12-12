import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/services/auth_service.dart';

void main() {
  const service = UnconfiguredFirebaseAuthService();

  test('maps invalid credentials to a clear message', () {
    expect(
      const AuthException(AuthErrorCode.wrongCredentials).userMessage,
      'Email or password is incorrect.',
    );
  });

  test('stays logged out and fails auth operations when Firebase is absent',
      () async {
    expect(service.isConfigured, isFalse);
    await expectLater(service.authStateChanges, emits(null));

    await expectLater(
      service.signIn(email: 'user@example.com', password: 'password123'),
      throwsA(
        isA<AuthException>().having(
          (error) => error.code,
          'code',
          AuthErrorCode.notConfigured,
        ),
      ),
    );
    await expectLater(
      service.createAccount(
        email: 'user@example.com',
        password: 'password123',
        displayName: 'Taylor',
      ),
      throwsA(isA<AuthException>()),
    );
    await expectLater(
      service.sendPasswordResetEmail(email: 'user@example.com'),
      throwsA(isA<AuthException>()),
    );
    await expectLater(service.signOut(), throwsA(isA<AuthException>()));
  });
}
