import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/models/guide.dart';
import 'package:reelbeli/services/gemini.dart';

import 'fake_library.dart';

void main() {
  test('Six calendar months clamp February and seven days cross a year', () {
    expect(
      expiresAt(DateTime.utc(2027, 8, 31), changing: false),
      DateTime.utc(2028, 2, 29),
    );
    expect(
      expiresAt(DateTime.utc(2026, 12, 22), changing: false),
      DateTime.utc(2027, 6, 22),
    );
    expect(
      expiresAt(DateTime.utc(2026, 12, 28), changing: true),
      DateTime.utc(2027, 1, 4),
    );
  });
  test(
    'Malformed replies fail and uncertain searches remain uncached',
    () async {
      expect(() => Lookup.parse('{"matches":[{}]}'), throwsFormatException);
      final db = FakeLibrary();
      await searchTitle(
        db,
        'duplicate',
        (q) async => Lookup.parse('{"matches":[],"options":["A","B"]}'),
      );
      expect(db.cacheRows, isEmpty);
    },
  );
  test(
    'Repeat query skips remote request and refresh bypasses cache',
    () async {
      final data =
          <String, dynamic>{
            for (final k in facts) k: 'text',
            for (final k in sections.keys) k: <String>[],
          }..addAll({
            'type': 'Movie',
            'year': '2014',
            'title': 'Example',
            'status': 'released',
          });
      final sample = Guide.parse(data);
      var calls = 0;
      Future<Lookup> remote(String query) async {
        calls++;
        return Lookup(sample);
      }

      final db = FakeLibrary();
      await searchTitle(db, 'Example 2014', remote);
      final hit = await searchTitle(db, '  EXAMPLE    2014 ', remote);
      expect(hit.savedAt, isNotNull);
      expect(calls, 1);
      await searchTitle(db, 'Example 2014', remote, refresh: true);
      expect(calls, 2);
      await db.clearCache();
      await searchTitle(db, 'Example 2014', remote);
      expect(calls, 3);
    },
  );
}
