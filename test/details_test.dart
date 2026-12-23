import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/models/guide.dart';
import 'package:reelbeli/widgets/guide_view.dart';
import 'package:reelbeli/main.dart';

import 'seed_library.dart';

void main() {
  testWidgets('Full screen Back returns to discovery', (tester) async {
    await tester.pumpWidget(MyApp(library: seededLibrary()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('feature')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('details-page')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feature')), findsOneWidget);
  });

  testWidgets('One order at a time, related title prepares a search', (
    tester,
  ) async {
    final data =
        <String, dynamic>{
          for (final k in facts) k: 'text',
          for (final k in sections.keys) k: <String>[],
        }..addAll({
          'type': 'Movie',
          'year': '2014',
          'title': 'Example',
          'status': 'released',
          'watch': ['Example (2014)'],
          'release': ['First (2012)', 'Example (2014)'],
        });
    String? query;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GuideView(
              Guide.parse(data),
              onSearch: (value) {
                query = value;
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('First (2012)'), findsNothing);
    expect(find.byKey(const Key('order-story')), findsNothing);
    await tester.tap(find.byKey(const Key('order-release')));
    await tester.pumpAndSettle();
    expect(find.text('Example (2014)'), findsOneWidget);
    expect(query, isNull);
    await tester.tap(find.text('First (2012)'));
    expect(query, 'First (2012)');
  });
}
