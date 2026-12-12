import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/screens/auth_screen.dart';
import 'package:lifesync/services/auth_service.dart';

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
    await tester.enterText(find.byType(TextFormField).at(2), 'short');
    await tester.enterText(find.byType(TextFormField).at(3), 'short');
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(
        find.text('Password must be at least 6 characters.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(2), 'good-password');
    await tester.enterText(find.byType(TextFormField).at(3), 'different-pass');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(3),
      'good-password',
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
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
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
}
