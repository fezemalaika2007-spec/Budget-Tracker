
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/share_budget.dart';

// Controls the application's theme.
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
  ThemeMode.light,
);

// Toggles between light and dark mode and saves the preference.
Future<void> toggleThemeMode() async {
  final isDark = themeModeNotifier.value == ThemeMode.dark;

  themeModeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;

  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('is_dark_mode', !isDark);
}

Future<void> main() async {
  // Ensures Flutter is initialized.
  WidgetsFlutterBinding.ensureInitialized();

  // Initializes Firebase.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Loads the user's saved theme preference.
  final prefs = await SharedPreferences.getInstance();

  if (prefs.getBool('is_dark_mode') ?? false) {
    themeModeNotifier.value = ThemeMode.dark;
  }

  // Starts the application.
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
          debugShowCheckedModeBanner: false,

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

          // Initial screen.
          home: const AuthScreen(),
          onGenerateRoute: (settings) {
            final name = settings.name ?? '';
            if (name.startsWith('/shared/')) {
              final token = name.substring('/shared/'.length);
              if (token.isNotEmpty) {
                return MaterialPageRoute<void>(
                  builder: (_) => PublicSharedReportPage(token: token),
                  settings: settings,
                );
              }
            }
            return null;
          },
        );
      },
    );
  }
}
