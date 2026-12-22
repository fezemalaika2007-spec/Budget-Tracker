import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

String formatFcfaAmount(int amount) {
  final digits = amount.toString();
  final result = StringBuffer();

  for (int i = 0; i < digits.length; i++) {
    result.write(digits[i]);

    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) {
      result.write(',');
    }
  }

  return result.toString();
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

  factory MonthlyExpense.fromFirestore(String id, Map<String, dynamic> data) {
    final timestamp = data['createdAt'];

    return MonthlyExpense(
      id: id,
      description: data['description'] as String? ?? '',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      createdAt: timestamp is Timestamp ? timestamp.toDate() : DateTime.now(),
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

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static String _monthId(DateTime date) {
    return '${date.year}_${date.month.toString().padLeft(2, '0')}';
  }

  static String _userId() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('You must be logged in to access your finances.');
    }

    return user.uid;
  }

  static DocumentReference<Map<String, dynamic>> _monthReference(
    DateTime date,
  ) {
    return _firestore
        .collection('users')
        .doc(_userId())
        .collection('monthly_finances')
        .doc(_monthId(date));
  }

  static Future<MonthlyFinance> load(String userName, DateTime date) async {
    final monthRef = _monthReference(date);

    final monthSnapshot = await monthRef.get();
    final expensesSnapshot = await monthRef.collection('expenses').get();

    final budget = (monthSnapshot.data()?['budget'] as num?)?.toInt() ?? 0;

    final expenses = expensesSnapshot.docs.map((doc) {
      return MonthlyExpense.fromFirestore(doc.id, doc.data());
    }).toList();

    expenses.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return MonthlyFinance(budget: budget, expenses: expenses);
  }

  static Future<bool> saveBudget(
    String userName,
    DateTime date,
    int amount,
  ) async {
    if (amount <= 0) {
      throw ArgumentError('Budget must be greater than zero.');
    }

    await _monthReference(date).set({
      'budget': amount,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return true;
  }

  static Future<bool> deleteBudget(String userName, DateTime date) async {
    await _monthReference(date).update({
      'budget': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return true;
  }

  static Future<bool> addExpense(
    String userName,
    DateTime date, {
    required String description,
    required int amount,
  }) async {
    final cleanDescription = description.trim();

    if (cleanDescription.isEmpty) {
      throw ArgumentError('Expense description cannot be empty.');
    }

    if (amount <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }

    await _monthReference(date).collection('expenses').add({
      'description': cleanDescription,
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return true;
  }

  static Future<bool> deleteExpense(
    String userName,
    DateTime date,
    String expenseId,
  ) async {
    final expenseRef = _monthReference(
      date,
    ).collection('expenses').doc(expenseId);

    final expenseSnapshot = await expenseRef.get();

    if (!expenseSnapshot.exists) {
      return false;
    }

    await expenseRef.delete();

    return true;
  }
}
