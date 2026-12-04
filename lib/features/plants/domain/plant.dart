DateTime day(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

class Plant {
  const Plant({
    required this.id,
    required this.name,
    required this.species,
    required this.interval,
    required this.created,
    this.rules = '',
    this.photo,
  });
  final String id, name, species, rules;
  final int interval;
  final DateTime created;
  // asset path or a filename inside the account's photos directory.
  final String? photo;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'species': species,
    'interval': interval,
    'created': created.toIso8601String(),
    'rules': rules,
    'photo': photo,
  };
  factory Plant.fromJson(Map<String, dynamic> j) => Plant(
    id: j['id'] as String,
    name: j['name'] as String,
    species: j['species'] as String,
    interval: j['interval'] as int,
    created: DateTime.parse(j['created'] as String),
    rules: j['rules'] as String,
    photo: j['photo'] as String?,
  );
}

class CareLog {
  const CareLog({
    required this.id,
    required this.plantId,
    required this.date,
    required this.completed,
  });
  final String id, plantId;
  final DateTime date;
  final bool completed;
  Map<String, dynamic> toJson() => {
    'id': id,
    'plantId': plantId,
    'date': date.toIso8601String(),
    'completed': completed,
  };
  factory CareLog.fromJson(Map<String, dynamic> j) => CareLog(
    id: j['id'] as String,
    plantId: j['plantId'] as String,
    date: DateTime.parse(j['date'] as String),
    completed: j['completed'] as bool,
  );
}

class PlantData {
  const PlantData({
    this.plants = const [],
    this.logs = const [],
    this.revision = 0,
    this.fromCache = false,
  });
  final int revision;
  final bool fromCache;
  final List<Plant> plants;
  final List<CareLog> logs;
  Map<String, dynamic> toJson() => {
    'version': 1,
    'plants': plants.map((p) => p.toJson()).toList(),
    'logs': logs.map((l) => l.toJson()).toList(),
  };
  factory PlantData.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1) {
      throw const FormatException('Unsupported data version');
    }
    return PlantData(
      plants: (j['plants'] as List)
          .map((p) => Plant.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(),
      logs: (j['logs'] as List)
          .map((l) => CareLog.fromJson(Map<String, dynamic>.from(l as Map)))
          .toList(),
    );
  }
}
