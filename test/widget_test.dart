import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/main.dart';
import 'package:lifesync/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SignedIn extends UnconfiguredFirebaseAuthService {
  @override
  Stream<LifeSyncAuthUser?> get authStateChanges =>
      Stream.value(const LifeSyncAuthUser(
          id: 'preview', email: 'test@example.com', displayName: 'Account'));
}

void main() {
  testWidgets(
      'first sign-in selects a profile, returns home and restores the selection',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LifeSyncApp(authService: _SignedIn()));
    await tester.pumpAndSettle();
    expect(find.text('Profile & Account'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Taylor');
    await tester.ensureVisible(find.text('Save local profile'));
    await tester.tap(find.text('Save local profile'));
    await tester.pumpAndSettle();
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.textContaining('Taylor'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(LifeSyncApp(authService: _SignedIn()));
    await tester.pumpAndSettle();
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.textContaining('Taylor'), findsWidgets);
    await tester.tap(find.byTooltip('Reminder center'));
    await tester.pumpAndSettle();
    expect(find.text('Notification settings'), findsOneWidget);
  });

  testWidgets('dashboard shell adapts to mobile and desktop widths',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(const LifeSyncApp());
    await tester.pumpAndSettle();
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Your day at a glance'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('guests can browse screens and choose whether to authenticate',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LifeSyncApp());
    await tester.pumpAndSettle();

    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.checklist_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Tasks & Schedule'), findsOneWidget);

    await tester.tap(find.text('Add Task'));
    await tester.pumpAndSettle();
    expect(find.text('Account required'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('Keep browsing'), findsOneWidget);

    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue browsing as guest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue browsing as guest'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks & Schedule'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.checkroom_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Wardrobe & Outfits'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.account_balance_wallet_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Budget & Expenses'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Lost & Found').first, findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(find.text('Profile & Account'), findsOneWidget);
    expect(find.textContaining('browsing as a guest'), findsOneWidget);
  });
}
