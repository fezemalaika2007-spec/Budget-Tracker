import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('shows registration screen initially', (WidgetTester tester) async {
    await tester.pumpWidget(const BudgetTrackerApp());

    expect(find.text('Create Account'), findsWidgets);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('I accept the terms and conditions'), findsNothing);
  });

  testWidgets('switches to login screen', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    await tester.pumpWidget(const BudgetTrackerApp());

    final loginButton = find.text('Login').last;
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pump();

    expect(find.text('Welcome Back!'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('login screen fits a narrow layout', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    await tester.pumpWidget(const BudgetTrackerApp());

    final loginButton = find.text('Login').last;
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}
