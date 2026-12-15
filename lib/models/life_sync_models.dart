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
  });

  final String id;
  final String name;
  final String category;
  final String colorName;
  final int colorValue;
  final String season;
  final String notes;
  final String referenceImageBase64;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'colorName': colorName,
        'colorValue': colorValue,
        'season': season,
        'notes': notes,
        'referenceImageBase64': referenceImageBase64,
      };

  factory ClothingItem.fromJson(Map<String, dynamic> json) => ClothingItem(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        colorName: json['colorName'] as String? ?? 'Blue',
        colorValue: json['colorValue'] as int? ?? 0xFF1976D2,
        season: json['season'] as String? ?? 'All Season',
        notes: json['notes'] as String? ?? '',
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
  });

  final String id;
  final String title;
  final double amount;
  final String type;
  final String category;
  final DateTime date;
  final String notes;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'type': type,
        'category': category,
        'date': date.toIso8601String(),
        'notes': notes,
      };

  factory BudgetEntry.fromJson(Map<String, dynamic> json) => BudgetEntry(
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
  const UserProfile({this.displayName = '', this.email = ''});

  final String displayName;
  final String email;

  Map<String, Object?> toJson() => {
        'displayName': displayName,
        'email': email,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        displayName: json['displayName'] as String? ?? '',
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
  });

  final List<LifeTask> tasks;
  final List<ClothingItem> clothing;
  final List<Outfit> outfits;
  final List<BudgetEntry> budgetEntries;
  final List<LostFoundItem> lostFoundItems;
  final UserProfile? profile;

  Map<String, Object?> toJson() => {
        'schemaVersion': 1,
        'tasks': tasks.map((item) => item.toJson()).toList(),
        'clothing': clothing.map((item) => item.toJson()).toList(),
        'outfits': outfits.map((item) => item.toJson()).toList(),
        'budgetEntries': budgetEntries.map((item) => item.toJson()).toList(),
        'lostFoundItems': lostFoundItems.map((item) => item.toJson()).toList(),
        'profile': profile?.toJson(),
      };

  factory AppSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['schemaVersion'] as int? ?? 1;
    if (version != 1) {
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
    );
  }
}
