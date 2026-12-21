import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show FileImage;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common/sqflite.dart';

import '../models/capture_item.dart';

/// Where captures live. Desktop = SQLite + PNG files; web = memory + prefs.
abstract class HistoryRepository {
  Future<List<CaptureItem>> getAll();

  /// Insert or replace. If [imageBytes] is given the picture is (re)written.
  /// Returns the stored item (with its final [CaptureItem.imagePath]).
  Future<CaptureItem> save(CaptureItem item, {Uint8List? imageBytes});

  Future<void> setFavorite(String id, bool value);
  Future<void> delete(CaptureItem item);
  Future<void> clearAll();

  /// Keeps the newest [limit] non-favourite items (0 = unlimited).
  Future<void> trim(int limit);

  static HistoryRepository create() =>
      kIsWeb ? WebHistoryRepository() : SqliteHistoryRepository();
}

// ─── Desktop: SQLite + files ──────────────────────────────────────────────────

class SqliteHistoryRepository implements HistoryRepository {
  Database? _db;
  Directory? _imageDir;

  Future<Database> get _database async => _db ??= await _open();

  Future<Directory> get _images async {
    if (_imageDir != null) return _imageDir!;
    final base = await getApplicationSupportDirectory();
    return _imageDir = await Directory(p.join(base.path, 'captures')).create(recursive: true);
  }

  Future<Database> _open() async {
    final base = await getApplicationSupportDirectory();
    // Same file name as v1.0 so existing history carries over.
    final path = p.join(base.path, 'snap_ocr_history.db');
    return databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE history (
              id TEXT PRIMARY KEY,
              imagePath TEXT NOT NULL,
              extractedText TEXT NOT NULL,
              createdAt INTEGER NOT NULL,
              favorite INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('CREATE INDEX idx_history_created ON history(createdAt DESC)');
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await db.execute(
                'ALTER TABLE history ADD COLUMN favorite INTEGER NOT NULL DEFAULT 0');
            await db.execute(
                'CREATE INDEX IF NOT EXISTS idx_history_created ON history(createdAt DESC)');
          }
        },
      ),
    );
  }

  @override
  Future<List<CaptureItem>> getAll() async {
    try {
      final db = await _database;
      final rows = await db.query('history', orderBy: 'createdAt DESC');
      return rows.map(CaptureItem.fromMap).toList();
    } catch (e) {
      debugPrint('History.getAll failed: $e');
      return [];
    }
  }

  @override
  Future<CaptureItem> save(CaptureItem item, {Uint8List? imageBytes}) async {
    var stored = item;
    try {
      if (imageBytes != null) {
        final dir = await _images;
        final path = item.imagePath.isNotEmpty && File(item.imagePath).existsSync()
            ? item.imagePath
            : p.join(dir.path, 'clipshot_${item.id}.png');
        await File(path).writeAsBytes(imageBytes, flush: true);
        stored = item.copyWith(imagePath: path);
        // Make sure Flutter doesn't keep showing the old picture.
        await FileImage(File(path)).evict();
      }
      final db = await _database;
      await db.insert('history', stored.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('History.save failed: $e');
    }
    return stored;
  }

  @override
  Future<void> setFavorite(String id, bool value) async {
    try {
      final db = await _database;
      await db.update('history', {'favorite': value ? 1 : 0},
          where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('History.setFavorite failed: $e');
    }
  }

  Future<void> _deleteFile(String path) async {
    if (path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  @override
  Future<void> delete(CaptureItem item) async {
    try {
      final db = await _database;
      await db.delete('history', where: 'id = ?', whereArgs: [item.id]);
      await _deleteFile(item.imagePath);
    } catch (e) {
      debugPrint('History.delete failed: $e');
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      final all = await getAll();
      final db = await _database;
      await db.delete('history');
      for (final i in all) {
        await _deleteFile(i.imagePath);
      }
    } catch (e) {
      debugPrint('History.clearAll failed: $e');
    }
  }

  @override
  Future<void> trim(int limit) async {
    if (limit <= 0) return;
    try {
      final all = await getAll();
      final removable = all.where((i) => !i.favorite).toList();
      if (removable.length <= limit) return;
      for (final i in removable.skip(limit)) {
        await delete(i);
      }
    } catch (e) {
      debugPrint('History.trim failed: $e');
    }
  }
}

// ─── Web: memory + shared_preferences (text only) ─────────────────────────────

class WebHistoryRepository implements HistoryRepository {
  static const _key = 'clipshot.history.v1';
  final Map<String, Uint8List> _images = {};
  List<CaptureItem>? _items;

  Future<List<CaptureItem>> _load() async {
    if (_items != null) return _items!;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final items = <CaptureItem>[];
    if (raw != null) {
      try {
        for (final m in (jsonDecode(raw) as List)) {
          items.add(CaptureItem.fromMap(Map<String, dynamic>.from(m as Map)));
        }
      } catch (e) {
        debugPrint('Web history parse failed: $e');
      }
    }
    return _items = items;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final list = (_items ?? []).map((e) => e.toMap()).toList();
    await prefs.setString(_key, jsonEncode(list));
  }

  CaptureItem _withImage(CaptureItem i) =>
      _images.containsKey(i.id) ? i.copyWith(imageBytes: _images[i.id]) : i;

  @override
  Future<List<CaptureItem>> getAll() async {
    final items = await _load();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items.map(_withImage).toList();
  }

  @override
  Future<CaptureItem> save(CaptureItem item, {Uint8List? imageBytes}) async {
    final items = await _load();
    if (imageBytes != null) _images[item.id] = imageBytes;
    final stored = _withImage(item);
    final idx = items.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      items[idx] = stored;
    } else {
      items.add(stored);
    }
    await _persist();
    return stored;
  }

  @override
  Future<void> setFavorite(String id, bool value) async {
    final items = await _load();
    final idx = items.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      items[idx] = items[idx].copyWith(favorite: value);
      await _persist();
    }
  }

  @override
  Future<void> delete(CaptureItem item) async {
    final items = await _load();
    items.removeWhere((e) => e.id == item.id);
    _images.remove(item.id);
    await _persist();
  }

  @override
  Future<void> clearAll() async {
    final items = await _load();
    items.clear();
    _images.clear();
    await _persist();
  }

  @override
  Future<void> trim(int limit) async {
    if (limit <= 0) return;
    final items = await _load();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final removable = items.where((i) => !i.favorite).toList();
    for (final i in removable.skip(limit)) {
      items.removeWhere((e) => e.id == i.id);
      _images.remove(i.id);
    }
    await _persist();
  }
}
