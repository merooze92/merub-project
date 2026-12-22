import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/services/auth_service.dart';
import 'package:lifesync/services/data_store.dart';
import 'package:lifesync/state/app_controller.dart';

class _MemoryDataStore implements DataStore {
  AppSnapshot snapshot = const AppSnapshot();

  @override
  Future<AppSnapshot> load(String userId) async => snapshot;

  @override
  Future<void> save(String userId, AppSnapshot snapshot) async {
    this.snapshot = snapshot;
  }
}

const _testUser = LifeSyncAuthUser(
  id: 'test-user',
  email: 'test@example.com',
  displayName: 'Test User',
);

Future<AppController> _authenticatedController(DataStore store) async {
  final controller = await AppController.load(store);
  await controller.setAuthenticatedUser(_testUser);
  return controller;
}

void main() {
  group('AppController', () {
    test(
        'Completing a task cancels future alerts and persists one dismissible record',
        () async {
      final store = _MemoryDataStore();
      final c = await _authenticatedController(store);
      await c.saveNotificationSettings(const NotificationSettings(
          enabled: true, quietStart: 0, quietEnd: 0));
      final task = LifeTask(
          id: 'one',
          title: 'Class',
          dueAt: DateTime.now().add(const Duration(days: 2)));
      await c.addTask(task);
      expect(c.notifications, isEmpty);
      expect(store.snapshot.notifications.length, 4);
      await c.updateTask(task.copyWith(isCompleted: true));
      await c.updateTask(task.copyWith(isCompleted: true));
      final restored = await _authenticatedController(store);
      final n = restored.notifications.single;
      expect(store.snapshot.notifications.single.id, startsWith('done/'));
      await restored.markNotificationRead(n.id);
      expect(restored.notifications.single.isRead, isTrue);
      await restored.changeNotification(n.id, read: false);
      expect(restored.notifications.single.isRead, isFalse);
      await restored.changeNotification(n.id, dismissed: true);
      expect((await _authenticatedController(store)).notifications, isEmpty);
    });
    test('serializes concurrent writes and restores saved tasks', () async {
      final store = _MemoryDataStore();
      final controller = await _authenticatedController(store);
      final firstTask = LifeTask(
        id: 'first',
        title: 'First task',
        dueAt: DateTime(2026, 12, 1),
      );
      final secondTask = LifeTask(
        id: 'second',
        title: 'Second task',
        dueAt: DateTime(2026, 12, 2),
      );

      await Future.wait([
        controller.addTask(firstTask),
        controller.addTask(secondTask),
      ]);

      expect(
          controller.tasks.map((task) => task.id).toSet(), {'first', 'second'});
      final restored = await AppController.load(store);
      await restored.setAuthenticatedUser(_testUser);
      expect(restored.tasks, hasLength(2));
      expect(
        restored.tasks.map((task) => task.title).toSet(),
        {'First task', 'Second task'},
      );
    });

    test('deleting clothing removes references from outfits', () async {
      final store = _MemoryDataStore();
      final controller = await _authenticatedController(store);
      await controller.addClothing(
        const ClothingItem(id: 'shirt', name: 'Shirt', category: 'Tops'),
      );
      await controller.addClothing(
        const ClothingItem(id: 'shoes', name: 'Shoes', category: 'Shoes'),
      );
      await controller.addOutfit(
        const Outfit(
          id: 'outfit',
          name: 'Daily',
          itemIds: ['shirt', 'shoes'],
        ),
      );

      await controller.deleteClothing('shirt');

      expect(controller.clothing.map((item) => item.id), ['shoes']);
      expect(controller.outfits.single.itemIds, ['shoes']);
      expect(store.snapshot.outfits.single.itemIds, ['shoes']);
    });

    test('selected profile takes precedence over account name', () async {
      final controller = await _authenticatedController(_MemoryDataStore());
      await controller.saveProfile(
        const UserProfile(displayName: 'Local Name'),
      );
      expect(controller.userDisplayName, 'Local Name');

      await controller.setAuthenticatedUser(
        const LifeSyncAuthUser(
          id: 'user-id',
          email: 'user@example.com',
          displayName: 'Account Name',
        ),
      );

      expect(controller.userDisplayName, 'Local Name');

      await controller.setAuthenticatedUser(
        const LifeSyncAuthUser(id: 'nameless-user', email: 'user@example.com'),
      );
      expect(controller.userDisplayName, 'Local Name');

      await controller.setAuthenticatedUser(null);
      expect(controller.userDisplayName, isNull);
      expect(controller.profile, isNull);
    });

    test('email is not used as the display name when no name is available',
        () async {
      final controller = await _authenticatedController(_MemoryDataStore());
      await controller.setAuthenticatedUser(
        const LifeSyncAuthUser(
          id: 'nameless-user',
          email: 'user@example.com',
        ),
      );

      expect(controller.userDisplayName, isNull);
    });

    test('guests cannot read or change account data', () async {
      final task = LifeTask(
        id: 'private-task',
        title: 'Private task',
        dueAt: DateTime(2026, 12, 1),
      );
      final store = _MemoryDataStore()
        ..snapshot = AppSnapshot(
          tasks: [task],
          profile: const UserProfile(displayName: 'Private Name'),
        );
      final controller = await AppController.load(store);

      expect(controller.tasks, isEmpty);
      expect(controller.profile, isNull);
      await expectLater(
        controller.addTask(task),
        throwsA(
          isA<AuthException>().having(
            (error) => error.code,
            'code',
            AuthErrorCode.authenticationRequired,
          ),
        ),
      );
      await controller.setAuthenticatedUser(_testUser);
      expect(controller.tasks.single.id, 'private-task');
    });
  });
}
