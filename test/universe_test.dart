import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/models/guide.dart';
import 'package:reelbeli/services/tmdb.dart';
import 'package:reelbeli/widgets/guide_view.dart';
import 'package:reelbeli/main.dart';

import 'seed_library.dart';
import 'fake_library.dart';

void main() {
  test('Old snapshots retain identity when new keys are absent', () {
    final data = sampleData('First film');
    data['watch'] = ['First film (2021)'];
    final before = Guide.parse(data);
    data.removeWhere((k, v) => extraSections.containsKey(k));
    final old = Guide.parse(data);
    expect(old.id, before.id);
    expect(old.groups['universeWatch'], isEmpty);
    expect(
      Guide.parse(jsonDecode(old.payload)).groups['watch'],
      before.groups['watch'],
    );
  });
  test('Poster matching rejects ambiguous or incomplete results', () {
    expect(relatedParts('First film (2021)'), ('First film', '2021'));
    expect(relatedParts('Unknown year'), isNull);
    final film = {
      'media_type': 'movie',
      'id': 12,
      'title': 'Example',
      'release_date': '2021-03-04',
    };
    final show = {
      'media_type': 'tv',
      'id': 21,
      'name': 'Example',
      'first_air_date': '2021-01-02',
    };
    final response = <String, Object?>{
      'results': [film],
      'total_pages': 1,
    };
    expect(matchRelated(response, 'Example', '2021'), film);
    response['total_pages'] = 2;
    expect(matchRelated(response, 'Example', '2021'), isNull);
    response['total_pages'] = 1;
    response['results'] = [film, show];
    expect(matchRelated(response, 'Example', '2021'), isNull);
  });
  testWidgets('Empty home offers search without demos', (tester) async {
    await tester.pumpWidget(MyApp(library: FakeLibrary()));
    await tester.pumpAndSettle();
    expect(find.text('Last Light'), findsNothing);
    await tester.tap(find.byKey(const Key('start-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('query')), findsOneWidget);
    expect(find.text('Blue Orbit'), findsNothing);
  });
  testWidgets('Universe toggles independently of the core list', (
    tester,
  ) async {
    final data = sampleData('Core');
    data['watch'] = ['Core (2021)'];
    data['universeWatch'] = ['Connected (2020)', 'Core (2021)'];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GuideView(Guide.parse(data), onSearch: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Connected (2020)'), findsNothing);
    await tester.tap(find.text('Universe'));
    await tester.pumpAndSettle();
    expect(find.text('Connected (2020)'), findsOneWidget);
    expect(find.byTooltip('Load poster from TMDB'), findsOneWidget);
    await tester.tap(find.text('Franchise'));
    await tester.pumpAndSettle();
    expect(find.text('Connected (2020)'), findsNothing);
  });
}
