import 'fake_library.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/main.dart';

void main() {
  testWidgets('A saved title moves from Watchlist to History', (tester) async {
    final db = FakeLibrary();
    await tester.pumpWidget(MyApp(library: db));
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.text('ReelBeli'), findsOneWidget);
    await tap(find.byKey(const Key('feature')));
    await tap(find.byKey(const Key('save')));
    await tap(find.text('Watchlist'));
    await tap(find.text('Last Light'));
    await tap(find.byKey(const Key('watched')));
    expect(find.text('Last Light'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MyApp(library: db));
    await tester.pumpAndSettle();
    await tap(find.text('History'));
    expect(find.text('Last Light'), findsOneWidget);
    await tap(find.text('Home'));
    expect(find.text('Last Light'), findsNothing);
    expect(find.text('Blue Orbit'), findsOneWidget);
  });

  testWidgets('Search handles case and empty results', (tester) async {
    final db = FakeLibrary();
    await tester.pumpWidget(MyApp(library: db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('query'));
    await tester.enterText(field, '  ORBIT ');
    await tester.pumpAndSettle();
    expect(find.text('Blue Orbit'), findsOneWidget);
    expect(find.text('Last Light'), findsNothing);
    await tester.enterText(field, 'xyzxyz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No matches'), findsOneWidget);
  });
}
