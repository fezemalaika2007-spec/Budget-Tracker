import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter_application_1/monthly_finance.dart';

void main() {
  group('MonthlyFinance', () {
    test('calculates total expenses correctly', () {
      final finance = MonthlyFinance(
        budget: 5000,
        expenses: [
          MonthlyExpense(
            id: '1',
            description: 'Food',
            amount: 700,
            createdAt: DateTime(2026, 1, 2),
          ),
          MonthlyExpense(
            id: '2',
            description: 'Transport',
            amount: 300,
            createdAt: DateTime(2026, 1, 3),
          ),
        ],
      );

      expect(finance.totalExpenses, 1000);
    });

    test('calculates current balance correctly', () {
      final finance = MonthlyFinance(
        budget: 5000,
        expenses: [
          MonthlyExpense(
            id: '1',
            description: 'Groceries',
            amount: 1200,
            createdAt: DateTime(2026, 1, 2),
          ),
        ],
      );

      expect(finance.currentBalance, 3800);
    });

    test('supports negative balance when expenses exceed budget', () {
      final finance = MonthlyFinance(
        budget: 1000,
        expenses: [
          MonthlyExpense(
            id: '1',
            description: 'Shopping',
            amount: 2200,
            createdAt: DateTime(2026, 1, 2),
          ),
        ],
      );

      expect(finance.currentBalance, -1200);
    });
  });

  group('formatFcfaAmount', () {
    test('formats thousands correctly', () {
      expect(formatFcfaAmount(5000), '5,000');
    });

    test('formats millions correctly', () {
      expect(formatFcfaAmount(1500000), '1,500,000');
    });

    test('formats negative amounts correctly', () {
      expect(formatFcfaAmount(-1200), '-1,200');
    });

    test('formats zero correctly', () {
      expect(formatFcfaAmount(0), '0');
    });
  });

  group('MonthlyExpense.fromFirestore', () {
    test('creates an expense from Firestore data', () {
      final date = DateTime(2026, 1, 10);

      final expense = MonthlyExpense.fromFirestore('expense_1', {
        'description': 'Groceries',
        'amount': 1200,
        'createdAt': Timestamp.fromDate(date),
      });

      expect(expense.id, 'expense_1');
      expect(expense.description, 'Groceries');
      expect(expense.amount, 1200);
      expect(expense.createdAt, date);
    });

    test('uses default values when fields are missing', () {
      final expense = MonthlyExpense.fromFirestore('expense_2', {});

      expect(expense.id, 'expense_2');
      expect(expense.description, '');
      expect(expense.amount, 0);
    });
  });
}
