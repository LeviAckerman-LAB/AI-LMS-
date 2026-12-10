import 'package:flutter/material.dart';

import '../models/course.dart';
import '../theme/app_theme.dart';

class CourseVisuals {
  CourseVisuals._();

  static int indexFor(Course course) {
    if (course.id.trim().isEmpty) {
      return 0;
    }
    int total = 0;
    for (final int codeUnit in course.id.codeUnits) {
      total = total + codeUnit;
    }
    return total % AppColors.courseGradients.length;
  }

  static List<Color> gradientFor(Course course) {
    final int index = indexFor(course);
    return AppColors.courseGradients[index];
  }

  static IconData iconFor(Course course) {
    final int index = indexFor(course);
    return AppColors.courseIcons[index];
  }

  static Color accentFor(Course course) {
    final List<Color> gradient = gradientFor(course);
    return gradient[1];
  }
}
