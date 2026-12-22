import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../main.dart';
import 'auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _budgetAlertsEnabled = true;
  bool _isLoading = true;
  bool _isSaving = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _userDocument {
    final user = _auth.currentUser!;

    return _firestore.collection('users').doc(user.uid);
  }

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  // Load the user's settings from Firestore.
  Future<void> _loadPreferences() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw StateError('You must be logged in.');
      }

      final document = await _userDocument.get();
      final data = document.data();

      if (!mounted) return;

      setState(() {
        _budgetAlertsEnabled = data?['budgetAlertsEnabled'] as bool? ?? true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Could not load your settings.');
    }
  }

  // Save the Budget Alerts preference to Firestore.
  Future<void> _setBudgetAlerts(bool value) async {
    if (_isSaving) return;

    final previousValue = _budgetAlertsEnabled;

    setState(() {
      _budgetAlertsEnabled = value;
      _isSaving = true;
    });

    try {
      await _userDocument.set({
        'budgetAlertsEnabled': value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _budgetAlertsEnabled = previousValue;
      });

      _showMessage('Could not save your Budget Alerts preference.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Display a message to the user.
  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Ask for confirmation before logging out.
  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text(
            'Are you sure you want to log out of your account?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Log Out'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) return;

    await _logout();
  }

  // Sign out and return to the authentication screen.
  Future<void> _logout() async {
    try {
      await _auth.signOut();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => AuthScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage('Could not log out. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
      ),
      body: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (context, themeMode, _) {
          final isDark = themeMode == ThemeMode.dark;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    // Dark Mode.
                    SwitchListTile(
                      secondary: Icon(
                        isDark ? Icons.dark_mode : Icons.light_mode,
                      ),
                      title: const Text('Dark Mode'),
                      subtitle: const Text(
                        'Switch between light and dark theme',
                      ),
                      value: isDark,
                      onChanged: (_) => toggleThemeMode(),
                    ),

                    const Divider(height: 1),

                    // Budget Alerts.
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.notifications_active_outlined,
                      ),
                      title: const Text('Budget Alerts'),
                      subtitle: const Text(
                        'Notify when approaching or exceeding budget',
                      ),
                      value: _budgetAlertsEnabled,
                      onChanged: _isLoading || _isSaving
                          ? null
                          : _setBudgetAlerts,
                    ),

                    if (_isLoading || _isSaving)
                      const LinearProgressIndicator(minHeight: 2),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Application information.
              const Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Budget Tracker'),
                  subtitle: Text('Version 1.0.0'),
                ),
              ),

              const SizedBox(height: 16),

              // Logout.
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text(
                    'Log Out',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Sign out of your account'),
                  onTap: _confirmLogout,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
