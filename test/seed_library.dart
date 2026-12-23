import 'package:reelbeli/models/guide.dart';

import 'fake_library.dart';

Map<String, dynamic> sampleData(String title) => <String, dynamic>{
  for (final key in facts) key: 'Example',
  for (final key in sections.keys) key: <String>[],
  'title': title,
  'year': '2021',
  'type': 'Movie',
  'status': 'released',
};

FakeLibrary seededLibrary() {
  final db = FakeLibrary();
  for (final name in ['First film', 'Another film']) {
    db.cacheRows[normalize(name)] = Lookup(
      Guide.parse(sampleData(name)),
      savedAt: DateTime.utc(2026),
    );
  }
  return db;
}
