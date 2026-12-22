import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/screens/budget_screen.dart';
import 'package:lifesync/screens/dashboard_screen.dart';
import 'package:lifesync/screens/ai_assistant_screen.dart';
import 'package:lifesync/screens/outfit_screen.dart';
import 'package:lifesync/services/ai_assistant_service.dart';
import 'package:lifesync/screens/lost_found_screen.dart';
import 'package:lifesync/screens/profile_screen.dart';
import 'package:lifesync/screens/notification_settings.dart';
import 'package:lifesync/screens/wardrobe_screen.dart';
import 'package:lifesync/services/auth_service.dart';
import 'package:lifesync/services/finance_service.dart';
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

class _PhotoAnalysis extends GeminiAssistantService {
  final pending = Completer<Map<String, String>>();
  @override
  Future<Map<String, String>> detect(String image) => pending.future;
}

class _TestAssistant extends GeminiAssistantService {
  final requests = <String>[];
  @override
  Future<String> ask({required String message}) async {
    requests.add(message);
    if (requests.length == 1) throw const FormatException();
    return 'Test answer';
  }

  @override
  Future<Map<String, dynamic>> outfit(String id, bool creative) async {
    requests.add('$id-$creative');
    return {
      'style': 'Test style',
      'explanation': 'Test explanation',
      'pieces': [
        {
          'id': 'shoe',
          'name': 'Suggested shoes',
          'reason': 'Color pairing',
          'color': '#223344'
        }
      ]
    };
  }
}

class _Book extends FinanceService {
  _Book() : super('test-user');
  @override
  Future<void> start() async {
    ready = true;
    accounts = [
      for (final id in ['One', 'Two'])
        Wallet({
          'id': id,
          'name': id,
          'kind': 'Cash',
          'version': 1,
          'balance': 50000,
          'base': 100000,
          'income': 100000,
          'spent': 50000,
          'inbound': 0,
          'outbound': 0,
          'archived': false,
          'alerts': true,
          'thresholds': [50, 40, 20],
          'updated': DateTime.now().millisecondsSinceEpoch
        })
    ];
    entries = [
      for (final a in accounts)
        BudgetEntry(
            id: a.id,
            title: 'Lunch ${a.name}',
            amount: 500,
            type: 'Expense',
            category: 'Food',
            date: DateTime.now(),
            account: a.id)
    ];
    notifyListeners();
  }
}

void main() {
  testWidgets('Suggestion interval slider saves the selected number of hours',
      (tester) async {
    final controller = await _controller();
    await tester.pumpWidget(MaterialApp(home: ReminderPreferences(controller)));
    final slider = find.byType(Slider);
    await tester.scrollUntilVisible(slider, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 2);
    await tester.drag(slider, const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('72 hours'), findsOneWidget);
    final save = find.text('Save preferences');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(controller.notificationSettings.interval, 72);
  });
  testWidgets('Dashboard completion ring reflects saved task status',
      (tester) async {
    final controller = await _controller();
    final task = LifeTask(id: 'a', title: 'One', dueAt: DateTime.now());
    await controller.addTask(task.copyWith(isCompleted: true));
    await controller
        .addTask(LifeTask(id: 'b', title: 'Two', dueAt: DateTime.now()));
    await tester.pumpWidget(MaterialApp(
        home: DashboardScreen(
            controller: controller,
            onOpenTasks: () {},
            onOpenWardrobe: () {},
            onOpenBudget: () {},
            onOpenLostFound: () {},
            onOpenProfile: () {},
            onOpenTravel: () {})));
    await tester.pumpAndSettle();
    final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator));
    expect(ring.value, .5);
    expect(ring.semanticsValue, '50%');
  });
  testWidgets('account detail history stays scoped on a narrow device',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = await AppController.load(_MemoryDataStore(),
        financeFactory: (_) => _Book());
    await controller.setAuthenticatedUser(
        const LifeSyncAuthUser(id: 'test-user', email: 'test@example.com'));
    await tester.pumpWidget(MaterialApp(
        home: BudgetScreen(
            controller: controller, authAccess: _authAccess(controller))));
    await tester.pumpAndSettle();
    expect(find.text('Rs 1,000.00'), findsWidgets);
    await tester.tap(find.text('One').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Manage account'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -580));
    await tester.pumpAndSettle();
    expect(find.text('Lunch One'), findsOneWidget);
    expect(find.text('Lunch Two'), findsNothing);
    await tester.tap(find.byTooltip('Manage account'));
    await tester.pumpAndSettle();
    expect(find.text('Spending alerts'), findsOneWidget);
  });

  testWidgets('assistant restores failed messages, retries and clears chat',
      (tester) async {
    final controller = await _controller();
    final assistant = _TestAssistant();
    await tester.pumpWidget(MaterialApp(
        home: AiAssistantScreen(
            controller: controller,
            authAccess: _authAccess(controller),
            assistant: assistant)));
    await tester.enterText(find.byType(TextField), 'Plan a trip');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(assistant.requests, ['Plan a trip', 'Plan a trip']);
    expect(find.text('Test answer'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Test answer'), findsNothing);
  });
  testWidgets('suggested pieces use the original anchor on a separate screen',
      (tester) async {
    final assistant = _TestAssistant();
    const anchor = ClothingItem(id: 'top', name: 'Kurti', category: 'Tops');
    const shoe = ClothingItem(id: 'shoe', name: 'My shoes', category: 'Shoes');
    await tester.pumpWidget(MaterialApp(
        home: OutfitScreen(anchor, const [anchor, shoe], false,
            service: assistant)));
    await tester.pumpAndSettle();
    expect(find.text('My shoes'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -440));
    await tester.pumpAndSettle();
    await tester.tap(find.text('You Try AI Outfit'));
    await tester.pumpAndSettle();
    expect(assistant.requests, ['top-false', 'top-true']);
    expect(find.text('Suggested shoes'), findsOneWidget);
    expect(find.text('My shoes'), findsNothing);
  });

  testWidgets(
      'Photo form protects edits during analysis, saves corrected attributes and original bytes',
      (tester) async {
    final controller = await _controller();
    final service = _PhotoAnalysis();
    const image =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=';
    await tester.pumpWidget(MaterialApp(
        home: WardrobeScreen(
            controller: controller,
            authAccess: _authAccess(controller),
            assistant: service,
            pickPhoto: () async => base64Decode(image))));
    await tester.tap(find.text('Add Clothing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload Clothing Image'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'My kurta');
    service.pending.complete({
      'name': 'Blue kurta',
      'category': 'Traditional Wear',
      'itemType': 'Kurta',
      'pattern': 'Printed',
      'colorName': 'Blue',
      'colorHex': '#0000ff',
      'season': 'Summer'
    });
    await tester.pumpAndSettle();
    expect(find.text('My kurta'), findsOneWidget);
    final pattern = find.widgetWithText(TextFormField, 'Printed');
    await tester.ensureVisible(pattern);
    await tester.enterText(pattern, 'Embroidered');
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();
    final item = controller.clothing.single;
    expect(item.referenceImageBase64, image);
    expect(item.name, 'My kurta');
    expect(item.attributes['pattern'], 'Embroidered');
    expect(item.category, 'Traditional Wear');
    expect(item.colorValue, 0xff0000ff);
  });

  testWidgets(
      'Lifestyle reminder opens the travel feature and marks the entry read',
      (tester) async {
    final controller = await _controller();
    await controller.saveNotificationSettings(
        const NotificationSettings(enabled: true, travel: true));
    await controller.addNotification(LifeNotification(
        id: 'smart/Travel/test',
        title: 'Weekend',
        message: 'Explore a trip',
        createdAt: DateTime.now(),
        type: 'Travel',
        action: 'travel'));
    var opened = false;
    await tester.pumpWidget(MaterialApp(
        home: DashboardScreen(
            controller: controller,
            onOpenTasks: () {},
            onOpenWardrobe: () {},
            onOpenBudget: () {},
            onOpenLostFound: () {},
            onOpenProfile: () {},
            onOpenTravel: () {
              opened = true;
            })));
    await tester.tap(find.byTooltip('Reminder center'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lifestyle'));
    await tester.pumpAndSettle();
    final action = find.text('Plan a Trip');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(controller.notifications.single.isRead, isTrue);
  });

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
    await tester.drag(find.byType(ListView).first, const Offset(0, -460));
    await tester.pumpAndSettle();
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
    await tester.ensureVisible(find.text('Save local profile'));
    await tester.tap(find.text('Save local profile'));
    await tester.pumpAndSettle();
    expect(controller.profile?.displayName, 'Taylor User');
    expect(controller.userDisplayName, 'Taylor User');
    expect(controller.authenticatedUser, isNotNull);
  });
}
