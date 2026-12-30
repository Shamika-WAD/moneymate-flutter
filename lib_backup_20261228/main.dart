import 'package:flutter/material.dart';
import 'data/store.dart';
import 'screens/root.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.instance.load();
  runApp(const MoneyMateApp());
}

class MoneyMateApp extends StatelessWidget {
  const MoneyMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'MoneyMate',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: Store.instance.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: const RootScreen(),
        );
      },
    );
  }
}
