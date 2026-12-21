import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/capture_item.dart';
import '../services/history_repository.dart';

/// Single source of truth for saved captures; screens just listen to it.
class HistoryStore extends ChangeNotifier {
  HistoryStore(this._repo);

  final HistoryRepository _repo;

  List<CaptureItem> _items = [];
  bool _loaded = false;

  List<CaptureItem> get items => List.unmodifiable(_items);
  bool get loaded => _loaded;
  int get totalWords => _items.fold(0, (sum, i) => sum + i.wordCount);

  Future<void> load() async {
    _items = await _repo.getAll();
    _loaded = true;
    notifyListeners();
  }

  /// Saves (or updates) an item, writing [imageBytes] if provided.
  Future<CaptureItem> save(CaptureItem item, {Uint8List? imageBytes, int limit = 0}) async {
    final stored = await _repo.save(item, imageBytes: imageBytes);
    final idx = _items.indexWhere((e) => e.id == stored.id);
    if (idx >= 0) {
      _items[idx] = stored;
    } else {
      _items.insert(0, stored);
    }
    _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    if (limit > 0) unawaited(_trim(limit));
    return stored;
  }

  Future<void> _trim(int limit) async {
    await _repo.trim(limit);
    _items = await _repo.getAll();
    notifyListeners();
  }

  Future<void> toggleFavorite(CaptureItem item) async {
    final idx = _items.indexWhere((e) => e.id == item.id);
    if (idx < 0) return;
    final next = !_items[idx].favorite;
    _items[idx] = _items[idx].copyWith(favorite: next);
    notifyListeners();
    await _repo.setFavorite(item.id, next);
  }

  /// Removes from the list right away and returns a handle that can undo it.
  /// The file/row is only really deleted after [grace] unless undone.
  PendingDelete deleteWithUndo(CaptureItem item,
      {Duration grace = const Duration(seconds: 6)}) {
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      _items.removeAt(index);
      notifyListeners();
    }
    final pending = PendingDelete._(this, item, index < 0 ? 0 : index, grace);
    return pending;
  }

  void _restore(CaptureItem item, int index) {
    _items.insert(index.clamp(0, _items.length), item);
    notifyListeners();
  }

  Future<void> deleteNow(CaptureItem item) async {
    _items.removeWhere((e) => e.id == item.id);
    notifyListeners();
    await _repo.delete(item);
  }

  Future<void> clearAll() async {
    _items = [];
    notifyListeners();
    await _repo.clearAll();
  }
}

class PendingDelete {
  PendingDelete._(this._store, this.item, this._index, Duration grace) {
    _timer = Timer(grace, _commit);
  }

  final HistoryStore _store;
  final CaptureItem item;
  final int _index;
  late final Timer _timer;
  bool _done = false;

  Future<void> _commit() async {
    if (_done) return;
    _done = true;
    await _store._repo.delete(item);
  }

  /// Puts the item back where it was.
  void undo() {
    if (_done) return;
    _done = true;
    _timer.cancel();
    _store._restore(item, _index);
  }

  /// Commit immediately (e.g. when the snackbar is dismissed).
  void commitNow() {
    _timer.cancel();
    _commit();
  }
}
