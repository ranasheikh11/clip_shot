import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:snap_ocr/models/capture_item.dart';
import 'package:snap_ocr/state/history_store.dart';

import 'fakes.dart';

CaptureItem item(String id, int minutesAgo, {String text = 'hello world', bool fav = false}) =>
    CaptureItem(
      id: id,
      imagePath: '',
      extractedText: text,
      createdAt: DateTime(2026, 12, 21, 12).subtract(Duration(minutes: minutesAgo)),
      favorite: fav,
    );

void main() {
  test('save keeps newest first and counts words', () async {
    final store = HistoryStore(FakeHistoryRepository());
    await store.load();
    await store.save(item('old', 30));
    await store.save(item('new', 1, text: 'one two three'));
    expect(store.items.map((i) => i.id), ['new', 'old']);
    expect(store.totalWords, 5);
  });

  test('saving the same id updates instead of duplicating', () async {
    final store = HistoryStore(FakeHistoryRepository());
    await store.save(item('a', 5));
    await store.save(item('a', 5, text: 'edited'));
    expect(store.items.length, 1);
    expect(store.items.single.extractedText, 'edited');
  });

  test('delete can be undone within the grace period', () async {
    final repo = FakeHistoryRepository();
    final store = HistoryStore(repo);
    await store.save(item('a', 1));
    await store.save(item('b', 2));

    final pending = store.deleteWithUndo(store.items.first, grace: const Duration(hours: 1));
    expect(store.items.map((i) => i.id), ['b']);
    pending.undo();
    expect(store.items.map((i) => i.id), ['a', 'b']);
    expect(repo.deleted, isEmpty);
  });

  test('commitNow really deletes', () async {
    final repo = FakeHistoryRepository();
    final store = HistoryStore(repo);
    await store.save(item('a', 1));
    store.deleteWithUndo(store.items.single).commitNow();
    await Future<void>.delayed(Duration.zero);
    expect(repo.deleted, ['a']);
  });

  test('trim keeps favourites and the newest N', () async {
    final repo = FakeHistoryRepository();
    final store = HistoryStore(repo);
    await store.save(item('fav-old', 100, fav: true));
    for (var i = 0; i < 5; i++) {
      await store.save(item('n$i', i));
    }
    await store.save(item('latest', 0), limit: 2);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final ids = store.items.map((i) => i.id).toSet();
    expect(ids.contains('fav-old'), isTrue);
    expect(ids.length, 3); // 2 newest + the favourite
  });

  test('image bytes are carried through save', () async {
    final store = HistoryStore(FakeHistoryRepository());
    final stored = await store.save(item('a', 1), imageBytes: Uint8List.fromList([1, 2, 3]));
    expect(stored.imageBytes, isNotNull);
    expect(stored.imagePath, '/fake/a.png');
  });

  test('CaptureItem map round-trip, including favourite', () {
    final original = item('x', 3, fav: true);
    final copy = CaptureItem.fromMap(original.toMap());
    expect(copy.favorite, isTrue);
    expect(copy.createdAt, original.createdAt);
    // Rows written by v1.0 had no favourite column.
    final legacy = Map<String, dynamic>.from(original.toMap())..remove('favorite');
    expect(CaptureItem.fromMap(legacy).favorite, isFalse);
  });
}
