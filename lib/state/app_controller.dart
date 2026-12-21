import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/life_sync_models.dart';
import '../services/auth_service.dart';
import '../services/data_store.dart';

class AppController extends ChangeNotifier {
  AppController._(this._store, this._snapshot);

  final DataStore _store;
  AppSnapshot _snapshot;

  LifeSyncAuthUser? _authenticatedUser;
  Future<void> _writeQueue = Future<void>.value();

  static Future<AppController> load(DataStore store) async {
    return AppController._(store, const AppSnapshot());
  }

  bool get isAuthenticated => _authenticatedUser != null;

  List<LifeTask> get tasks => isAuthenticated
      ? UnmodifiableListView(_snapshot.tasks)
      : const <LifeTask>[];

  List<ClothingItem> get clothing => isAuthenticated
      ? UnmodifiableListView(_snapshot.clothing)
      : const <ClothingItem>[];

  List<Outfit> get outfits => isAuthenticated
      ? UnmodifiableListView(_snapshot.outfits)
      : const <Outfit>[];

  List<BudgetEntry> get budgetEntries => isAuthenticated
      ? UnmodifiableListView(_snapshot.budgetEntries)
      : const <BudgetEntry>[];

  List<LostFoundItem> get lostFoundItems => isAuthenticated
      ? UnmodifiableListView(_snapshot.lostFoundItems)
      : const <LostFoundItem>[];

  UserProfile? get profile => isAuthenticated ? _snapshot.profile : null;

  List<LifeEvent> get events =>
      isAuthenticated ? UnmodifiableListView(_snapshot.events) : const [];

  List<TravelTrip> get trips =>
      isAuthenticated ? UnmodifiableListView(_snapshot.trips) : const [];

  List<LifeNotification> get notifications => isAuthenticated
      ? UnmodifiableListView(_snapshot.notifications)
      : const [];

  BudgetSettings get budgetSettings =>
      isAuthenticated ? _snapshot.budgetSettings : const BudgetSettings();

  NotificationSettings get notificationSettings => isAuthenticated
      ? _snapshot.notificationSettings
      : const NotificationSettings();

  LifeSyncAuthUser? get authenticatedUser => _authenticatedUser;

  String? get userDisplayName {
    final user = _authenticatedUser;
    if (user == null) return null;

    final authenticatedName = user.displayName?.trim();
    if (authenticatedName != null && authenticatedName.isNotEmpty) {
      return authenticatedName;
    }

    final profileName = _snapshot.profile?.displayName.trim();
    return profileName == null || profileName.isEmpty ? null : profileName;
  }

  Future<void> setAuthenticatedUser(LifeSyncAuthUser? user) async {
    final newUserId = user?.id;
    final currentUserId = _authenticatedUser?.id;

    if (newUserId == currentUserId) return;

    _authenticatedUser = user;
    _snapshot = const AppSnapshot();

    notifyListeners();

    if (user == null) return;

    try {
      final loadedSnapshot = await _store.load(user.id);

      if (_authenticatedUser?.id != user.id) return;

      _snapshot = loadedSnapshot;
      notifyListeners();
    } catch (_) {
      if (_authenticatedUser?.id == user.id) {
        _authenticatedUser = null;
        _snapshot = const AppSnapshot();
        notifyListeners();
      }

      rethrow;
    }
  }

  Future<void> saveProfile(UserProfile profile) =>
      _commit((current) => _copy(current, profile: profile));

  Future<void> clearProfile() =>
      _commit((current) => _copy(current, clearProfile: true));

  Future<void> addTask(LifeTask task) =>
      _commit((current) => _copy(current, tasks: [...current.tasks, task]));

  Future<void> updateTask(LifeTask task) => _commit(
        (current) => _copy(
          current,
          tasks: current.tasks
              .map((item) => item.id == task.id ? task : item)
              .toList(),
        ),
      );

  Future<void> deleteTask(String id) => _commit(
        (current) => _copy(
          current,
          tasks: current.tasks.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addClothing(ClothingItem item) => _commit(
        (current) => _copy(current, clothing: [...current.clothing, item]),
      );

  Future<void> updateClothing(ClothingItem item) => _commit(
        (current) => _copy(
          current,
          clothing: current.clothing
              .map((value) => value.id == item.id ? item : value)
              .toList(),
        ),
      );

  Future<void> deleteClothing(String id) => _commit((current) {
        final remaining =
            current.clothing.where((item) => item.id != id).toList();

        final remainingIds = remaining.map((item) => item.id).toSet();

        final updatedOutfits = current.outfits
            .map(
              (outfit) => Outfit(
                id: outfit.id,
                name: outfit.name,
                occasion: outfit.occasion,
                itemIds: outfit.itemIds.where(remainingIds.contains).toList(),
                plannedDate: outfit.plannedDate,
                notes: outfit.notes,
              ),
            )
            .toList();

        return _copy(
          current,
          clothing: remaining,
          outfits: updatedOutfits,
        );
      });

  Future<void> addOutfit(Outfit outfit) => _commit(
        (current) => _copy(current, outfits: [...current.outfits, outfit]),
      );

  Future<void> updateOutfit(Outfit outfit) => _commit(
        (current) => _copy(
          current,
          outfits: current.outfits
              .map((item) => item.id == outfit.id ? outfit : item)
              .toList(),
        ),
      );

  Future<void> deleteOutfit(String id) => _commit(
        (current) => _copy(
          current,
          outfits: current.outfits.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addBudgetEntry(BudgetEntry entry) => _commit(
        (current) => _copy(
          current,
          budgetEntries: [...current.budgetEntries, entry],
        ),
      );

  Future<void> updateBudgetEntry(BudgetEntry entry) => _commit(
        (current) => _copy(
          current,
          budgetEntries: current.budgetEntries
              .map((item) => item.id == entry.id ? item : entry)
              .toList(),
        ),
      );

  Future<void> deleteBudgetEntry(String id) => _commit(
        (current) => _copy(
          current,
          budgetEntries:
              current.budgetEntries.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addLostFoundItem(LostFoundItem item) => _commit(
        (current) => _copy(
          current,
          lostFoundItems: [...current.lostFoundItems, item],
        ),
      );

  Future<void> updateLostFoundItem(LostFoundItem item) => _commit(
        (current) => _copy(
          current,
          lostFoundItems: current.lostFoundItems
              .map((value) => value.id == item.id ? item : value)
              .toList(),
        ),
      );

  Future<void> deleteLostFoundItem(String id) => _commit(
        (current) => _copy(
          current,
          lostFoundItems:
              current.lostFoundItems.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addEvent(LifeEvent event) =>
      _commit((current) => _copy(current, events: [...current.events, event]));

  Future<void> updateEvent(LifeEvent event) => _commit(
        (current) => _copy(
          current,
          events: current.events
              .map((item) => item.id == event.id ? event : item)
              .toList(),
        ),
      );

  Future<void> deleteEvent(String id) => _commit(
        (current) => _copy(
          current,
          events: current.events.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addTrip(TravelTrip trip) =>
      _commit((current) => _copy(current, trips: [...current.trips, trip]));

  Future<void> updateTrip(TravelTrip trip) => _commit(
        (current) => _copy(
          current,
          trips: current.trips
              .map((item) => item.id == trip.id ? trip : item)
              .toList(),
        ),
      );

  Future<void> deleteTrip(String id) => _commit(
        (current) => _copy(
          current,
          trips: current.trips.where((item) => item.id != id).toList(),
        ),
      );

  Future<void> addNotification(LifeNotification notification) => _commit(
        (current) => _copy(
          current,
          notifications: [...current.notifications, notification],
        ),
      );

  Future<void> markNotificationRead(String id) => _commit(
        (current) => _copy(
          current,
          notifications: current.notifications
              .map(
                (item) => item.id == id
                    ? LifeNotification(
                        id: item.id,
                        title: item.title,
                        message: item.message,
                        createdAt: item.createdAt,
                        type: item.type,
                        isRead: true,
                      )
                    : item,
              )
              .toList(),
        ),
      );

  Future<void> saveBudgetSettings(BudgetSettings settings) =>
      _commit((current) => _copy(current, budgetSettings: settings));

  Future<void> saveNotificationSettings(
    NotificationSettings settings,
  ) =>
      _commit((current) => _copy(
            current,
            notificationSettings: settings,
          ));

  AppSnapshot _copy(
    AppSnapshot current, {
    List<LifeTask>? tasks,
    List<ClothingItem>? clothing,
    List<Outfit>? outfits,
    List<BudgetEntry>? budgetEntries,
    List<LostFoundItem>? lostFoundItems,
    UserProfile? profile,
    List<LifeEvent>? events,
    List<TravelTrip>? trips,
    List<LifeNotification>? notifications,
    BudgetSettings? budgetSettings,
    NotificationSettings? notificationSettings,
    bool clearProfile = false,
  }) {
    return AppSnapshot(
      tasks: tasks ?? current.tasks,
      clothing: clothing ?? current.clothing,
      outfits: outfits ?? current.outfits,
      budgetEntries: budgetEntries ?? current.budgetEntries,
      lostFoundItems: lostFoundItems ?? current.lostFoundItems,
      profile: clearProfile ? null : profile ?? current.profile,
      events: events ?? current.events,
      trips: trips ?? current.trips,
      notifications: notifications ?? current.notifications,
      budgetSettings: budgetSettings ?? current.budgetSettings,
      notificationSettings:
          notificationSettings ?? current.notificationSettings,
    );
  }

  Future<void> _commit(AppSnapshot Function(AppSnapshot current) update) {
    final userId = _authenticatedUser?.id;

    if (userId == null) {
      return Future.error(
        const AuthException(AuthErrorCode.authenticationRequired),
      );
    }

    final operation = _writeQueue.then((_) async {
      if (_authenticatedUser?.id != userId) {
        throw const AuthException(AuthErrorCode.authenticationRequired);
      }

      final next = update(_snapshot);

      await _store.save(userId, next);

      _snapshot = next;
      notifyListeners();
    });

    _writeQueue = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return operation;
  }
}
