import 'package:material_ui/material_ui.dart';

import 'screens/discover.dart';
import 'database/library.dart';

void main() => runApp(MyApp(library: SqlLibrary()));

class MyApp extends StatelessWidget {
  final Library library;
  const MyApp({required this.library, super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ReelBeli',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffff535b),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Colors.black,
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Color(0xff101013),
          indicatorColor: Color(0xff73252c),
        ),
      ),
      home: Discover(library),
    );
  }
}
