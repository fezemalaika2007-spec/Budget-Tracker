import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

String monthlyBudgetPreferenceKey(String userName, DateTime date) {
  return 'monthly_budget_${userName.trim().toLowerCase()}_'
      '${date.year}_${date.month}';
}

String monthlyExpensesPreferenceKey(String userName, DateTime date) {
  return 'monthly_expenses_${userName.trim().toLowerCase()}_'
      '${date.year}_${date.month}';
}

String formatFcfaAmount(int amount) {
  final digits = amount.abs().toString();
  final formatted = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      formatted.write(',');
    }
    formatted.write(digits[index]);
  }
  return amount < 0 ? '-$formatted' : formatted.toString();
}

class MonthlyExpense {
  const MonthlyExpense({
    required this.id,
    required this.description,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String description;
  final int amount;
  final DateTime createdAt;

  Map<String, Object> toJson() => {
    'id': id,
    'description': description,
    'amount': amount,
    'createdAt': createdAt.toIso8601String(),
  };

  factory MonthlyExpense.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid expense record.');
    }

    final id = value['id'];
    final description = value['description'];
    final amount = value['amount'];
    final createdAt = value['createdAt'];
    if (id is! String ||
        description is! String ||
        amount is! int ||
        createdAt is! String ||
        amount <= 0) {
      throw const FormatException('Invalid expense record.');
    }

    return MonthlyExpense(
      id: id,
      description: description,
      amount: amount,
      createdAt: DateTime.parse(createdAt),
    );
  }
}

class MonthlyFinance {
  const MonthlyFinance({required this.budget, required this.expenses});

  final int budget;
  final List<MonthlyExpense> expenses;

  int get totalExpenses =>
      expenses.fold(0, (total, expense) => total + expense.amount);

  int get currentBalance => budget - totalExpenses;
}

class MonthlyFinanceStore {
  const MonthlyFinanceStore._();

  static Future<MonthlyFinance> load(String userName, DateTime date) async {
    final preferences = await SharedPreferences.getInstance();
    final budget =
        preferences.getInt(monthlyBudgetPreferenceKey(userName, date)) ?? 0;
    final expenses = await _readExpenses(
      preferences,
      monthlyExpensesPreferenceKey(userName, date),
    );
    return MonthlyFinance(budget: budget, expenses: expenses);
  }

  static Future<bool> saveBudget(
    String userName,
    DateTime date,
    int amount,
  ) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero.');
    }
    final preferences = await SharedPreferences.getInstance();
    return preferences.setInt(
      monthlyBudgetPreferenceKey(userName, date),
      amount,
    );
  }

  static Future<bool> deleteBudget(String userName, DateTime date) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.remove(monthlyBudgetPreferenceKey(userName, date));
  }

  static Future<bool> addExpense(
    String userName,
    DateTime date, {
    required String description,
    required int amount,
  }) async {
    final normalizedDescription = description.trim();
    if (normalizedDescription.isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'Must not be empty.',
      );
    }
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero.');
    }

    final preferences = await SharedPreferences.getInstance();
    final key = monthlyExpensesPreferenceKey(userName, date);
    final expenses = await _readExpenses(preferences, key);
    final createdAt = DateTime.now();
    expenses.add(
      MonthlyExpense(
        id: createdAt.microsecondsSinceEpoch.toString(),
        description: normalizedDescription,
        amount: amount,
        createdAt: createdAt,
      ),
    );
    return preferences.setString(
      key,
      jsonEncode(expenses.map((expense) => expense.toJson()).toList()),
    );
  }

  static Future<bool> deleteExpense(
    String userName,
    DateTime date,
    String expenseId,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final key = monthlyExpensesPreferenceKey(userName, date);
    final expenses = await _readExpenses(preferences, key);
    final updatedExpenses = expenses
        .where((expense) => expense.id != expenseId)
        .toList();
    if (updatedExpenses.length == expenses.length) return false;
    return preferences.setString(
      key,
      jsonEncode(updatedExpenses.map((expense) => expense.toJson()).toList()),
    );
  }

  static Future<List<MonthlyExpense>> _readExpenses(
    SharedPreferences preferences,
    String key,
  ) async {
    final serialized = preferences.getString(key);
    if (serialized == null || serialized.isEmpty) return [];

    final decoded = jsonDecode(serialized);
    if (decoded is! List) {
      throw const FormatException('Saved expenses are not a list.');
    }
    return decoded.map(MonthlyExpense.fromJson).toList();
  }
}
