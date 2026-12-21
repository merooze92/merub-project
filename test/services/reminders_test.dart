import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/services/reminders.dart';

void main() {
  final now = DateTime(2026, 5, 1, 7);
  final due = now.add(const Duration(hours: 3));
  final task = LifeTask(id: 'a', title: 'Submit', priority: 'High', dueAt: due);
  test('permission rationale appears only once and only without permission',
      () {
    for (final granted in [true, false]) {
      for (final asked in [true, false]) {
        expect(Reminders.shouldExplain(granted: granted, asked: asked),
            !granted && !asked);
      }
    }
  });
  test('upcoming, due and overdue deduplicate and update with the task', () {
    final plan = planReminders(now, [task, task], [], []);
    expect(plan.map((r) => r.time.difference(due).inMinutes), [-60, 0, 60]);
    expect(plan.first.title, contains('Important'));
    final moved = planReminders(
        now, [task.copyWith(dueAt: due.add(const Duration(days: 1)))], [], []);
    expect(moved.map((r) => r.id), plan.map((r) => r.id));
    expect(moved.first.payload, isNot(plan.first.payload));
    expect(planReminders(now, [task.copyWith(isCompleted: true)], [], []),
        isEmpty);
    expect(planReminders(due, [task], [], []).single.title, 'Task overdue');
    expect(planReminders(due.add(const Duration(hours: 2)), [task], [], []),
        isEmpty);
  });
  test('activities and planned outfits are scheduled from saved dates', () {
    final plan = planReminders(
        now,
        [],
        [LifeEvent(id: 'm', title: 'Meet', startsAt: due)],
        [Outfit(id: 'o', name: 'Green', plannedDate: now)]);
    expect(plan.map((r) => r.time.difference(now).inMinutes), [60, 165, 180]);
  });
}
