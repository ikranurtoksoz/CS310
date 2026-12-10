enum DiningLocation { yemekhane, kucukev, piazza }

extension DiningLocationLabel on DiningLocation {
  String get label => switch (this) {
        DiningLocation.yemekhane => 'Yemekhane',
        DiningLocation.kucukev => 'Küçükev',
        DiningLocation.piazza => 'Piazza',
      };
}

class Meal {
  const Meal({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    this.priceTl,
    this.kcal,
    this.slot,
    this.description,
    this.servedToday = true,
    this.weekdays,
    this.imageUrl,
  });

  /// Builds a meal from a Firestore-style map.
  ///
  /// [id] overrides the map's `id` field (e.g. the Firestore document id).
  /// `location` is stored as the [DiningLocation] enum name.
  factory Meal.fromMap(Map<String, dynamic> map, {String? id}) {
    final locationName = map['location'] as String?;
    final location = DiningLocation.values.firstWhere(
      (l) => l.name == locationName,
      orElse: () => throw FormatException('Unknown location: $locationName'),
    );
    final rawWeekdays = map['weekdays'] as List<dynamic>?;
    return Meal(
      id: id ?? map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      location: location,
      priceTl: (map['priceTl'] as num?)?.toDouble(),
      kcal: (map['kcal'] as num?)?.toInt(),
      slot: map['slot'] as String?,
      description: map['description'] as String?,
      servedToday: map['servedToday'] as bool? ?? true,
      weekdays: rawWeekdays?.map((d) => (d as num).toInt()).toList(),
      imageUrl: map['imageUrl'] as String?,
    );
  }

  final String id;
  final String name;
  final String category;
  final DiningLocation location;
  final double? priceTl;
  final int? kcal;
  final String? slot;
  final String? description;
  final bool servedToday;

  /// ISO weekdays (1 = Monday … 7 = Sunday). Null means served every day.
  final List<int>? weekdays;
  final String? imageUrl;

  bool servedOn(DateTime d) => weekdays == null || weekdays!.contains(d.weekday);

  /// Serialises the meal for Firestore. The id is not included because it
  /// is used as the document id. A null [weekdays] ("every day") is written
  /// as all seven days so that `arrayContains` queries still match.
  Map<String, dynamic> toMap() => {
        'name': name,
        'category': category,
        'location': location.name,
        'priceTl': priceTl,
        'kcal': kcal,
        'slot': slot,
        'description': description,
        'servedToday': servedToday,
        'weekdays': weekdays ?? const [1, 2, 3, 4, 5, 6, 7],
        'imageUrl': imageUrl,
      };
}
