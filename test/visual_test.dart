import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelbeli/models/guide.dart';
import 'package:reelbeli/models/title_entry.dart';
import 'package:reelbeli/services/catalog.dart';
import 'package:reelbeli/services/tmdb.dart';
import 'package:reelbeli/widgets/result_card.dart';

import 'seed_library.dart';

void main() {
  const a = Hit(1, false, 'Orbit: Dawn', '2018', [878], 8.5);
  const b = Hit(2, false, 'Orbit: Night', '2020', [878], 8.4);
  const c = Hit(3, false, 'Sky', '2019', [878], 7.5);
  test('Poster paths are restricted to image filenames', () {
    expect(Tmdb.safeImage('/a-1.jpg'), isTrue);
    for (final path in ['', '/../file.jpg', '/a.png?x', '/host/a.jpg']) {
      expect(Tmdb.safeImage(path), isFalse);
    }
  });
  test('Series search keeps artwork and score', () {
    final hit = Hit.parse({
      'media_type': 'tv',
      'id': 4,
      'name': 'Island',
      'first_air_date': '2022-01-01',
      'poster_path': '/p.jpg',
      'vote_average': 8.2,
    })!;
    expect(hit.poster, '/p.jpg');
    expect(hit.score, 8.2);
    expect(hit.tv, isTrue);
  });
  test('A different title gets room between related films', () {
    final picks = rankPicks([a, b, c, a], [], 'Other worlds');
    expect(picks.map((p) => p.hit.id), [1, 3, 2]);
  });
  test('Shared genre reasons rotate watched examples before falling back to genres', () {
    final watched = [
      for (final name in ['One', 'Two'])
        TitleEntry.fromGuide(
          Guide.parse(sampleData(name)..['genre'] = 'Sci-Fi'),
        ),
    ];
    final picks = rankPicks([a, b, c], watched, 'Other worlds');
    expect(picks.map((p) => p.why), [
      'Science Fiction like Two',
      'Science Fiction like One',
      'Science Fiction',
    ]);
  });
  testWidgets('Missing artwork still gives a tappable, rated result', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResultCard(
            a,
            onTap: () {
              tapped = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('★ 8.5/10'), findsOneWidget);
    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    await tester.tap(find.text(a.label));
    expect(tapped, isTrue);
  });
}
