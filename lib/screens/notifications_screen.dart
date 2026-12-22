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
  String? _errorMessage;

  final Set<String> _dismissedNotifications = {};

  List<_NotificationItem> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  // Load notifications using the current month's Firestore data.
  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final finance = await MonthlyFinanceStore.load(
        widget.userName,
        DateTime.now(),
      );

      final items = <_NotificationItem>[];

      // Budget notifications.
      if (finance.budget <= 0) {
        items.add(
          const _NotificationItem(
            id: 'no_budget',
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
              id: 'budget_exceeded',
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
              id: 'budget_approaching',
              icon: Icons.notifications_active_outlined,
              color: Colors.orange,
              title: 'Approaching Budget Limit',
              body:
                  'You have used ${(ratio * 100).toStringAsFixed(0)}% of your monthly budget.',
            ),
          );
        } else {
          items.add(
            const _NotificationItem(
              id: 'budget_on_track',
              icon: Icons.check_circle_outline,
              color: Colors.green,
              title: 'Budget On Track',
              body: 'Your spending is within your monthly budget.',
            ),
          );
        }
      }

      // Show the five most recent expenses.
      for (final expense in finance.expenses.take(5)) {
        items.add(
          _NotificationItem(
            id: 'expense_${expense.id}',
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
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Could not load notifications. Please try again.';
        _isLoading = false;
      });
    }
  }

  // Dismiss one notification.
  void _dismissNotification(String id) {
    setState(() {
      _dismissedNotifications.add(id);
    });
  }

  // Dismiss all notifications.
  void _clearAllNotifications() {
    setState(() {
      _dismissedNotifications.addAll(
        _notifications.map((notification) => notification.id),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleNotifications = _notifications
        .where(
          (notification) => !_dismissedNotifications.contains(notification.id),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
        actions: [
          if (visibleNotifications.isNotEmpty)
            IconButton(
              onPressed: _clearAllNotifications,
              icon: const Icon(Icons.done_all),
              tooltip: 'Clear all',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 50,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loadNotifications,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : visibleNotifications.isEmpty
          ? RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Center(child: Text('No notifications right now.')),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: visibleNotifications.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = visibleNotifications[index];

                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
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
                        tooltip: 'Dismiss notification',
                        onPressed: () {
                          _dismissNotification(item.id);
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
  final String id;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _NotificationItem({
    required this.id,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });
}
