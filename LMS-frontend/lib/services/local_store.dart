import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalStore {
  LocalStore._();

  static String _enrolledKey(String userId) {
    return 'ai_lms_enrolled_courses_$userId';
  }

  static String _progressKey(String userId) {
    return 'ai_lms_course_progress_$userId';
  }

  static String _recentKey(String userId) {
    return 'ai_lms_recent_course_$userId';
  }

  static Future<Set<String>> loadEnrolledCourseIds(String userId) async {
    final Set<String> result = <String>{};
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String>? raw = prefs.getStringList(_enrolledKey(userId));
      if (raw != null) {
        for (final String item in raw) {
          if (item.trim().isNotEmpty) {
            result.add(item);
          }
        }
      }
    } catch (error) {
      return result;
    }
    return result;
  }

  static Future<void> addEnrolledCourse(String userId, String courseId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> current = <String>[];
      final List<String>? raw = prefs.getStringList(_enrolledKey(userId));
      if (raw != null) {
        current.addAll(raw);
      }
      bool alreadyThere = false;
      for (final String item in current) {
        if (item == courseId) {
          alreadyThere = true;
          break;
        }
      }
      if (!alreadyThere) {
        current.add(courseId);
        await prefs.setStringList(_enrolledKey(userId), current);
      }
    } catch (error) {
      return;
    }
  }

  static Future<Map<String, int>> loadProgress(String userId) async {
    final Map<String, int> result = <String, int>{};
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_progressKey(userId));
      if (raw == null) {
        return result;
      }
      if (raw.trim().isEmpty) {
        return result;
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map) {
        decoded.forEach((dynamic key, dynamic value) {
          int progress = 0;
          if (value is int) {
            progress = value;
          } else if (value is num) {
            progress = value.toInt();
          } else if (value is String) {
            final int? parsed = int.tryParse(value);
            if (parsed != null) {
              progress = parsed;
            }
          }
          if (progress < 0) {
            progress = 0;
          }
          if (progress > 100) {
            progress = 100;
          }
          result[key.toString()] = progress;
        });
      }
    } catch (error) {
      return result;
    }
    return result;
  }

  static Future<int> loadCourseProgress(String userId, String courseId) async {
    final Map<String, int> progressMap = await loadProgress(userId);
    final int? value = progressMap[courseId];
    if (value == null) {
      return 0;
    } else {
      return value;
    }
  }

  static Future<void> saveCourseProgress(
    String userId,
    String courseId,
    int progress,
  ) async {
    int safeProgress = progress;
    if (safeProgress < 0) {
      safeProgress = 0;
    }
    if (safeProgress > 100) {
      safeProgress = 100;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, int> progressMap = await loadProgress(userId);
      progressMap[courseId] = safeProgress;
      final String encoded = jsonEncode(progressMap);
      await prefs.setString(_progressKey(userId), encoded);
    } catch (error) {
      return;
    }
  }

  static Future<void> recordQuizCompletion(
    String userId,
    String courseId,
    int scorePercentage,
  ) async {
    final int current = await loadCourseProgress(userId, courseId);
    int increment = 8;
    if (scorePercentage >= 80) {
      increment = 15;
    }
    if (scorePercentage >= 95) {
      increment = 20;
    }
    int next = current + increment;
    if (next > 100) {
      next = 100;
    }
    await saveCourseProgress(userId, courseId, next);
  }

  static Future<void> saveRecentCourse(String userId, String courseId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_recentKey(userId), courseId);
    } catch (error) {
      return;
    }
  }

  static Future<String?> loadRecentCourse(String userId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getString(_recentKey(userId));
    } catch (error) {
      return null;
    }
  }
}
