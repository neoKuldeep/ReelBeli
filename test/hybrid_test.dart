import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reelbeli/main.dart';
import 'package:reelbeli/models/guide.dart';
import 'package:reelbeli/models/title_entry.dart';
import 'package:reelbeli/services/catalog.dart';
import 'package:reelbeli/services/gemini.dart';
import 'package:reelbeli/widgets/hybrid_guide.dart';

import 'fake_library.dart';
import 'seed_library.dart';

void main() {
  const film = Hit(5, false, 'Example', '2021', [28], 7.0);
  const details = <String, Object?>{
    'id': 5,
    'runtime': 100,
    'overview': 'A test film',
    'status': 'Released',
    'genres': [
      {'name': 'Action'},
    ],
    'credits': {
      'cast': [
        {'name': 'Actor'},
      ],
      'crew': [
        {'job': 'Director', 'name': 'Test Director'},
      ],
    },
  };
  test('TMDB collection is release evidence, not proof of sequels', () {
    final g = fromDetails(film, details, [
      {'id': 6, 'title': 'Later', 'release_date': '2023-01-01'},
      {'id': 5, 'title': 'Example', 'release_date': '2021-01-01'},
      {'id': 4, 'title': 'Earlier', 'release_date': '2020-02-01'},
    ]);
    expect(g.groups['release'], [
      'Earlier (2020)',
      'Example (2021)',
      'Later (2023)',
    ]);
    expect(g.groups['sequels'], isEmpty);
    expect(g.groups['prequels'], isEmpty);
    expect(g.groups['cast'], ['Actor']);
    expect(g.info['creator'], 'Test Director');
    final loaded = Guide.parse(jsonDecode(g.payload));
    expect(loaded.tmdbId, 5);
    expect(loaded.id, g.id);
  });
  test('Movie, TV and remakes stay distinct', () {
    final matches = parseHits({
      'results': [
        {
          'id': 5,
          'media_type': 'movie',
          'title': 'Example',
          'release_date': '2021-01-01',
        },
        {
          'id': 5,
          'media_type': 'tv',
          'name': 'Example',
          'first_air_date': '2021-01-01',
        },
        {'id': 4, 'media_type': 'person', 'name': 'Example'},
        {
          'id': 3,
          'media_type': 'movie',
          'title': 'Example',
          'release_date': '1990-01-01',
        },
      ],
    }, year: '2021');
    expect(matches.map((v) => v.key).toSet(), {'tmdb/movie/5', 'tmdb/tv/5'});
    final base = fromDetails(film, details, []);
    expect(
      matchesGuide(base, Guide.parse(sampleData('Example')..['year'] = '1990')),
      isFalse,
    );
    expect(
      matchesGuide(
        base,
        Guide.parse(sampleData('Example')..['type'] = 'Series'),
      ),
      isFalse,
    );
  });
  test(
    'History from a series affects movie ranking and excludes seen movies',
    () {
      final series = Guide.parse(
        sampleData('A show')
          ..['type'] = 'Series'
          ..['genre'] = 'Sci-Fi',
      );
      final watched = [
        TitleEntry.fromGuide(series),
        TitleEntry.fromGuide(fromDetails(film, details, [])),
      ];
      final ranked = rankPicks(
        [
          film,
          const Hit(6, false, 'Other', '2020', [12], 8.0),
          const Hit(7, false, 'Space', '2022', [12, 878], 6.0),
          const Hit(8, false, 'Scary', '2019', [27], 9.0),
        ],
        watched,
        'Adventurous',
      );
      expect(ranked.map((p) => p.hit.id), [7, 6]);
      expect(ranked.first.why, contains('A show'));
    },
  );
  test('Old history excludes same work but allows another year', () {
    final g = Guide.parse(sampleData('Example'));
    expect(sameWork(g, film), isTrue);
    expect(
      sameWork(g, const Hit(1, false, 'Example', '1988', [], 0.0)),
      isFalse,
    );
  });
  test(
    'Previously opened title resolves without network credentials',
    () async {
      final db = FakeLibrary();
      await db.cache(film.key, fromDetails(film, details, []));
      expect((await Catalog.open(film, db)).tmdbId, 5);
    },
  );
  test('AI prompt includes only selected query and public collection context as user data', () {
    final request = requestFor(
      'Example (2021) Movie',
      collection: ['Earlier (2020)'],
    );
    final user = jsonDecode(
      request['contents'][0]['parts'][0]['text'] as String,
    );
    expect(user, {
      'title': 'Example (2021) Movie',
      'collection': ['Earlier (2020)'],
    });
  });
  testWidgets('Home opens mood selector without an API key', (tester) async {
    await tester.pumpWidget(MyApp(library: FakeLibrary()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mood')));
    await tester.pumpAndSettle();
    expect(find.text('Thrilling'), findsOneWidget);
    expect(find.text('Feel good'), findsOneWidget);
  });
  testWidgets('TMDB overview is available before opting into AI', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HybridGuide(
              fromDetails(film, details, []),
              FakeLibrary(),
              Credentials(),
              (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('A test film'), findsOneWidget);
    expect(find.text('Generate AI Guide'), findsOneWidget);
  });
}
