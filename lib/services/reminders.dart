import 'dart:async';
import 'package:app_settings/app_settings.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart' as fcm;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import 'data_store.dart';

class Reminder {
  Reminder(this.key, this.title, this.body, this.time);
  final String key, title, body;
  final DateTime time;
  int get id =>
      key.codeUnits.fold<int>(17, (h, c) => (31 * h + c) & 0x7fffffff);
  String get payload => '$key|${time.millisecondsSinceEpoch}|$title|$body';
}

List<Reminder> planReminders(DateTime now, Iterable<LifeTask> tasks,
    Iterable<LifeEvent> events, Iterable<Outfit> outfits) {
  final result = <String, Reminder>{};
  void add(String key, String title, String body, DateTime at) {
    if (at.isAfter(now)) result[key] = Reminder(key, title, body, at);
  }

  for (final t in tasks.where((t) => !t.isCompleted)) {
    add(
        'soon/${t.id}',
        t.priority == 'High' ? 'Important · due in an hour' : 'Due in an hour',
        t.title,
        t.dueAt.subtract(const Duration(hours: 1)));
    add('due/${t.id}', 'Task due', t.title, t.dueAt);
    add('late/${t.id}', 'Task overdue', t.title,
        t.dueAt.add(const Duration(hours: 1)));
  }
  for (final e in events) {
    add('event/${e.id}', 'Starts in 15 minutes', e.title,
        e.startsAt.subtract(const Duration(minutes: 15)));
    add('start/${e.id}', 'Starting now', e.title, e.startsAt);
  }
  for (final o in outfits) {
    final d = o.plannedDate;
    if (d != null) {
      add('look/${o.id}', 'Today’s outfit', o.name,
          DateTime(d.year, d.month, d.day, 8));
    }
  }
  return result.values.toList()..sort((a, b) => a.time.compareTo(b.time));
}

class Reminders with WidgetsBindingObserver {
  Reminders(this.controller);
  final AppController controller;
  static bool get supported =>
      !kIsWeb &&
      [TargetPlatform.android, TargetPlatform.iOS]
          .contains(defaultTargetPlatform);
  static final status = ValueNotifier<String>('Checking device permission…');
  static Future<void> settings() =>
      AppSettings.openAppSettings(type: AppSettingsType.notification);
  final local = FlutterLocalNotificationsPlugin();
  final messaging = fcm.FirebaseMessaging.instance;
  static const details = NotificationDetails(
      android: AndroidNotificationDetails(
          'lifesync_schedule', 'LifeSync reminders',
          importance: Importance.high, priority: Priority.high),
      iOS: DarwinNotificationDetails());
  StreamSubscription<String>? refresh;
  StreamSubscription<fcm.RemoteMessage>? foreground;
  bool closed = false;
  Future<void> queue = Future.value();
  String? owner, token;

  static bool shouldExplain({required bool granted, required bool asked}) =>
      !granted && !asked;

  Future<bool> allowed() async {
    final s = (await messaging.getNotificationSettings()).authorizationStatus;
    return s == fcm.AuthorizationStatus.authorized ||
        s == fcm.AuthorizationStatus.provisional;
  }

  Future<void> start(BuildContext context) async {
    try {
      await local.initialize(const InitializationSettings(
          android: AndroidInitializationSettings('ic_reminder'),
          iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false)));
      final prefs = await SharedPreferences.getInstance();
      if (shouldExplain(
              granted: await allowed(),
              asked: prefs.getBool('askedReminders') ?? false) &&
          context.mounted) {
        await prefs.setBool('askedReminders', true);
        if (!context.mounted) return;
        final consent = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
                    icon: const Icon(Icons.notifications_active_outlined,
                        size: 36),
                    title: const Text('Stay ahead of your day'),
                    content: const Text(
                        'Allow LifeSync to remind you about deadlines, overdue tasks and scheduled activities. Manage reminders in Profile at any time.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Not now')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Allow notifications'))
                    ]));
        if (consent == true) {
          await messaging.requestPermission();
          if (await allowed()) await prefs.setBool('enableFirstAccount', true);
        }
      }
      if (closed) return;
      WidgetsBinding.instance.addObserver(this);
      controller.addListener(sync);
      // Admin SDK sends to FCM tokens. FID registration is opt-in.
      // ignore: deprecated_member_use
      refresh = messaging.onTokenRefresh.listen((_) => sync());
      foreground = fcm.FirebaseMessaging.onMessage.listen((m) {
        if (controller.notificationSettings.enabled && m.notification != null) {
          local.show((m.messageId ?? 'important').hashCode,
              m.notification!.title, m.notification!.body, details);
        }
      });
      sync();
    } catch (_) {
      status.value =
          'Could not initialize notifications. Check device settings.';
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync();
  }

  void sync() {
    queue = queue.then((_) => reconcile()).catchError((Object _) {
      status.value = 'Could not update reminders. Reopen LifeSync to retry.';
    });
  }

  Future<void> reconcile() async {
    if (closed) return;
    await controller.ready;
    final uid = controller.authenticatedUser?.id;
    final granted = await allowed();
    final prefs = await SharedPreferences.getInstance();
    if (uid != controller.authenticatedUser?.id || closed) return;
    if (uid != null && granted && prefs.getBool('enableFirstAccount') == true) {
      await prefs.remove('enableFirstAccount');
      if (!controller.notificationSettings.enabled) {
        await controller.saveNotificationSettings(
            const NotificationSettings(enabled: true));
        return;
      }
    }
    final active =
        uid != null && granted && controller.notificationSettings.enabled;
    final plan = active
        ? planReminders(DateTime.now(), controller.tasks, controller.events,
            controller.outfits)
        : <Reminder>[];
    final upcoming = {for (final r in plan.take(60)) r.id: r};
    if (!active || (owner != null && owner != uid)) {
      await local.cancelAll();
    }
    final pending = await local.pendingNotificationRequests();
    for (final p in pending) {
      if (upcoming[p.id]?.payload == p.payload && upcoming.containsKey(p.id)) {
        upcoming.remove(p.id);
      } else {
        await local.cancel(p.id);
      }
    }

    for (final r in upcoming.values) {
      if (r.time.isAfter(DateTime.now())) {
        await local.zonedSchedule(
            r.id, r.title, r.body, tz.TZDateTime.from(r.time, tz.UTC), details,
            payload: r.payload,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
      }
    }
    status.value = !granted
        ? 'Permission off · open device settings'
        : !active
            ? 'Permission granted · reminders off'
            : '${plan.length.clamp(0, 60)} scheduled on this device';
    if (Firebase.apps.isEmpty) return;
    try {
      if (!active &&
          (token != null || prefs.containsKey('registeredPushUid'))) {
        if (uid == owner && token != null) await register(token!, false);
        // Admin SDK sends to FCM tokens. FID registration is opt-in.
        // ignore: deprecated_member_use
        await messaging.deleteToken();
        await prefs.remove('registeredPushUid');
        token = null;
        owner = null;
        FirestoreDataStore.writerDevice = null;
      } else if (active) {
        // Admin SDK sends to FCM tokens. FID registration is opt-in.
        // ignore: deprecated_member_use
        final current = await messaging.getToken();
        if (current == null) throw StateError('No push token');
        if (current != token || owner != uid) {
          if (controller.authenticatedUser?.id != uid) return;
          FirestoreDataStore.writerDevice = await register(current, true);
          token = current;
          owner = uid;
          await prefs.setString('registeredPushUid', uid);
        }
      }
    } catch (_) {
      if (active) status.value += '. Push unavailable.';
    }
  }

  Future<String> register(String value, bool enabled) async =>
      (await FirebaseFunctions.instance
              .httpsCallable('reminderDevice',
                  options: HttpsCallableOptions(
                      timeout: const Duration(seconds: 10)))
              .call<String>({'token': value, 'enabled': enabled}))
          .data;

  void dispose() {
    closed = true;
    controller.removeListener(sync);
    WidgetsBinding.instance.removeObserver(this);
    refresh?.cancel();
    foreground?.cancel();
  }
}
