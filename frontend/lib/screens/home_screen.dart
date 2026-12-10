import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_screen.dart';

class HomeScreen extends StatelessWidget {
  // Receives the authenticated user's name from the authentication screen.
  final String userName;

  const HomeScreen({super.key, required this.userName});

  // Handles user logout.
  Future<void> logout(BuildContext context) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('access_token');
    if (!context.mounted) return;
    // Navigate back to the authentication screen.
    // Remove all previous navigation routes so the user
    // cannot return to the home screen using the back button.

    Navigator.pushAndRemoveUntil(
      context,

      MaterialPageRoute(builder: (context) => const AuthScreen()),

      // Remove all previous navigation routes.
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Application header.
      appBar: AppBar(
        title: const Text('Budget Tracker'),

        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,

        actions: [
          // Logout button.
          IconButton(
            onPressed: () => logout(context),

            icon: const Icon(Icons.logout),

            tooltip: 'Logout',
          ),
        ],
      ),

      // Main home screen content.
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            // User profile icon.
            const Icon(
              Icons.account_circle_rounded,
              size: 85,
              color: Color(0xFF5546D7),
            ),

            const SizedBox(height: 20),

            // Display the authenticated user's name.
            Text(
              'Welcome, $userName!',

              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            // Welcome message.
            const Text('You have successfully entered Budget Tracker.'),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
