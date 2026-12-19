import 'package:flutter/material.dart';

import '../monthly_finance.dart';

class NotificationsScreen extends StatefulWidget {
  final String userName;

  const NotificationsScreen({super.key, required this.userName});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  final Set<int> _dismissedIndices = {};
  List<_NotificationItem> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        DateTime.now(),
      );
      final items = <_NotificationItem>[];

      if (finance.budget <= 0) {
        items.add(
          const _NotificationItem(
            icon: Icons.account_balance_wallet_outlined,
            color: Color(0xFF5546D7),
            title: 'No Monthly Budget Set',
            body: 'Set a budget for this month to track your spending.',
          ),
        );
      } else {
        final ratio = finance.totalExpenses / finance.budget;
        if (ratio >= 1.0) {
          items.add(
            _NotificationItem(
              icon: Icons.warning_amber_rounded,
              color: Colors.red,
              title: 'Budget Exceeded',
              body:
                  'You have spent ${formatFcfaAmount(finance.totalExpenses)} FCFA out of ${formatFcfaAmount(finance.budget)} FCFA.',
            ),
          );
        } else if (ratio >= 0.8) {
          items.add(
            _NotificationItem(
              icon: Icons.notifications_active_outlined,
              color: Colors.orange,
              title: 'Approaching Budget Limit',
              body:
                  'You have used ${(ratio * 100).toStringAsFixed(0)}% of your monthly budget.',
            ),
          );
        } else {
          items.add(
            _NotificationItem(
              icon: Icons.check_circle_outline,
              color: Colors.green,
              title: 'Budget On Track',
              body:
                  'Remaining balance: ${formatFcfaAmount(finance.currentBalance)} FCFA.',
            ),
          );
        }
      }

      for (final expense in finance.expenses.reversed.take(5)) {
        items.add(
          _NotificationItem(
            icon: Icons.receipt_long_outlined,
            color: const Color(0xFF5546D7),
            title: 'Expense: ${expense.description}',
            body: '${formatFcfaAmount(expense.amount)} FCFA',
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _notifications = items;
        _dismissedIndices.clear();
        _isLoading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = <MapEntry<int, _NotificationItem>>[];
    for (var i = 0; i < _notifications.length; i++) {
      if (!_dismissedIndices.contains(i)) {
        visible.add(MapEntry(i, _notifications[i]));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
        actions: [
          if (visible.isNotEmpty)
            IconButton(
              onPressed: () {
                setState(() {
                  for (var i = 0; i < _notifications.length; i++) {
                    _dismissedIndices.add(i);
                  }
                });
              },
              icon: const Icon(Icons.done_all),
              tooltip: 'Clear all',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : visible.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('No notifications right now.'),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: visible.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final entry = visible[index];
                  final item = entry.value;
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: item.color.withValues(alpha: 0.12),
                        child: Icon(item.icon, color: item.color),
                      ),
                      title: Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(item.body),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          setState(() => _dismissedIndices.add(entry.key));
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _NotificationItem {
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _NotificationItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });
}
