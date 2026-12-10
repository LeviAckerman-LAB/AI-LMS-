import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ai_lms/models/course.dart';
import 'package:ai_lms/models/exam_question.dart';
import 'package:ai_lms/models/user_profile.dart';
import 'package:ai_lms/screens/ai_quiz_screen.dart';
import 'package:ai_lms/screens/login_screen.dart';
import 'package:ai_lms/screens/role_home_screen.dart';
import 'package:ai_lms/theme/app_theme.dart';
import 'package:ai_lms/theme/theme_controller.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeController.instance.setThemeMode(ThemeMode.light);
  });

  void useMobileSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('Login screen hides demo preview and supports theme toggle', (
    WidgetTester tester,
  ) async {
    useMobileSize(tester);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Explore demo workspace'), findsNothing);
    expect(find.byTooltip('Dark mode'), findsOneWidget);

    await tester.tap(find.byTooltip('Dark mode'));
    await tester.pump();
    expect(ThemeController.instance.isDark, isTrue);
  });

  testWidgets('RoleHomeScreen routes teacher vs student workspaces', (
    WidgetTester tester,
  ) async {
    const UserProfile teacher = UserProfile(
      id: 'teacher-1',
      email: 'faculty@university.edu',
      fullName: 'Dr. Jordan Lee',
      role: 'teacher',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const RoleHomeScreen(user: teacher),
      ),
    );
    await tester.pump();

    expect(find.text('Faculty Courses'), findsOneWidget);
    expect(find.text('Teach and assess'), findsOneWidget);
  });

  testWidgets('Quiz flow answers a question and advances to result', (
    WidgetTester tester,
  ) async {
    useMobileSize(tester);
    const UserProfile student = UserProfile(
      id: 'student-1',
      email: 'student@university.edu',
      fullName: 'Sam Patel',
      role: 'student',
    );
    const Course course = Course(
      id: 'course-1',
      title: 'Linear Algebra',
      description: 'Vector spaces and eigenvalues.',
      teacherId: 'teacher-1',
    );
    const GeneratedExam exam = GeneratedExam(
      examId: 'exam-1',
      courseId: 'course-1',
      lectureId: 'lecture-1',
      title: 'Module 1 Check',
      difficulty: 'Medium',
      questions: <ExamQuestion>[
        ExamQuestion(
          id: 'q1',
          questionText: 'What is the determinant of the 2x2 identity matrix?',
          options: <QuizOption>[
            QuizOption(letter: 'A', text: '0'),
            QuizOption(letter: 'B', text: '1'),
            QuizOption(letter: 'C', text: '2'),
            QuizOption(letter: 'D', text: '-1'),
          ],
          correctOption: 'B',
          explanation: 'The identity matrix preserves area with determinant 1.',
          points: 1,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const AiQuizScreen(exam: exam, course: course, user: student),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Question 1 of 1'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish Exam'));
    await tester.pumpAndSettle();

    expect(find.text('EXAM COMPLETE'), findsOneWidget);
    expect(find.text('Back to Course'), findsOneWidget);
  });
}
