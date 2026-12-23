import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/main.dart';
import 'package:lifesync/widgets/companion.dart';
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
    Future<void> advance() async {
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(LifeSyncApp(authService: _SignedIn()));
    await advance();
    expect(find.text('Profile & Account'), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-profile')), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Taylor');
    await tester.ensureVisible(find.text('Prefer not to say').first);
    await tester.tap(find.text('Prefer not to say').first);
    await advance();
    await tester.tap(find.text('Female').last);
    await advance();
    await tester.ensureVisible(find.text('Save local profile'));
    await tester.tap(find.text('Save local profile'));
    await advance();
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.textContaining('Taylor'), findsWidgets);
    expect(find.text('Hey!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(LifeSyncApp(authService: _SignedIn()));
    await advance();
    expect(find.text('Your day at a glance'), findsOneWidget);
    expect(find.textContaining('Taylor'), findsWidgets);
    expect(find.text('Hey!'), findsOneWidget);
    final buddy = find.byType(Companion);
    expect(tester.widget<Companion>(buddy).gender, 'female');
    Future<void> section(int tab) async {
      await tester.tap(find.byType(NavigationDestination).at(tab));
      await advance();
      if (tab == 6) {
        expect(buddy, findsNothing);
      } else {
        expect(
            tester.widget<Companion>(buddy).scene, CompanionScene.values[tab]);
      }
    }

    Finder figure(String id) => find.byKey(ValueKey('figure-$id'));
    await section(2);
    final outfit = tester.getTopLeft(figure('wardrobe'));
    expect(outfit.dy, greaterThan(80));
    await section(3);
    final wallet = figure('budget');
    final start = tester.getTopLeft(wallet);
    expect(start.dx, lessThan(30));
    expect(start.dy, greaterThan(outfit.dy));
    await tester.dragFrom(tester.getCenter(wallet), const Offset(120, 70),
        kind: PointerDeviceKind.mouse);
    await advance();
    expect(tester.getTopLeft(wallet).dx, greaterThan(80));
    await tester.dragFrom(tester.getCenter(wallet), const Offset(800, 900),
        kind: PointerDeviceKind.mouse);
    await advance();
    expect(tester.getBottomRight(wallet).dx, lessThanOrEqualTo(360));
    expect(tester.getBottomRight(wallet).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(NavigationBar)).dy));
    await section(4);
    expect(tester.getTopLeft(figure('detective')).dy, greaterThan(560));
    await section(5);
    final car = figure('travel');
    final x = tester.getTopLeft(car).dx;
    await advance();
    expect(tester.getTopLeft(car).dx, greaterThan(x));
    await section(6);
    await section(7);
    expect(
        find.descendant(
            of: find.byType(CircleAvatar), matching: figure('profile')),
        findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(1280, 960));
    await advance();
    for (final tab in [0, 1, 2, 3, 4, 5, 6, 7]) {
      final rail = find.byType(NavigationRail);
      final label = tester.widget<NavigationRail>(rail).destinations[tab].label;
      final destination = find.byWidget(label);
      await tester.ensureVisible(destination);
      await tester.tap(destination);
      await advance();
      if (tab == 6) {
        expect(buddy, findsNothing);
      } else {
        expect(
            tester.widget<Companion>(buddy).scene, CompanionScene.values[tab]);
      }
    }
    await tester.binding.setSurfaceSize(const Size(360, 800));
    await advance();
    await section(0);
    final position = tester.getTopLeft(buddy);
    await tester.tapAt(const Offset(46, 40));
    await advance();
    expect(find.text('Hey!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await advance();
    expect(find.text('Welcome back!'), findsNothing);
    expect(position, Offset.zero);
    await tester.tap(find.byIcon(Icons.checklist_outlined));
    await advance();
    expect(tester.getTopLeft(buddy), position);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(
        builder: (_) =>
            Scaffold(appBar: AppBar(title: const Text('Details')))));
    await advance();
    expect(tester.getTopLeft(buddy), position);
    expect(tester.getTopLeft(find.byType(BackButton)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(buddy).dy));
    nav.pop();
    await advance();
    await tester.tap(find.byIcon(Icons.home_outlined));
    await advance();
    await tester.tap(find.byTooltip('Reminder center'));
    await advance();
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
    expect(find.byType(Companion), findsNothing);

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
    expect(find.byType(Companion), findsNothing);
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
