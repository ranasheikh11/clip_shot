import 'dart:typed_data';

import 'package:snap_ocr/models/capture_item.dart';
import 'package:snap_ocr/services/history_repository.dart';

/// In-memory repository so tests never touch SQLite or the disk.
class FakeHistoryRepository implements HistoryRepository {
  final Map<String, CaptureItem> items = {};
  final List<String> deleted = [];

  @override
  Future<List<CaptureItem>> getAll() async =>
      items.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<CaptureItem> save(CaptureItem item, {Uint8List? imageBytes}) async {
    final stored = imageBytes == null
        ? item
        : item.copyWith(imagePath: '/fake/${item.id}.png', imageBytes: imageBytes);
    items[item.id] = stored;
    return stored;
  }

  @override
  Future<void> setFavorite(String id, bool value) async {
    final i = items[id];
    if (i != null) items[id] = i.copyWith(favorite: value);
  }

  @override
  Future<void> delete(CaptureItem item) async {
    items.remove(item.id);
    deleted.add(item.id);
  }

  @override
  Future<void> clearAll() async => items.clear();

  @override
  Future<void> trim(int limit) async {
    if (limit <= 0) return;
    final removable = (await getAll()).where((i) => !i.favorite).skip(limit);
    for (final i in removable) {
      items.remove(i.id);
    }
  }
}
