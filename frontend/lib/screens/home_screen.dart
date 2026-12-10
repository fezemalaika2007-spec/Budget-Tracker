import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../monthly_finance.dart';
import 'auth_screen.dart';
import 'balance.dart';
import 'budget.dart';
import 'transactions.dart';

class HomeScreen extends StatefulWidget {
  // Receives the authenticated user's name from the authentication screen.
  final String userName;

  const HomeScreen({super.key, required this.userName});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MonthlyFinance? _finance;
  bool _isFinanceLoading = true;
  bool _financeLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadFinance();
  }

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
    } on Exception {
      if (!mounted) return;
      setState(() {
        _isFinanceLoading = false;
        _financeLoadFailed = true;
      });
    }
  }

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

  Future<void> _openFinanceScreen(
    Widget screen, {
    bool closeDrawer = false,
  }) async {
    final navigator = Navigator.of(context);
    if (closeDrawer) navigator.pop();
    await navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) await _loadFinance();
  }

  @override
  Widget build(BuildContext context) {
    final finance =
        _finance ?? const MonthlyFinance(budget: 0, expenses: []);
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
          IconButton(
            onPressed: toggleThemeMode,
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            tooltip: 'Toggle Light/Dark Mode',
          ),
          IconButton(
            onPressed: () => logout(context),
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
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
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Profile'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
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
