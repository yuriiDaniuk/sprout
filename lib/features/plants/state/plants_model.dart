import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/firestore_plant_store.dart';
import '../domain/plant.dart';

class PlantsModel extends ChangeNotifier {
  PlantsModel(this.store, this.uid, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now {
    _day = day(this.clock());
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => refreshDay());
  }
  static const undoDuration = Duration(seconds: 15);
  final _undo = <String, _WateringUndo>{};
  bool canUndoWatering(String plantId) => _undo.containsKey(plantId);
  List<Plant> get taskPlants => plants
      .where((p) => duePlants.any((v) => v.id == p.id) || canUndoWatering(p.id))
      .toList();
  void _clearUndo(String plantId) {
    _undo.remove(plantId)?.timer.cancel();
  }

  void _clearAllUndo() {
    for (final value in _undo.values) {
      value.timer.cancel();
    }
    _undo.clear();
  }

  late DateTime _day;
  late final Timer _timer;
  void refreshDay() {
    final current = day(clock());
    if (current != _day) {
      _day = current;
      _notify();
    }
  }

  final FirestorePlantStore store;
  final String uid;
  final DateTime Function() clock;
  PlantData _data = const PlantData();
  StreamSubscription<PlantData>? _subscription;
  int _loadGeneration = 0;
  bool loading = true, busy = false, _disposed = false;
  String? error;
  bool get showingCachedCatalogue => _data.fromCache;
  int _sequence = 0;
  String newId() => '${clock().microsecondsSinceEpoch}-${_sequence++}';
  List<Plant> get plants => List.unmodifiable(_data.plants);
  List<CareLog> get logs => List.unmodifiable(_data.logs);
  Plant? plant(String id) => plants.where((p) => p.id == id).firstOrNull;
  List<CareLog> history(String id) =>
      logs.where((l) => l.plantId == id).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  DateTime nextWatering(Plant p) {
    final completed = history(p.id).where((l) => l.completed).toList();
    return completed.isEmpty
        ? day(p.created)
        : addDays(completed.first.date, p.interval);
  }

  bool wateredToday(Plant p) =>
      history(p.id).any((l) => l.completed && day(l.date) == day(clock()));
  bool due(Plant p) =>
      !nextWatering(p).isAfter(day(clock())) ||
      history(p.id)
          .any((l) => !l.completed && !day(l.date).isAfter(day(clock())));
  List<Plant> get duePlants =>
      plants.where((p) => due(p) && !wateredToday(p)).toList();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) await subscription.cancel();
    if (_disposed || generation != _loadGeneration) return;
    _clearAllUndo();
    loading = true;
    error = null;
    _notify();
    try {
      final data = await store.load(uid);
      if (!_disposed && generation == _loadGeneration) {
        _data = data;
        _subscription = store
            .watch(uid)
            .listen(
              (value) {
                if (_disposed || generation != _loadGeneration) return;
                if (value.revision < _data.revision) return;
                _data = value;
                error = null;
                _notify();
              },
              onError: (Object exception) {
                if (_disposed || generation != _loadGeneration) return;
                error = 'Unable to sync your plants. Please retry.';
                _notify();
              },
            );
      }
    } on CatalogueCacheMiss {
      if (_disposed || generation != _loadGeneration) return;
      error = 'Connect to the internet to load your catalogue for the first time.';
    } catch (exception) {
      if (_disposed || generation != _loadGeneration) return;
      if (kDebugMode) debugPrint('Plant catalogue loading failed: $exception');
      error = 'Unable to load your plants. Please retry.';
    } finally {
      if (!_disposed && generation == _loadGeneration) {
        loading = false;
        _notify();
      }
    }
  }

  Future<bool> _write(PlantData data, {VoidCallback? onSaved}) async {
    if (_disposed || loading || busy || error != null) return false;
    busy = true;
    _notify();
    try {
      final saved = await store.saveChanges(uid, _data, data);
      if (!_disposed) {
        if (saved.revision >= _data.revision) _data = saved;
        onSaved?.call();
      }
      return true;
    } on CatalogueConflict {
      try {
        final latest = await store.load(uid);
        if (!_disposed && latest.revision >= _data.revision) _data = latest;
      } catch (_) {
        error = 'Unable to sync your plants. Please retry.';
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> savePlantDetails({
    String? id,
    String? creationId,
    required String name,
    required String species,
    required int interval,
    required String rules,
    String? photo,
  }) {
    final targetId = id ?? creationId;
    final existing = targetId == null ? null : plant(targetId);
    if (id != null && existing == null) return Future.value(false);
    return savePlant(
      Plant(
        id: existing?.id ?? creationId ?? newId(),
        name: name.trim(),
        species: species.trim(),
        interval: interval,
        rules: rules.trim(),
        photo: photo,
        created: existing?.created ?? day(clock()),
      ),
    );
  }

  Future<String> importPhoto(String path) => store.importPhoto(uid, path);

  Future<void> discardPhoto(String path) async {
    await store.discardPhoto(uid, path);
  }

  Future<bool> savePlant(Plant p) {
    if (p.name.trim().isEmpty ||
        p.species.trim().isEmpty ||
        p.interval < 1 ||
        p.interval > 365) {
      return Future.value(false);
    }
    return _write(
      PlantData(plants: [...plants.where((v) => v.id != p.id), p], logs: logs),
    );
  }

  Future<bool> deletePlant(String id) => _write(
    PlantData(
      plants: plants.where((p) => p.id != id).toList(),
      logs: logs.where((l) => l.plantId != id).toList(),
    ),
    onSaved: () => _clearUndo(id),
  );
  Future<bool> saveLog(CareLog log) async {
    if (plant(log.plantId) == null ||
        (log.completed && day(log.date).isAfter(day(clock())))) {
      return false;
    }
    if (log.completed &&
        logs.any(
          (l) =>
              l.id != log.id &&
              l.plantId == log.plantId &&
              l.completed &&
              day(l.date) == day(log.date),
        )) {
      return false;
    }
    return _write(
      PlantData(
        plants: plants,
        logs: [...logs.where((l) => l.id != log.id), log],
      ),
      onSaved: () => _clearUndo(log.plantId),
    );
  }

  Future<bool> deleteLog(String id) {
    final log = logs.where((l) => l.id == id).firstOrNull;
    return _write(
      PlantData(plants: plants, logs: logs.where((l) => l.id != id).toList()),
      onSaved: () {
        if (log != null) _clearUndo(log.plantId);
      },
    );
  }

  Future<bool> undoWatering(String plantId) async {
    final undo = _undo[plantId];
    if (undo == null) return false;
    return _write(
      PlantData(
        plants: plants,
        logs: [...logs.where((l) => l.id != undo.logId), ...undo.planned],
      ),
      onSaved: () => _clearUndo(plantId),
    );
  }

  Future<bool> water(Plant p) async {
    if (plant(p.id) == null) return false;
    if (wateredToday(p)) return true;
    final today = day(clock());
    // Complete all due planned entries as one watering, avoiding stale overdue tasks.
    final remaining = logs
        .where(
          (l) =>
              !(l.plantId == p.id &&
                  !l.completed &&
                  !day(l.date).isAfter(today)),
        )
        .toList();
    final logId = newId();
    final planned = logs.where((l) => !remaining.contains(l)).toList();
    return _write(
      PlantData(
        plants: plants,
        logs: [
          ...remaining,
          CareLog(id: logId, plantId: p.id, date: today, completed: true),
        ],
      ),
      onSaved: () {
        _clearUndo(p.id);
        final timer = Timer(undoDuration, () {
          _undo.remove(p.id);
          _notify();
        });
        _undo[p.id] = _WateringUndo(logId, planned, timer);
      },
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGeneration++;
    _subscription?.cancel();
    _clearAllUndo();
    _timer.cancel();
    super.dispose();
  }
}

class _WateringUndo {
  const _WateringUndo(this.logId, this.planned, this.timer);
  final String logId;
  final List<CareLog> planned;
  final Timer timer;
}
