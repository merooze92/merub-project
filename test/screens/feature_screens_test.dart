import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/screens/budget_screen.dart';
import 'package:lifesync/screens/lost_found_screen.dart';
import 'package:lifesync/screens/profile_screen.dart';
import 'package:lifesync/screens/wardrobe_screen.dart';
import 'package:lifesync/services/auth_service.dart';
import 'package:lifesync/services/data_store.dart';
import 'package:lifesync/state/app_controller.dart';
import 'package:lifesync/widgets/auth_required_prompt.dart';

class _MemoryDataStore implements DataStore {
  AppSnapshot snapshot = const AppSnapshot();

  @override
  Future<AppSnapshot> load(String userId) async => snapshot;

  @override
  Future<void> save(String userId, AppSnapshot snapshot) async {
    this.snapshot = snapshot;
  }
}

Future<AppController> _controller() async {
  final controller = await AppController.load(_MemoryDataStore());
  controller.setAuthenticatedUser(
    const LifeSyncAuthUser(
      id: 'test-user',
      email: 'test@example.com',
      displayName: 'Test User',
    ),
  );
  return controller;
}

AuthRequiredPrompt _authAccess(AppController controller) => AuthRequiredPrompt(
      authService: const UnconfiguredFirebaseAuthService(),
      controller: controller,
    );

void main() {
  testWidgets('creates clothing and an outfit from wardrobe', (tester) async {
    final controller = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: WardrobeScreen(
          controller: controller,
          authAccess: _authAccess(controller),
        ),
      ),
    );

    await tester.tap(find.text('Add Clothing'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Black sweater');
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();
    expect(controller.clothing.single.name, 'Black sweater');

    await tester.tap(find.text('Outfits (0)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan Outfit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Everyday');
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.tap(find.text('Save outfit'));
    await tester.pumpAndSettle();
    expect(controller.outfits.single.itemIds, [controller.clothing.single.id]);
  });

  testWidgets('opens and navigates full-screen clothing image previews',
      (tester) async {
    const image =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADUlEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC';
    final store = _MemoryDataStore()
      ..snapshot = const AppSnapshot(
        clothing: [
          ClothingItem(
            id: 'shirt',
            name: 'White shirt',
            category: 'Tops',
            referenceImageBase64: image,
          ),
          ClothingItem(
            id: 'jacket',
            name: 'Blue jacket',
            category: 'Outerwear',
            referenceImageBase64: image,
          ),
        ],
      );
    final controller = await AppController.load(store);
    await controller.setAuthenticatedUser(
      const LifeSyncAuthUser(id: 'test-user', email: 'test@example.com'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WardrobeScreen(
          controller: controller,
          authAccess: _authAccess(controller),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('clothing-image-shirt')));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Next image'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Blue jacket'), findsOneWidget);

    await tester.tap(find.byTooltip('Close image preview'));
    await tester.pumpAndSettle();
    expect(find.text('White shirt'), findsOneWidget);
  });

  testWidgets('validates and saves a budget transaction', (tester) async {
    final controller = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: BudgetScreen(
          controller: controller,
          authAccess: _authAccess(controller),
        ),
      ),
    );

    await tester.tap(find.text('Add transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a description.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Groceries');
    await tester.enterText(find.byType(TextFormField).at(1), '42.50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(controller.budgetEntries.single.title, 'Groceries');
    expect(controller.budgetEntries.single.amount, 42.5);
    expect(controller.budgetEntries.single.type, 'Expense');
    expect(find.text('−Rs 42.50'), findsOneWidget);
  });

  testWidgets('records and resolves a lost item', (tester) async {
    final controller = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: LostFoundScreen(
          controller: controller,
          authAccess: _authAccess(controller),
        ),
      ),
    );

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'House keys');
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();

    expect(controller.lostFoundItems.single.type, 'Lost');
    expect(controller.lostFoundItems.single.status, 'Active');
    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    expect(controller.lostFoundItems.single.status, 'Resolved');
  });

  testWidgets('saves the local profile separately from account state',
      (tester) async {
    final controller = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          controller: controller,
          authService: const UnconfiguredFirebaseAuthService(),
          authAccess: _authAccess(controller),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).first, 'Taylor User');
    await tester.tap(find.text('Save local profile'));
    await tester.pumpAndSettle();
    expect(controller.profile?.displayName, 'Taylor User');
    expect(controller.userDisplayName, 'Test User');
    expect(controller.authenticatedUser, isNotNull);
  });
}
