import 'package:flutter/material.dart';
import 'screens/auth_screen.dart';

void main() {
  // Ensures Flutter is initialized before the app starts.
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const BudgetTrackerApp());
}

// Main application widget.
class BudgetTrackerApp extends StatelessWidget {
  const BudgetTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Removes the debug banner.
      debugShowCheckedModeBanner: false,

      // Application name.
      title: 'Budget Tracker',

      // Global application theme.
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8FC),

        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5546D7)),
      ),

      // Authentication screen is the initial screen.
      home: const AuthScreen(),
    );
  }
}
