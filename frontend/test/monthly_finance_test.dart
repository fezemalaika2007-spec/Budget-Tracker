import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/monthly_finance.dart';
import 'package:flutter_application_1/screens/transactions.dart';

void main() {
  test('current balance subtracts all expenses, including overspending', () {
    final finance = MonthlyFinance(
      budget: 1000,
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
          amount: 1500,
          createdAt: DateTime(2026, 1, 3),
        ),
      ],
    );

    expect(finance.totalExpenses, 2200);
    expect(finance.currentBalance, -1200);
    expect(formatFcfaAmount(finance.currentBalance), '-1,200');
  });

  test('budgets and expenses are scoped to account and month', () async {
    SharedPreferences.setMockInitialValues({});
    final month = DateTime(2026, 1);

    await MonthlyFinanceStore.saveBudget('Alice', month, 5000);
    await MonthlyFinanceStore.addExpense(
      'Alice',
      month,
      description: 'Groceries',
      amount: 1200,
    );

    final alice = await MonthlyFinanceStore.load('Alice', month);
    final bob = await MonthlyFinanceStore.load('Bob', month);
    final nextMonth = await MonthlyFinanceStore.load(
      'Alice',
      DateTime(2026, 2),
    );

    expect(alice.budget, 5000);
    expect(alice.totalExpenses, 1200);
    expect(alice.currentBalance, 3800);
    expect(bob.budget, 0);
    expect(bob.totalExpenses, 0);
    expect(nextMonth.budget, 0);
    expect(nextMonth.totalExpenses, 0);
  });

  testWidgets('recording an expense updates the displayed current balance', (
    tester,
  ) async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      monthlyBudgetPreferenceKey('Alice', now): 5000,
    });

    await tester.pumpWidget(
      const MaterialApp(home: ExpensesScreen(userName: 'Alice')),
    );
    await tester.pumpAndSettle();

    expect(find.text('5,000 FCFA'), findsNWidgets(2));
    expect(find.text('Income'), findsNothing);

    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Groceries');
    await tester.enterText(find.byType(TextFormField).at(1), '1200');
    await tester.tap(find.text('Save expense'));
    await tester.pumpAndSettle();

    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('3,800 FCFA'), findsOneWidget);
  });
}
