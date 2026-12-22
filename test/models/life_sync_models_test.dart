import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';

void main() {
  test(
      'Legacy profiles keep a neutral companion and optional gender round trips',
      () {
    expect(UserProfile.fromJson({'displayName': 'Sam'}).gender, isEmpty);
    for (final gender in ['male', 'female']) {
      final profile = UserProfile.fromJson({'gender': gender.toUpperCase()});
      expect(profile.toJson()['gender'], gender);
    }
  });
  test('app snapshot round-trips all feature data', () {
    final snapshot = AppSnapshot(
      tasks: [
        LifeTask(
          id: 'task-1',
          title: 'Review',
          dueAt: DateTime.utc(2026, 12, 11),
          isCompleted: true,
        ),
      ],
      clothing: const [
        ClothingItem(
          id: 'clothing-1',
          name: 'Jacket',
          category: 'Outerwear',
          colorValue: 0xFF1B4332,
          referenceImageBase64: 'aW1hZ2U=',
        ),
      ],
      outfits: [
        Outfit(
          id: 'outfit-1',
          name: 'Work',
          itemIds: const ['clothing-1'],
          plannedDate: DateTime.utc(2026, 12, 12),
        ),
      ],
      budgetEntries: [
        BudgetEntry(
          id: 'entry-1',
          title: 'Monthly pay',
          amount: 1250.5,
          type: 'Income',
          category: 'Salary',
          date: DateTime.utc(2026, 12, 1),
        ),
      ],
      lostFoundItems: [
        LostFoundItem(
          id: 'item-1',
          title: 'Keys',
          type: 'Lost',
          status: 'Resolved',
          date: DateTime.utc(2026, 12, 2),
          location: 'Library',
        ),
      ],
      profile: const UserProfile(
        displayName: 'Sample User',
        gender: 'female',
        email: 'sample@example.com',
      ),
    );

    final decoded = AppSnapshot.fromJson(snapshot.toJson());

    expect(decoded.toJson(), snapshot.toJson());
  });

  test('rejects unknown data schema versions', () {
    expect(
      () => AppSnapshot.fromJson({'schemaVersion': 3}),
      throwsFormatException,
    );
  });
}
