import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/auth_screen.dart';

final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
  ThemeMode.light,
);

Future<void> toggleThemeMode() async {
  final isDark = themeModeNotifier.value == ThemeMode.dark;
  themeModeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('is_dark_mode', !isDark);
}

Future<void> main() async {
  // Ensures Flutter is initialized before the app starts.
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('is_dark_mode') ?? false) {
    themeModeNotifier.value = ThemeMode.dark;
  }

  runApp(const BudgetTrackerApp());
}

// Main application widget.
class BudgetTrackerApp extends StatelessWidget {
  const BudgetTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          // Removes the debug banner.
          debugShowCheckedModeBanner: false,

          // Application name.
          title: 'Budget Tracker',

          themeMode: themeMode,

          // Light theme.
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFF7F8FC),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF5546D7),
              brightness: Brightness.light,
            ),
          ),

          // Dark theme.
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF5546D7),
              brightness: Brightness.dark,
            ),
          ),

          // Authentication screen is the initial screen.
          home: const AuthScreen(),
        );
      },
    );
  }
}
