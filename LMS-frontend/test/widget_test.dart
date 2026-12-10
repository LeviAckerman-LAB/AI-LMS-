import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_lms/main.dart';
import 'package:ai_lms/screens/login_screen.dart';
import 'package:ai_lms/theme/app_theme.dart';

void main() {
  testWidgets('App boots with the branded splash screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AiLmsApp());
    expect(find.text('AI-LMS'), findsOneWidget);
    expect(find.text('E D U A I'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Login screen renders the sign in experience', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in to continue'), findsOneWidget);
  });
}
