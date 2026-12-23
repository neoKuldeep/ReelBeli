import 'package:reelbeli/database/library.dart';
import 'package:reelbeli/models/title_entry.dart';
import 'package:reelbeli/models/guide.dart';

class FakeLibrary implements Library {
  @override
  Future<List<TitleEntry>> recent() async => cacheRows.values
      .map((v) => v.guide)
      .whereType<Guide>()
      .map(TitleEntry.fromGuide)
      .toSet()
      .toList();
  final Shelf rows = {};
  final cacheRows = <String, Lookup>{};
  @override
  Future<Shelf> load() async => Map.of(rows);
  @override
  Future<void> put(TitleEntry item, String? state) async {
    rows.remove(item);
    if (state != null) rows[item] = state;
  }

  @override
  Future<Lookup?> cached(String query, {bool stale = false}) async =>
      cacheRows[normalize(query)];
  @override
  Future<void> cache(String query, Guide guide) async {
    cacheRows[normalize(query)] = Lookup(guide, savedAt: DateTime.utc(2026));
  }

  @override
  Future<void> clearCache() async => cacheRows.clear();
}
