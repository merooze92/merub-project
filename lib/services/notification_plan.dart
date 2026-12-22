import '../models/life_sync_models.dart';
import 'weather_service.dart';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
String dayKey(DateTime day) => day.toIso8601String().split('T').first;
DateTime awake(DateTime date, NotificationSettings settings) {
  if (!settings.quiet(date)) return date;
  final end = DateTime(date.year, date.month, date.day, settings.quietEnd);
  return end.isAfter(date)
      ? end
      : DateTime(date.year, date.month, date.day + 1, settings.quietEnd);
}

class Reminder {
  Reminder(this.key, this.title, this.body, this.time, {this.action = 'tasks'});
  final String key, title, body, action;
  final DateTime time;
  int get id =>
      key.codeUnits.fold<int>(17, (h, c) => (31 * h + c) & 0x7fffffff);
  String get payload =>
      '$action|$key|${time.millisecondsSinceEpoch}|$title|$body';
  LifeNotification get record => LifeNotification(
      id: 'scheduled/$key/${time.millisecondsSinceEpoch}',
      title: title,
      message: body,
      createdAt: time,
      action: action,
      type: key.startsWith('look/') ? 'Wardrobe' : 'Task');
}

List<Reminder> planReminders(DateTime now, Iterable<LifeTask> tasks,
    Iterable<LifeEvent> events, Iterable<Outfit> outfits,
    {NotificationSettings? settings}) {
  final result = <String, Reminder>{};
  final prefs = settings ??
      const NotificationSettings(
          enabled: true, quietStart: 0, quietEnd: 0, summary: false);
  if (!prefs.enabled) return [];
  void add(String key, String title, String body, DateTime at,
      {String action = 'tasks'}) {
    if (at.isAfter(now) && !prefs.quiet(at)) {
      result[key] = Reminder(key, title, body, at, action: action);
    }
  }

  if (prefs.tasks) {
    final open = tasks.where((t) => !t.isCompleted).toList();
    for (final t in open) {
      add(
          'soon/${t.id}',
          t.priority == 'High'
              ? 'Important · due in an hour'
              : 'Due in an hour',
          t.title,
          t.dueAt.subtract(const Duration(hours: 1)));
      add('due/${t.id}', 'Task due', t.title, t.dueAt);
      add('late/${t.id}', 'Task overdue', t.title,
          awake(t.dueAt.add(const Duration(hours: 1)), prefs));
    }
    for (final e in events) {
      add('event/${e.id}', 'Starts in 15 minutes', e.title,
          e.startsAt.subtract(const Duration(minutes: 15)));
      add('start/${e.id}', 'Starting now', e.title, e.startsAt);
    }
    if (prefs.summary) {
      for (var offset = 0; offset < 7; offset++) {
        final morning =
            awake(DateTime(now.year, now.month, now.day + offset, 8), prefs);
        final today = open.where((t) => sameDay(t.dueAt, morning)).toList();
        final count = events.where((e) => sameDay(e.startsAt, morning)).length;
        if (today.isNotEmpty || count > 0) {
          final high = today.where((t) => t.priority == 'High').length;
          add(
              'summary/${dayKey(morning)}',
              'Your day ahead',
              '${today.length} tasks due · $high high priority · $count events',
              morning);
        }
      }
    }
  }
  for (final o in outfits) {
    if (!prefs.planned) break;
    final d = o.plannedDate;
    if (d != null) {
      add('look/${o.id}', 'Today’s outfit', o.name,
          awake(DateTime(d.year, d.month, d.day, 8), prefs),
          action: 'wardrobe');
    }
  }
  return result.values.toList()..sort((a, b) => a.time.compareTo(b.time));
}

List<LifeNotification> reconcileHistory(AppSnapshot current, DateTime now) {
  final prefs = current.notificationSettings;
  final retained = current.notifications
      .where((n) =>
          !n.createdAt.isAfter(now) ||
          (!n.id.startsWith('scheduled/') && !n.id.startsWith('smart/')))
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final scheduled = planReminders(
      now, current.tasks, current.events, current.outfits,
      settings: prefs);
  final upcoming = [
    for (final r in scheduled) r.record,
    for (final n in current.notifications)
      if (n.id.startsWith('smart/') &&
          n.createdAt.isAfter(now) &&
          prefs.enabled &&
          !prefs.quiet(n.createdAt) &&
          prefs.toJson()[n.type.toLowerCase()] == true)
        n
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return [...retained.take(120), ...upcoming.take(60)];
}

LifeNotification? suggest(
    AppSnapshot data, DateTime now, WeatherSnapshot? weather) {
  final p = data.notificationSettings;
  if (!p.enabled || !p.smart) return null;
  final past =
      data.notifications.where((n) => n.id.startsWith('smart/')).toList();
  if (past
      .any((n) => now.difference(n.createdAt) < Duration(hours: p.interval))) {
    return null;
  }
  final at = awake(now.add(const Duration(seconds: 20)), p);
  final choices = <LifeNotification>[];
  void offer(
      String type, String signature, String title, String body, String action) {
    final prefix = 'smart/$type/$signature/';
    if (!past.any((n) =>
        n.id.startsWith(prefix) &&
        at.difference(n.createdAt) < const Duration(days: 3))) {
      choices.add(LifeNotification(
          id: '$prefix${dayKey(at)}',
          title: title,
          message: body,
          createdAt: at,
          type: type,
          action: action));
    }
  }

  final events = data.events
      .where((e) =>
          e.startsAt.isAfter(at) &&
          e.startsAt.isBefore(at.add(const Duration(days: 7))))
      .toList()
    ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final pending = data.tasks
      .where((t) =>
          !t.isCompleted &&
          t.dueAt.isAfter(at) &&
          t.dueAt.isBefore(at.add(const Duration(days: 7))))
      .toList();
  if (p.weather &&
      weather != null &&
      at.difference(now) < const Duration(hours: 2)) {
    final season = weather.temperature >= 26
        ? 'Summer'
        : weather.temperature < 17
            ? 'Winter'
            : 'Spring/Autumn';
    final piece = data.clothing.where((c) => c.season == season).firstOrNull;
    offer(
        'Weather',
        '${weather.weatherCode}-$season',
        '${weather.temperature.round()}°C · ${weather.condition}',
        '${weather.suggestion}${piece == null ? '' : ' Consider ${piece.name} from your $season wardrobe.'}',
        piece == null || piece.referenceImageBase64.isEmpty
            ? 'wardrobe'
            : 'style:${piece.id}');
  }
  if (p.wardrobe && data.clothing.isNotEmpty) {
    final recent = data.outfits
        .where((o) =>
            o.plannedDate != null &&
            o.plannedDate!.isAfter(at.subtract(const Duration(days: 14))))
        .expand((o) => o.itemIds)
        .toSet();
    for (final c in data.clothing.where((c) => !recent.contains(c.id))) {
      offer(
          'Wardrobe',
          c.id,
          'Plan a fresh combination',
          events.isNotEmpty
              ? 'Consider styling ${c.name} for ${events.first.title}.'
              : '${c.name} has no recent outfit plan. Explore a pairing from your wardrobe.',
          c.referenceImageBase64.isEmpty ? 'wardrobe' : 'style:${c.id}');
    }
  }
  if (p.travel) {
    final trip = data.trips.where((t) => t.endedAt == null).firstOrNull;
    final saturday =
        DateTime(at.year, at.month, at.day + (6 - at.weekday + 7) % 7);
    final end = DateTime(saturday.year, saturday.month, saturday.day + 2);
    if (trip != null) {
      offer('Travel', trip.id, 'Pack for ${trip.destination.label}',
          'Review your wardrobe and plan an outfit for the trip.', 'wardrobe');
    } else if (!data.tasks.any((t) =>
            !t.isCompleted &&
            !t.dueAt.isBefore(saturday) &&
            t.dueAt.isBefore(end)) &&
        !data.events.any((e) =>
            e.startsAt.isBefore(end) &&
            !(e.endsAt ?? e.startsAt).isBefore(saturday))) {
      offer(
          'Travel',
          dayKey(saturday),
          'An opening this weekend',
          'No deadlines or events are saved for the weekend. Explore a short trip.',
          'travel');
    }
  }
  if (p.productivity) {
    final done = data.notifications
        .where((n) => n.id.startsWith('done/') && sameDay(n.createdAt, at))
        .length;
    if (done >= 2) {
      offer(
          'Productivity',
          'progress',
          'Progress today',
          'You completed $done tasks today. Check what’s left before taking a break.',
          'tasks');
    }
    if (pending.length + events.length >= 5) {
      offer(
          'Productivity',
          'busy',
          'Plan your next seven days',
          '${pending.length} upcoming deadlines and ${events.length} events. Set aside a planning break.',
          'tasks');
    } else {
      final start = DateTime(at.year, at.month, at.day, 15),
          end = start.add(const Duration(hours: 1));
      if (at.isBefore(start) &&
          !data.events.any((e) =>
              e.startsAt.isBefore(end) &&
              !(e.endsAt ?? e.startsAt).isBefore(start)) &&
          !pending
              .any((t) => !t.dueAt.isBefore(start) && t.dueAt.isBefore(end))) {
        offer(
            'Productivity',
            'break',
            'A free hour at 3 pm',
            'No saved deadlines or events overlap 3–4 pm. Add time for ${p.preferences.isEmpty ? 'a favorite activity' : p.preferences}.',
            'create');
      }
    }
  }
  return choices.firstOrNull;
}
