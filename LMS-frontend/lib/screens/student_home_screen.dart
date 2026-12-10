/*
 * FILE: student_home_screen.dart
 * PURPOSE: Preserves the existing `RoleHomeScreen` wiring while delegating the
 *          full Monochrome Liquid Glass student workspace to the canonical
 *          `CoursesDashboardScreen`.
 * INPUT: Authenticated student `UserProfile`.
 * PROCESS: Returns `CoursesDashboardScreen` directly.
 * OUTPUT: Exposes `StudentHomeScreen` as a thin compatibility wrapper.
 */

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import 'courses_dashboard_screen.dart';

class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    return CoursesDashboardScreen(user: user);
  }
}
