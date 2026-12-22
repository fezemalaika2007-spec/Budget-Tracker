import 'package:flutter/material.dart';

import '../monthly_finance.dart';
import 'budget.dart';
import 'transactions.dart';

class BalanceScreen extends StatefulWidget {
  const BalanceScreen({super.key, required this.userName});

  final String userName;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  MonthlyFinance? _finance;
  late final DateTime _month;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _loadFinance();
  }

  Future<void> _loadFinance() async {
    try {
      final finance = await MonthlyFinanceStore.load(widget.userName, _month);
      if (!mounted) return;
      setState(() {
        _finance = finance;
        _isLoading = false;
        _loadError = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _openFinanceScreen(Widget screen) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _loadFinance();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Balance')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _buildLoadError()
            : _buildBalanceOverview(theme),
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            const Text('Could not load your financial summary.'),
            const SizedBox(height: 8),
            Text(_loadError!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _loadError = null;
                });
                _loadFinance();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceOverview(ThemeData theme) {
    final finance =
        _finance ?? const MonthlyFinance(budget: 0, expenses: []);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Your financial overview',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [theme.colorScheme.primary, theme.colorScheme.tertiary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current Balance',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 12),
                Text(
                  '${formatFcfaAmount(finance.currentBalance)} FCFA',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Budget minus total expenses',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _amountCard(
          context,
          icon: Icons.account_balance_wallet_outlined,
          label: 'Budget',
          amount: finance.budget,
          color: theme.colorScheme.primary,
        ),
        _amountCard(
          context,
          icon: Icons.trending_down,
          label: 'Expenses',
          amount: finance.totalExpenses,
          color: theme.colorScheme.error,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _openFinanceScreen(
                ExpensesScreen(userName: widget.userName),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add expense'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openFinanceScreen(
                BudgetScreen(userName: widget.userName),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Manage budget'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _amountCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required int amount,
    required Color color,
  }) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(label),
        trailing: Text(
          '${formatFcfaAmount(amount)} FCFA',
          style: theme.textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
