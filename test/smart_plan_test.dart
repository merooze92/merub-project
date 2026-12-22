import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/models/life_sync_models.dart';
import 'package:lifesync/services/notification_plan.dart';
import 'package:lifesync/services/weather_service.dart';

void main() {
  const prefs = NotificationSettings(enabled: true, weather: true);
  final now = DateTime(2026, 12, 21, 6);
  test(
      'Daily digest, quiet hours, overdue and cancellation survive snapshot persistence',
      () {
    final task = LifeTask(
        id: 'x',
        title: 'Revision',
        priority: 'High',
        dueAt: DateTime(2026, 12, 21, 23));
    final records = reconcileHistory(
        AppSnapshot(tasks: [task], notificationSettings: prefs), now);
    expect(records.map((n) => n.createdAt),
        [DateTime(2026, 12, 21, 8), DateTime(2026, 12, 22, 7)]);
    expect(records.first.message, contains('1 high priority'));
    final restored = AppSnapshot.fromJson(AppSnapshot(
            tasks: [task], notificationSettings: prefs, notifications: records)
        .toJson());
    expect(reconcileHistory(restored, now).map((n) => n.id),
        records.map((n) => n.id));
    expect(
        reconcileHistory(
            AppSnapshot(notifications: records, notificationSettings: prefs),
            now),
        isEmpty);
  });
  test(
      'Weather uses seasonal inventory, respects preferences and suppresses repeats',
      () {
    const item = ClothingItem(
        id: 'id',
        name: 'Wool coat',
        category: 'Outerwear',
        season: 'Winter',
        referenceImageBase64: 'image',
        attributes: {'material': 'wool'});
    const weather = WeatherSnapshot(
        temperature: 9,
        weatherCode: 0,
        humidity: 45,
        windSpeed: 1,
        dailyHigh: 14,
        dailyLow: 7);
    const data = AppSnapshot(clothing: [item], notificationSettings: prefs);
    expect(suggest(data, now, null), isNull);
    final n = suggest(data, now, weather)!;
    expect(n.action, 'style:id');
    expect(n.message, contains(item.name));
    expect(n.createdAt.hour, 7);
    final saved = AppSnapshot.fromJson(AppSnapshot(
            clothing: [item], notifications: [n], notificationSettings: prefs)
        .toJson());
    expect(saved.clothing.single.attributes, item.attributes);
    expect(saved.notifications.single.action, n.action);
    expect(suggest(saved, now.add(const Duration(hours: 30)), weather), isNull);
    expect(
        suggest(saved, now.add(const Duration(days: 4)), weather), isNotNull);
    expect(suggest(const AppSnapshot(), now, weather), isNull);
  });
}
