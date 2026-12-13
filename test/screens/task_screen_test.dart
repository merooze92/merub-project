import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/screens/task_screen.dart';
import 'package:lifesync/services/data_store.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/services/auth_service.dart';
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

void main() {
  testWidgets('creates a validated task and marks it complete', (tester) async {
    final controller = await AppController.load(_MemoryDataStore());
    controller.setAuthenticatedUser(
      const LifeSyncAuthUser(
        id: 'test-user',
        email: 'test@example.com',
        displayName: 'Test User',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TaskScreen(
          controller: controller,
          authAccess: AuthRequiredPrompt(
            authService: const UnconfiguredFirebaseAuthService(),
            controller: controller,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Add Task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a task title.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Submit report');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();

    expect(controller.tasks, hasLength(1));
    expect(controller.tasks.single.title, 'Submit report');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(controller.tasks.single.isCompleted, isTrue);
  });
}
