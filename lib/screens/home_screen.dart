
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../monthly_finance.dart';
import 'balance.dart';
import 'budget.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'share_budget.dart';
import 'transactions.dart';

class HomeScreen extends StatefulWidget {
  final String userName;

  const HomeScreen({super.key, required this.userName});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MonthlyFinance? _finance;
  bool _isFinanceLoading = true;
  bool _financeLoadFailed = false;

  Uint8List? _avatarBytes;

  String? _bannerTitle;
  String? _bannerBody;
  String? _lastNotifiedKey;

  Color _bannerColor = const Color(0xFF5546D7);
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _loadFinance();
    _loadAvatar();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    super.dispose();
  }

  // Load profile picture from Firestore.
  Future<void> _loadAvatar() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) return;

      final document = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final photoBase64 = document.data()?['photoBase64'];

      if (!mounted) return;

      setState(() {
        _avatarBytes = photoBase64 != null && photoBase64.toString().isNotEmpty
            ? base64Decode(photoBase64.toString())
            : null;
      });
    } catch (e) {
      debugPrint('Could not load profile picture: $e');
    }
  }

  // Load monthly financial information.
  Future<void> _loadFinance() async {
    try {
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        DateTime.now(),
      );

      if (!mounted) return;

      setState(() {
        _finance = finance;
        _isFinanceLoading = false;
        _financeLoadFailed = false;
      });

      await _checkAndShowNotification(finance);
    } on Exception {
      if (!mounted) return;

      setState(() {
        _isFinanceLoading = false;
        _financeLoadFailed = true;
      });
    }
  }

  // Check budget and display alerts.
  Future<void> _checkAndShowNotification(MonthlyFinance finance) async {
    final prefs = await SharedPreferences.getInstance();

    final alertsEnabled = prefs.getBool('budget_alerts_enabled') ?? true;

    if (!alertsEnabled || !mounted) return;

    String? title;
    String? body;

    Color color = const Color(0xFF5546D7);

    if (finance.budget <= 0) {
      title = 'No Monthly Budget Set';
      body = 'Set a budget for this month to track your spending.';
    } else {
      final ratio = finance.totalExpenses / finance.budget;

      if (ratio >= 1.0) {
        title = 'Budget Exceeded';
        body =
            'Spent ${formatFcfaAmount(finance.totalExpenses)} FCFA of ${formatFcfaAmount(finance.budget)} FCFA.';
        color = Colors.red;
      } else if (ratio >= 0.8) {
        title = 'Approaching Budget Limit';
        body =
            'You have used ${(ratio * 100).toStringAsFixed(0)}% of your monthly budget.';
        color = Colors.orange;
      }
    }

    if (title == null || body == null) {
      _lastNotifiedKey = null;
      return;
    }

    final notificationKey = '${title}_$body';

    if (_lastNotifiedKey == notificationKey) return;

    _lastNotifiedKey = notificationKey;

    await SystemSound.play(SystemSoundType.alert);

    if (!mounted) return;

    _bannerTimer?.cancel();

    setState(() {
      _bannerTitle = title;
      _bannerBody = body;
      _bannerColor = color;
    });

    _bannerTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _bannerTitle = null;
          _bannerBody = null;
        });
      }
    });
  }

  // Open another screen and refresh the home screen afterward.
  Future<void> _openFinanceScreen(
    Widget screen, {
    bool closeDrawer = false,
  }) async {
    final navigator = Navigator.of(context);

    if (closeDrawer) {
      navigator.pop();
    }

    await navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => screen),
    );

    if (mounted) {
      await _loadFinance();
      await _loadAvatar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = _finance ?? const MonthlyFinance(budget: 0, expenses: []);

    final budgetValue = _isFinanceLoading
        ? 'Loading...'
        : _financeLoadFailed
            ? 'Unavailable'
            : '${formatFcfaAmount(finance.budget)} FCFA';

    final expensesValue = _isFinanceLoading
        ? 'Loading...'
        : _financeLoadFailed
            ? 'Unavailable'
            : '${formatFcfaAmount(finance.totalExpenses)} FCFA';

    final balanceValue = _isFinanceLoading
        ? 'Loading...'
        : _financeLoadFailed
            ? 'Unavailable'
            : '${formatFcfaAmount(finance.currentBalance)} FCFA';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budget Tracker'),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => _openFinanceScreen(
                ProfileScreen(userName: widget.userName),
              ),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: Colors.white24,
                backgroundImage: _avatarBytes != null
                    ? MemoryImage(_avatarBytes!)
                    : null,
                child: _avatarBytes == null
                    ? const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 20,
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),

      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Color(0xFF7B7A85)),
              child: Text(
                'Menu',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),

            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Home'),
              onTap: () => Navigator.pop(context),
            ),

            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: const Text('Budget'),
              onTap: () => _openFinanceScreen(
                BudgetScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),

            ListTile(
              leading: const Icon(Icons.account_balance_outlined),
              title: const Text('Balance'),
              onTap: () => _openFinanceScreen(
                BalanceScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),

            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Expenses'),
              onTap: () => _openFinanceScreen(
                ExpensesScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),

            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              onTap: () => _openFinanceScreen(
                NotificationsScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),

            const Divider(),

            ListTile(
              leading: const Icon(Icons.people_alt_outlined),
              title: const Text('Share Your Budget'),
              subtitle: const Text('Share your budget with someone'),
              onTap: () => _openFinanceScreen(
                ShareBudgetScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),

            const Divider(),

            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => _openFinanceScreen(
                const SettingsScreen(),
                closeDrawer: true,
              ),
            ),

            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Profile'),
              onTap: () => _openFinanceScreen(
                ProfileScreen(userName: widget.userName),
                closeDrawer: true,
              ),
            ),
          ],
        ),
      ),

      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Welcome, ${widget.userName}!',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: 50),

                Card(
                  child: SizedBox(
                    height: 180,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current Balance',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            balanceValue,
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _summaryCard(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Budget',
                      value: budgetValue,
                      color: const Color(0xFF5546D7),
                    ),

                    const SizedBox(height: 8),

                    _summaryCard(
                      icon: Icons.trending_down,
                      label: 'Expenses',
                      value: expensesValue,
                      color: Colors.red,
                    ),
                  ],
                ),
              ],
            ),

            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              top: _bannerTitle != null ? 12 : -120,
              left: 16,
              right: 16,
              child: _bannerTitle == null
                  ? const SizedBox.shrink()
                  : Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(12),
                      color: _bannerColor,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() {
                            _bannerTitle = null;
                            _bannerBody = null;
                          });

                          _openFinanceScreen(
                            NotificationsScreen(
                              userName: widget.userName,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.notifications_active,
                                color: Colors.white,
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _bannerTitle!,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),

                                    if (_bannerBody != null)
                                      Text(
                                        _bannerBody!,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _bannerTitle = null;
                                    _bannerBody = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
