class LifeTask {
  const LifeTask({
    required this.id,
    required this.title,
    required this.dueAt,
    this.description = '',
    this.category = 'Personal',
    this.priority = 'Medium',
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final String description;
  final DateTime dueAt;
  final String category;
  final String priority;
  final bool isCompleted;

  LifeTask copyWith({
    String? title,
    String? description,
    DateTime? dueAt,
    String? category,
    String? priority,
    bool? isCompleted,
  }) {
    return LifeTask(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueAt: dueAt ?? this.dueAt,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'dueAt': dueAt.toIso8601String(),
        'category': category,
        'priority': priority,
        'isCompleted': isCompleted,
      };

  factory LifeTask.fromJson(Map<String, dynamic> json) => LifeTask(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        dueAt: DateTime.parse(json['dueAt'] as String),
        category: json['category'] as String? ?? 'Personal',
        priority: json['priority'] as String? ?? 'Medium',
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

class ClothingItem {
  const ClothingItem({
    required this.id,
    required this.name,
    required this.category,
    this.colorName = 'Blue',
    this.colorValue = 0xFF1976D2,
    this.season = 'All Season',
    this.notes = '',
    this.referenceImageBase64 = '',
    this.attributes = const {},
  });

  final String id;
  final String name;
  final String category;
  final String colorName;
  final int colorValue;
  final String season;
  final String notes;
  final String referenceImageBase64;
  final Map<String, String> attributes;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'colorName': colorName,
        'colorValue': colorValue,
        'season': season,
        'notes': notes,
        'referenceImageBase64': referenceImageBase64,
        'attributes': attributes,
      };

  factory ClothingItem.fromJson(Map<String, dynamic> json) => ClothingItem(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        colorName: json['colorName'] as String? ?? 'Blue',
        colorValue: json['colorValue'] as int? ?? 0xFF1976D2,
        season: json['season'] as String? ?? 'All Season',
        notes: json['notes'] as String? ?? '',
        attributes: Map<String, String>.from(json['attributes'] ?? {}),
        referenceImageBase64: json['referenceImageBase64'] as String? ?? '',
      );
}

class Outfit {
  const Outfit({
    required this.id,
    required this.name,
    this.occasion = 'Daily Use',
    this.itemIds = const [],
    this.plannedDate,
    this.notes = '',
  });

  final String id;
  final String name;
  final String occasion;
  final List<String> itemIds;
  final DateTime? plannedDate;
  final String notes;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'occasion': occasion,
        'itemIds': itemIds,
        'plannedDate': plannedDate?.toIso8601String(),
        'notes': notes,
      };

  factory Outfit.fromJson(Map<String, dynamic> json) => Outfit(
        id: json['id'] as String,
        name: json['name'] as String,
        occasion: json['occasion'] as String? ?? 'Daily Use',
        itemIds: (json['itemIds'] as List<dynamic>? ?? const []).cast<String>(),
        plannedDate: json['plannedDate'] == null
            ? null
            : DateTime.parse(json['plannedDate'] as String),
        notes: json['notes'] as String? ?? '',
      );
}

class BudgetEntry {
  const BudgetEntry({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    this.notes = '',
    this.account = '',
    this.target = '',
    this.version = 0,
    this.reference = '',
    this.source = 'Manual',
  });

  final String id;
  final String title;
  final double amount;
  final String type;
  final String category;
  final DateTime date;
  final String notes;
  final String account, target, reference, source;
  final int version;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'type': type,
        'category': category,
        'date': date.toIso8601String(),
        'notes': notes,
        'account': account,
        'target': target,
        'version': version,
        'reference': reference,
        'source': source,
      };

  factory BudgetEntry.fromJson(Map<String, dynamic> json) => BudgetEntry(
        account: json['account'] ?? '',
        target: json['target'] ?? '',
        reference: json['reference'] ?? '',
        source: json['source'] ?? 'Manual',
        version: json['version'] ?? 0,
        id: json['id'] as String,
        title: json['title'] as String,
        amount: (json['amount'] as num).toDouble(),
        type: json['type'] as String,
        category: json['category'] as String,
        date: DateTime.parse(json['date'] as String),
        notes: json['notes'] as String? ?? '',
      );
}

class LostFoundItem {
  const LostFoundItem({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    required this.date,
    this.description = '',
    this.location = '',
    this.category = 'Other',
  });

  final String id;
  final String title;
  final String type;
  final String status;
  final DateTime date;
  final String description;
  final String location;
  final String category;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'status': status,
        'date': date.toIso8601String(),
        'description': description,
        'location': location,
        'category': category,
      };

  factory LostFoundItem.fromJson(Map<String, dynamic> json) => LostFoundItem(
        id: json['id'] as String,
        title: json['title'] as String,
        type: json['type'] as String,
        status: json['status'] as String,
        date: DateTime.parse(json['date'] as String),
        description: json['description'] as String? ?? '',
        location: json['location'] as String? ?? '',
        category: json['category'] as String? ?? 'Other',
      );
}

class UserProfile {
  const UserProfile({this.displayName = '', this.email = '', this.gender = ''});

  final String displayName;
  final String email;
  final String gender;

  Map<String, Object?> toJson() => {
        'displayName': displayName,
        'email': email,
        if (gender.isNotEmpty) 'gender': gender,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        displayName: json['displayName'] as String? ?? '',
        gender: (json['gender'] as String? ?? '').trim().toLowerCase(),
        email: json['email'] as String? ?? '',
      );
}

class AppSnapshot {
  const AppSnapshot({
    this.tasks = const [],
    this.clothing = const [],
    this.outfits = const [],
    this.budgetEntries = const [],
    this.lostFoundItems = const [],
    this.profile,
    this.events = const [],
    this.trips = const [],
    this.notifications = const [],
    this.budgetSettings = const BudgetSettings(),
    this.notificationSettings = const NotificationSettings(),
  });

  final List<LifeTask> tasks;
  final List<ClothingItem> clothing;
  final List<Outfit> outfits;
  final List<BudgetEntry> budgetEntries;
  final List<LostFoundItem> lostFoundItems;
  final UserProfile? profile;
  final List<LifeEvent> events;
  final List<TravelTrip> trips;
  final List<LifeNotification> notifications;
  final BudgetSettings budgetSettings;
  final NotificationSettings notificationSettings;

  Map<String, Object?> toJson() => {
        'schemaVersion': 2,
        'tasks': tasks.map((item) => item.toJson()).toList(),
        'clothing': clothing.map((item) => item.toJson()).toList(),
        'outfits': outfits.map((item) => item.toJson()).toList(),
        'budgetEntries': budgetEntries.map((item) => item.toJson()).toList(),
        'lostFoundItems': lostFoundItems.map((item) => item.toJson()).toList(),
        'profile': profile?.toJson(),
        'events': events.map((item) => item.toJson()).toList(),
        'trips': trips.map((item) => item.toJson()).toList(),
        'notifications': notifications.map((item) => item.toJson()).toList(),
        'budgetSettings': budgetSettings.toJson(),
        'notificationSettings': notificationSettings.toJson(),
      };

  factory AppSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['schemaVersion'] as int? ?? 1;
    if (version != 1 && version != 2) {
      throw FormatException('Unsupported local data version: $version');
    }

    List<T> decodeList<T>(
      String key,
      T Function(Map<String, dynamic>) decode,
    ) {
      final values = json[key] as List<dynamic>? ?? const [];
      return values
          .map((value) => decode(value as Map<String, dynamic>))
          .toList(growable: false);
    }

    return AppSnapshot(
      tasks: decodeList('tasks', LifeTask.fromJson),
      clothing: decodeList('clothing', ClothingItem.fromJson),
      outfits: decodeList('outfits', Outfit.fromJson),
      budgetEntries: decodeList('budgetEntries', BudgetEntry.fromJson),
      lostFoundItems: decodeList('lostFoundItems', LostFoundItem.fromJson),
      profile: json['profile'] == null
          ? null
          : UserProfile.fromJson(json['profile'] as Map<String, dynamic>),
      events: decodeList('events', LifeEvent.fromJson),
      trips: decodeList('trips', TravelTrip.fromJson),
      notifications: decodeList('notifications', LifeNotification.fromJson),
      budgetSettings: json['budgetSettings'] == null
          ? const BudgetSettings()
          : BudgetSettings.fromJson(
              json['budgetSettings'] as Map<String, dynamic>,
            ),
      notificationSettings: json['notificationSettings'] == null
          ? const NotificationSettings()
          : NotificationSettings.fromJson(
              json['notificationSettings'] as Map<String, dynamic>,
            ),
    );
  }
}

class LifeEvent {
  const LifeEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    this.endsAt,
    this.description = '',
    this.location = '',
    this.category = 'Personal',
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String description;
  final String location;
  final String category;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'startsAt': startsAt.toIso8601String(),
        'endsAt': endsAt?.toIso8601String(),
        'description': description,
        'location': location,
        'category': category,
      };

  factory LifeEvent.fromJson(Map<String, dynamic> json) => LifeEvent(
        id: json['id'] as String,
        title: json['title'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        endsAt: json['endsAt'] == null
            ? null
            : DateTime.parse(json['endsAt'] as String),
        description: json['description'] as String? ?? '',
        location: json['location'] as String? ?? '',
        category: json['category'] as String? ?? 'Personal',
      );
}

class TravelLocation {
  const TravelLocation({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;

  Map<String, Object?> toJson() => {
        'label': label,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory TravelLocation.fromJson(Map<String, dynamic> json) => TravelLocation(
        label: json['label'] as String? ?? '',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      );
}

class TravelTrip {
  const TravelTrip({
    required this.id,
    required this.start,
    required this.destination,
    required this.startedAt,
    this.endedAt,
    this.status = 'Planned',
    this.distanceMeters,
    this.estimatedDurationSeconds,
  });

  final String id;
  final TravelLocation start;
  final TravelLocation destination;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String status;
  final double? distanceMeters;
  final int? estimatedDurationSeconds;

  Map<String, Object?> toJson() => {
        'id': id,
        'start': start.toJson(),
        'destination': destination.toJson(),
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'status': status,
        'distanceMeters': distanceMeters,
        'estimatedDurationSeconds': estimatedDurationSeconds,
      };

  factory TravelTrip.fromJson(Map<String, dynamic> json) => TravelTrip(
        id: json['id'] as String,
        start: TravelLocation.fromJson(
          json['start'] as Map<String, dynamic>,
        ),
        destination: TravelLocation.fromJson(
          json['destination'] as Map<String, dynamic>,
        ),
        startedAt: DateTime.parse(json['startedAt'] as String),
        endedAt: json['endedAt'] == null
            ? null
            : DateTime.parse(json['endedAt'] as String),
        status: json['status'] as String? ?? 'Planned',
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
        estimatedDurationSeconds: json['estimatedDurationSeconds'] as int?,
      );
}

class LifeNotification {
  const LifeNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.type = 'Reminder',
    this.isRead = false,
    this.action = '',
    this.dismissed = false,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final String type;
  final bool isRead, dismissed;
  final String action;
  LifeNotification copyWith({bool? read, bool? hidden}) => LifeNotification(
      id: id,
      title: title,
      message: message,
      createdAt: createdAt,
      type: type,
      isRead: read ?? isRead,
      action: action,
      dismissed: hidden ?? dismissed);

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'type': type,
        'isRead': isRead,
        'action': action,
        'dismissed': dismissed,
      };

  factory LifeNotification.fromJson(Map<String, dynamic> json) =>
      LifeNotification(
        id: json['id'] as String,
        title: json['title'] as String,
        message: json['message'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        type: json['type'] as String? ?? 'Reminder',
        action: json['action'] ?? '',
        dismissed: json['dismissed'] ?? false,
        isRead: json['isRead'] as bool? ?? false,
      );
}

class BudgetSettings {
  const BudgetSettings({
    this.monthlyBudget = 0,
  });

  final double monthlyBudget;

  Map<String, Object?> toJson() => {
        'monthlyBudget': monthlyBudget,
      };

  factory BudgetSettings.fromJson(Map<String, dynamic> json) => BudgetSettings(
        monthlyBudget: (json['monthlyBudget'] as num? ?? 0).toDouble(),
      );
}

class NotificationSettings {
  const NotificationSettings(
      {this.enabled = false,
      this.tasks = true,
      this.summary = true,
      this.planned = true,
      this.wardrobe = false,
      this.weather = false,
      this.travel = false,
      this.productivity = false,
      this.ai = false,
      this.quietStart = 22,
      this.quietEnd = 7,
      this.interval = 24,
      this.preferences = ''});
  final bool enabled,
      tasks,
      summary,
      planned,
      wardrobe,
      weather,
      travel,
      productivity,
      ai;
  final int quietStart, quietEnd, interval;
  final String preferences;
  bool get smart => wardrobe || weather || travel || productivity;
  bool quiet(DateTime at) => quietStart < quietEnd
      ? at.hour >= quietStart && at.hour < quietEnd
      : quietStart != quietEnd && (at.hour >= quietStart || at.hour < quietEnd);
  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'tasks': tasks,
        'summary': summary,
        'planned': planned,
        'wardrobe': wardrobe,
        'weather': weather,
        'travel': travel,
        'productivity': productivity,
        'ai': ai,
        'quietStart': quietStart,
        'quietEnd': quietEnd,
        'interval': interval,
        'preferences': preferences,
        'offset': DateTime.now().timeZoneOffset.inMinutes
      };
  NotificationSettings withChanges(Map<String, dynamic> changes) =>
      NotificationSettings.fromJson({...toJson(), ...changes});
  factory NotificationSettings.fromJson(Map<String, dynamic> j) =>
      NotificationSettings(
          enabled: j['enabled'] == true,
          tasks: j['tasks'] != false,
          summary: j['summary'] != false,
          planned: j['planned'] != false,
          wardrobe: j['wardrobe'] == true,
          weather: j['weather'] == true,
          travel: j['travel'] == true,
          productivity: j['productivity'] == true,
          ai: j['ai'] == true,
          quietStart: j['quietStart'] ?? 22,
          quietEnd: j['quietEnd'] ?? 7,
          interval: j['interval'] ?? 24,
          preferences: j['preferences'] ?? '');
}
