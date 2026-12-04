import 'dart:async';

import 'package:flutter/foundation.dart';

import 'plants_model.dart';

/// Owns asynchronous form operations and their user-visible state.
class PlantFormModel extends ChangeNotifier {
  PlantFormModel(this.plants, {this.plantId, this.photo})
    : _creationId = plantId == null ? plants.newId() : null;

  final PlantsModel plants;
  final String? plantId;
  final String? _creationId;
  String? photo;
  bool busy = false;
  String? error;
  bool _disposed = false;
  final _draftPhotos = <String>{};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void selectPhoto(String? value) {
    if (busy || _disposed) return;
    _discardDraft(photo);
    photo = value;
    error = null;
    _notify();
  }

  Future<bool> _run(
    Future<bool> Function() action,
    String failureMessage,
  ) async {
    if (busy || _disposed) return false;
    busy = true;
    error = null;
    _notify();
    try {
      final success = await action();
      if (!success) error = failureMessage;
      return success;
    } catch (_) {
      error = failureMessage;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> save({
    required String name,
    required String species,
    required int interval,
    required String rules,
  }) async {
    final saved = await _run(
      () => plants.savePlantDetails(
        id: plantId,
        creationId: _creationId,
        name: name,
        species: species,
        interval: interval,
        rules: rules,
        photo: photo,
      ),
      'Unable to save your plant. Please retry.',
    );
    if (saved) _draftPhotos.remove(photo);
    return saved;
  }

  Future<bool> delete() => _run(
    () async => plantId != null && await plants.deletePlant(plantId!),
    'Unable to delete. Please retry.',
  );

  /// The screen supplies the platform gallery interaction.
  Future<bool> chooseGalleryPhoto(Future<String?> Function() pickPath) => _run(
    () async {
      final path = await pickPath();
      if (path == null || _disposed) return true;
      final imported = await plants.importPhoto(path);
      if (_disposed) {
        unawaited(_discard(imported));
      } else {
        _discardDraft(photo);
        _draftPhotos.add(imported);
        photo = imported;
      }
      return true;
    },
    'Choose a JPEG or PNG image up to 10 MB. Check photo access and try again.',
  );

  Future<void> _discard(String path) async {
    try {
      await plants.discardPhoto(path);
    } catch (_) {
      // A failed cleanup must not discard entered form data.
    }
  }

  void _discardDraft(String? path) {
    if (path != null && _draftPhotos.remove(path)) unawaited(_discard(path));
  }

  @override
  void dispose() {
    _disposed = true;
    for (final path in _draftPhotos) {
      unawaited(_discard(path));
    }
    _draftPhotos.clear();
    super.dispose();
  }
}
