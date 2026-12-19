import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _budgetAlertsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _budgetAlertsEnabled = prefs.getBool('budget_alerts_enabled') ?? true;
    });
  }

  Future<void> _setBudgetAlerts(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('budget_alerts_enabled', value);
    if (!mounted) return;
    setState(() => _budgetAlertsEnabled = value);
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
                    SwitchListTile(
                      secondary: Icon(
                        isDark ? Icons.dark_mode : Icons.light_mode,
                      ),
                      title: const Text('Dark Mode'),
                      subtitle: const Text('Switch between light and dark theme'),
                      value: isDark,
                      onChanged: (_) => toggleThemeMode(),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_active_outlined),
                      title: const Text('Budget Alerts'),
                      subtitle: const Text(
                        'Notify when approaching or exceeding budget',
                      ),
                      value: _budgetAlertsEnabled,
                      onChanged: _setBudgetAlerts,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Budget Tracker'),
                  subtitle: Text('Version 1.0.0'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
