import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/screens/auth_screen.dart';
import 'package:lifesync/services/auth_service.dart';

class _SuccessfulAuthService implements AuthService {
  String? loginPassword;
  String? newAccountPassword;

  @override
  bool get isConfigured => true;

  @override
  Stream<LifeSyncAuthUser?> get authStateChanges => Stream.value(null);

  @override
  Future<LifeSyncAuthUser> signIn({
    required String email,
    required String password,
  }) async {
    loginPassword = password;
    return LifeSyncAuthUser(id: 'user-id', email: email);
  }

  @override
  Future<LifeSyncAuthUser> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    newAccountPassword = password;
    return LifeSyncAuthUser(id: 'new-user-id', email: email);
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> signOut() async {}
}

void main() {
  const authService = UnconfiguredFirebaseAuthService();

  testWidgets('validates sign-up fields and matching passwords',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthScreen(authService: authService)),
    );

    await tester.ensureVisible(find.text('Create an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(find.text('Confirm your password.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Taylor');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'taylor@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Aa1234');
    await tester.enterText(find.byType(TextFormField).at(3), 'Aa1234');
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(
        find.text('Password must be at least 7 characters.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(2), 'abcdefg');
    await tester.enterText(find.byType(TextFormField).at(3), 'abcdefg');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(
      find.text('Password must include at least 1 uppercase letter.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField).at(2), 'Abcdefg');
    await tester.enterText(find.byType(TextFormField).at(3), 'Abcdefg');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(
      find.text('Password must include at least 2 numbers.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField).at(2), 'Goodpass12');
    await tester.enterText(find.byType(TextFormField).at(3), 'Goodpass13');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(3),
      'Goodpass12',
    );
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Firebase Authentication is not configured yet'),
      findsOneWidget,
    );
  });

  testWidgets('validates login and routes password reset through the service',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthScreen(authService: authService)),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'taylor@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'old');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Firebase Authentication is not configured yet'),
      findsOneWidget,
    );
    expect(find.textContaining('Password must'), findsNothing);

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send reset instructions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send reset instructions'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Firebase Authentication is not configured yet'),
      findsOneWidget,
    );
    expect(
        find.textContaining('reset instructions have been sent'), findsNothing);
  });

  testWidgets('allows an existing account to sign in with its current password',
      (tester) async {
    final service = _SuccessfulAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AuthScreen(authService: service),
                ),
              ),
              child: const Text('Open login'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open login'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'existing@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'old');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(service.loginPassword, 'old');
    expect(find.text('Open login'), findsOneWidget);
  });

  testWidgets('creates a new account with a compliant password',
      (tester) async {
    final service = _SuccessfulAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AuthScreen(
                    authService: service,
                    startWithSignUp: true,
                  ),
                ),
              ),
              child: const Text('Open registration'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open registration'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'New User');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'new@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Newpass12');
    await tester.enterText(find.byType(TextFormField).at(3), 'Newpass12');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(service.newAccountPassword, 'Newpass12');
    expect(find.text('Open registration'), findsOneWidget);
  });
}
