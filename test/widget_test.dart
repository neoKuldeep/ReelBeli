import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/main.dart';

void main() {
  testWidgets('ReelBeli navigation test', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('ReelBeli'), findsOneWidget);
    expect(find.text('Home'), findsNWidgets(2));

    for (final tab in ['Search', 'Watchlist', 'History', 'Home']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();

      expect(find.text(tab), findsNWidgets(2));
    }
  });
}
