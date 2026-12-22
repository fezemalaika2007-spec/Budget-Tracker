import 'package:flutter/material.dart';
import '../monthly_finance.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key, required this.userName});

  final String userName;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  MonthlyFinance? _finance;
  late final String _monthLabel;
  late final DateTime _budgetMonth;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthLabel = '${_months[now.month - 1]} ${now.year}';
    _budgetMonth = DateTime(now.year, now.month);
    _loadBudget();
  }

  Future<void> _loadBudget() async {
    try {
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        _budgetMonth,
      );
      if (!mounted) return;
      setState(() {
        _finance = finance;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _showBudgetDialog() async {
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _BudgetAmountDialog(
        initialAmount: (_finance?.budget ?? 0) > 0 ? _finance!.budget : null,
      ),
    );

    if (amount == null || !mounted) return;
    await _saveBudget(amount);
  }

  Future<void> _saveBudget(int amount) async {
    setState(() => _isSaving = true);
    try {
      final saved = await MonthlyFinanceStore.saveBudget(
        widget.userName,
        _budgetMonth,
        amount,
      );
      if (!mounted) return;
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The budget could not be saved.')),
        );
        return;
      }
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        _budgetMonth,
      );
      if (!mounted) return;
      setState(() => _finance = finance);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Monthly budget saved.')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save the budget: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDeleteBudget() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete monthly budget?'),
        content: Text('This will remove the $_monthLabel budget.'),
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
      await MonthlyFinanceStore.deleteBudget(widget.userName, _budgetMonth);
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        _budgetMonth,
      );
      if (!mounted) return;
      setState(() => _finance = finance);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Monthly budget deleted.')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete the budget: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly budget')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? _buildLoadError()
            : _buildBudgetContent(),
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
            const Text('Could not load your saved budget.'),
            const SizedBox(height: 8),
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _loadError = null;
                });
                _loadBudget();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetContent() {
    final finance = _finance ?? const MonthlyFinance(budget: 0, expenses: []);
    final budget = finance.budget;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Plan your spending for $_monthLabel',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Set a monthly limit and keep your finances on track.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _monthLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Budget', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(
                  '${formatFcfaAmount(budget)} FCFA',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _budgetMetric(
                      'Expenses',
                      '${formatFcfaAmount(finance.totalExpenses)} FCFA',
                    ),
                    _budgetMetric(
                      'Current Balance',
                      '${formatFcfaAmount(finance.currentBalance)} FCFA',
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _showBudgetDialog,
                    icon: Icon(budget == 0 ? Icons.add : Icons.edit_outlined),
                    label: Text(
                      _isSaving
                          ? 'Saving...'
                          : budget == 0
                          ? 'Add monthly budget'
                          : 'Edit monthly budget',
                    ),
                  ),
                ),
                if (budget > 0) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : _confirmDeleteBudget,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete monthly budget'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Saved on this device'),
            subtitle: const Text(
              'Your monthly budget is saved locally for this account and month.',
            ),
          ),
        ),
      ],
    );
  }

  Widget _budgetMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}

class _BudgetAmountDialog extends StatefulWidget {
  const _BudgetAmountDialog({required this.initialAmount});

  final int? initialAmount;

  @override
  State<_BudgetAmountDialog> createState() => _BudgetAmountDialogState();
}

class _BudgetAmountDialogState extends State<_BudgetAmountDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialAmount?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initialAmount == null
            ? 'Add monthly budget'
            : 'Edit monthly budget',
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          decoration: const InputDecoration(
            labelText: 'Budget amount',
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, int.parse(_controller.text.trim()));
            }
          },
          child: const Text('Save budget'),
        ),
      ],
    );
  }
}
