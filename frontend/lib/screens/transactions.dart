import 'package:flutter/material.dart';

import '../monthly_finance.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.userName});

  final String userName;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  MonthlyFinance? _finance;
  late final DateTime _month;
  late final String _monthLabel;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _monthLabel = '${_months[now.month - 1]} ${now.year}';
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

  Future<void> _addExpense() async {
    final expense = await showDialog<_ExpenseDraft>(
      context: context,
      builder: (_) => const _ExpenseEntryDialog(),
    );
    if (expense == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final saved = await MonthlyFinanceStore.addExpense(
        widget.userName,
        _month,
        description: expense.description,
        amount: expense.amount,
      );
      if (!mounted) return;
      if (!saved) {
        _showMessage('The expense could not be saved.');
        return;
      }
      await _loadFinance();
      if (mounted && _loadError == null) {
        _showMessage('Expense recorded.');
      }
    } on Exception catch (error) {
      if (!mounted) return;
      _showMessage('Unable to record the expense: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDeleteExpense(MonthlyExpense expense) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete expense?'),
        content: Text('Remove "${expense.description}" from this month?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final deleted = await MonthlyFinanceStore.deleteExpense(
        widget.userName,
        _month,
        expense.id,
      );
      if (!mounted) return;
      if (!deleted) {
        _showMessage('This expense could not be found.');
        return;
      }
      await _loadFinance();
      if (mounted && _loadError == null) _showMessage('Expense deleted.');
    } on Exception catch (error) {
      if (!mounted) return;
      _showMessage('Unable to delete the expense: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime date) {
    return '${_months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          IconButton(
            onPressed: _isSaving || _isLoading ? null : _addExpense,
            icon: const Icon(Icons.add),
            tooltip: 'Record expense',
          ),
        ],
      ),
      floatingActionButton: _isLoading || _loadError != null
          ? null
          : FloatingActionButton.extended(
              onPressed: _isSaving ? null : _addExpense,
              icon: const Icon(Icons.add),
              label: Text(_isSaving ? 'Saving...' : 'Add expense'),
            ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _buildLoadError()
            : _buildExpenseList(),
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
            const Text('Could not load expenses.'),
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

  Widget _buildExpenseList() {
    final finance =
        _finance ?? const MonthlyFinance(budget: 0, expenses: []);
    final expenses = [...finance.expenses]
      ..sort((first, second) => second.createdAt.compareTo(first.createdAt));
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        Text(
          'Expenses for $_monthLabel',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              _summaryRow('Budget', finance.budget, theme),
              const Divider(height: 1),
              _summaryRow('Expenses', finance.totalExpenses, theme),
              const Divider(height: 1),
              _summaryRow('Current Balance', finance.currentBalance, theme),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Recorded expenses',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (expenses.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.receipt_long_outlined),
              title: Text('No expenses yet'),
              subtitle: Text('Add an expense to update your current balance.'),
            ),
          )
        else
          ...expenses.map(_expenseTile),
      ],
    );
  }

  Widget _summaryRow(String label, int amount, ThemeData theme) {
    return ListTile(
      title: Text(label),
      trailing: Text(
        '${formatFcfaAmount(amount)} FCFA',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _expenseTile(MonthlyExpense expense) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.remove)),
        title: Text(expense.description),
        subtitle: Text(_formatDate(expense.createdAt)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '-${formatFcfaAmount(expense.amount)} FCFA',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
            IconButton(
              onPressed: _isSaving
                  ? null
                  : () => _confirmDeleteExpense(expense),
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete expense',
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseDraft {
  const _ExpenseDraft({required this.description, required this.amount});

  final String description;
  final int amount;
}

class _ExpenseEntryDialog extends StatefulWidget {
  const _ExpenseEntryDialog();

  @override
  State<_ExpenseEntryDialog> createState() => _ExpenseEntryDialogState();
}

class _ExpenseEntryDialogState extends State<_ExpenseEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record expense'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _descriptionController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'For example, groceries',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter an expense description.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: false,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'FCFA ',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final amount = int.tryParse(value?.trim() ?? '');
                if (amount == null || amount <= 0) {
                  return 'Enter an amount greater than zero.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.pop(
              context,
              _ExpenseDraft(
                description: _descriptionController.text.trim(),
                amount: int.parse(_amountController.text.trim()),
              ),
            );
          },
          child: const Text('Save expense'),
        ),
      ],
    );
  }
}