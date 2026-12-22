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
import 'package:geolocator/geolocator.dart';
import 'weather_service.dart';
import 'ai_assistant_service.dart';
import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import 'data_store.dart';

import 'notification_plan.dart';
export 'notification_plan.dart' show planReminders, Reminder;

class Reminders with WidgetsBindingObserver {
  Reminders(this.controller);
  final AppController controller;
  static final opened = ValueNotifier<String?>(null);
  static void route(String? payload) {
    if (payload != null) opened.value = payload.split('|').first;
  }

  String? lastDone;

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
  StreamSubscription<fcm.RemoteMessage>? foreground, openedPush;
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
      await local.initialize(
          const InitializationSettings(
              android: AndroidInitializationSettings('ic_reminder'),
              iOS: DarwinInitializationSettings(
                  requestAlertPermission: false,
                  requestBadgePermission: false,
                  requestSoundPermission: false)),
          onDidReceiveNotificationResponse: (r) => route(r.payload));
      final launch = await local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        route(launch?.notificationResponse?.payload);
      }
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
      openedPush = fcm.FirebaseMessaging.onMessageOpenedApp
          .listen((m) => route(m.data['action'] as String?));
      final initial = await messaging.getInitialMessage();
      route(initial?.data['action'] as String?);
      foreground = fcm.FirebaseMessaging.onMessage.listen((m) {
        if (controller.notificationSettings.enabled &&
            !controller.notificationSettings.quiet(DateTime.now()) &&
            m.notification != null) {
          local.show((m.messageId ?? 'important').hashCode,
              m.notification!.title, m.notification!.body, details,
              payload: m.data['action'] as String?);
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
            controller.notificationSettings.withChanges({'enabled': true}));
        return;
      }
    }
    final active =
        uid != null && granted && controller.notificationSettings.enabled;
    final now = DateTime.now();
    final settings = controller.notificationSettings;
    final records = controller.suggestionData.notifications;
    final plan = active
        ? [
            for (final n in records)
              if (!n.dismissed &&
                  n.createdAt.isAfter(now) &&
                  (n.id.startsWith('scheduled/') || n.id.startsWith('smart/')))
                Reminder(n.id, n.title, n.message, n.createdAt,
                    action: n.action)
          ]
        : <Reminder>[];
    final done = records.where((n) => n.id.startsWith('done/')).firstOrNull;
    if (active &&
        done != null &&
        settings.tasks &&
        !settings.quiet(now) &&
        !done.dismissed &&
        lastDone != done.id &&
        now.difference(done.createdAt).inSeconds < 30) {
      lastDone = done.id;
      final key = 'lastDone.$uid';
      if (prefs.getString(key) != done.id) {
        await prefs.setString(key, done.id);
        await local.show(Reminder(done.id, done.title, done.message, now).id,
            done.title, done.message, details,
            payload: 'tasks');
      }
    }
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
    openedPush?.cancel();
  }
}

class SuggestionCoordinator with WidgetsBindingObserver {
  SuggestionCoordinator(this.controller);
  final AppController controller;
  Timer? _timer, _debounce;
  bool _busy = false, _closed = false;
  DateTime? _weatherAttempt;
  String? _owner;
  void start() {
    WidgetsBinding.instance.addObserver(this);
    controller.addListener(changed);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    changed();
  }

  void changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) changed();
  }

  Future<void> refresh() async {
    final uid = controller.authenticatedUser?.id;
    if (uid == null ||
        _busy ||
        _closed ||
        !controller.notificationSettings.enabled) {
      return;
    }
    if (uid != _owner) {
      _owner = uid;
      _weatherAttempt = null;
    }
    bool valid() =>
        !_closed &&
        uid == controller.authenticatedUser?.id &&
        controller.notificationSettings.enabled;
    _busy = true;
    try {
      await controller.ready;
      if (!valid()) return;
      await controller.refreshPlan();
      if (!valid()) return;
      final p = controller.notificationSettings;
      if (!p.smart) return;
      if (p.weather &&
          controller.weather == null &&
          (_weatherAttempt == null ||
              DateTime.now().difference(_weatherAttempt!) >
                  const Duration(hours: 2))) {
        _weatherAttempt = DateTime.now();
        try {
          final permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse) {
            final weather = await currentWeather();
            if (valid() && controller.notificationSettings.weather) {
              controller.cacheWeather(weather);
            }
          }
        } catch (_) {
          /* Skip weather suggestions when offline or permission changes. */
        }
      }
      if (!valid()) return;
      final snapshot = controller.suggestionData;
      final candidate = suggest(snapshot, DateTime.now(), controller.weather);
      if (candidate == null) return;
      var message = candidate.message;
      if (p.ai) {
        try {
          final answer = await GeminiAssistantService(
              weather: () =>
                  controller.weather).ask(
              message:
                  'Write one concise lifestyle notification under 200 characters for this opportunity: ${candidate.message}. Respect my saved preferences. Use only facts available, do not claim actions or invent weather, clothing or events. No markdown.');
          if (answer.length <= 220) message = answer;
        } catch (_) {
          /* The original schedule-based recommendation is independently useful. */
        }
      }
      if (!valid() || !identical(snapshot, controller.suggestionData)) return;
      final earliest = DateTime.now().add(const Duration(seconds: 15));
      await controller.addNotification(LifeNotification(
          id: candidate.id,
          title: candidate.title,
          message: message,
          type: candidate.type,
          action: candidate.action,
          createdAt: awake(
              candidate.createdAt.isBefore(earliest)
                  ? earliest
                  : candidate.createdAt,
              p)));
    } catch (_) {
      if (valid()) {
        Reminders.status.value = 'Unable to refresh reminders. Will retry.';
      }
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _debounce?.cancel();
    controller.removeListener(changed);
    WidgetsBinding.instance.removeObserver(this);
  }
}

Future<WeatherSnapshot> currentWeather() async {
  const service = WeatherService();
  final position =
      await service.getCurrentPosition().timeout(const Duration(seconds: 15));
  return service
      .getWeather(latitude: position.latitude, longitude: position.longitude)
      .timeout(const Duration(seconds: 12));
}
