import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import 'student_home_screen.dart';
import 'teacher_dashboard_screen.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    if (user.isTeacher) {
      return TeacherDashboardScreen(user: user);
    }
    return StudentHomeScreen(user: user);
  }
}
