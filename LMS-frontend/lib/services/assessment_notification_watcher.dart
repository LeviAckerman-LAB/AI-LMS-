/*
 * FILE: assessment_notification_watcher.dart
 * PURPOSE: Realtime watcher that raises Messenger-style heads-up alerts for
 *          newly published assessments and assessment submissions/results.
 * INPUT: Signed-in `UserProfile`, optional dashboard course map, and a tap
 *        callback that opens the Assessments tab.
 * PROCESS: Subscribes to Supabase `postgres_changes` on `public.exams`
 *          (INSERT/UPDATE with `is_published = true`) and `public.exam_attempts`,
 *          filters by enrolled/taught courses, deduplicates notified ids in
 *          `shared_preferences`, and falls back to lightweight Supabase checks
 *          whenever a dashboard refreshes.
 * OUTPUT: Exposes `AssessmentNotificationWatcher.instance` with
 *         `start(...)`, `refresh(...)`, and `stop()`.
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../models/user_profile.dart';
import 'app_notification_service.dart';

class AssessmentNotificationWatcher {
  AssessmentNotificationWatcher._();

  static final AssessmentNotificationWatcher instance =
      AssessmentNotificationWatcher._();

  static const String _notifiedPreferenceKey = 'notified_assessment_ids';
  static const int _maxStoredIds = 500;

  final Set<String> _notifiedIds = <String>{};
  final Set<String> _courseIds = <String>{};
  final Map<String, String> _courseTitles = <String, String>{};
  final Map<String, String> _examTitles = <String, String>{};
  final List<RealtimeChannel> _channels = <RealtimeChannel>[];

  UserProfile? _user;
  String? _primedUserId;
  bool _notifiedLoaded = false;
  void Function()? _onOpenAssessments;

  SupabaseClient? _clientOrNull() {
    if (!SupabaseConfig.isReady) {
      return null;
    }
    try {
      return Supabase.instance.client;
    } catch (error) {
      debugPrint('Supabase client unavailable for assessments: $error');
      return null;
    }
  }

  Future<void> start({
    required UserProfile user,
    Map<String, String>? courses,
    void Function()? onOpenAssessments,
  }) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }

    final bool sameUser = _user?.id == user.id;
    _user = user;
    _onOpenAssessments = onOpenAssessments;

    if (sameUser && _channels.isNotEmpty) {
      if (courses != null && courses.isNotEmpty) {
        await refresh(courses: courses);
      }
      return;
    }

    await _stopChannels();
    await _ensureNotifiedLoaded();
    _courseIds.clear();
    _courseTitles.clear();
    _examTitles.clear();
    if (courses != null && courses.isNotEmpty) {
      _applyCourses(courses);
    }

    await refresh(courses: courses);
    await _subscribe();
  }

  Future<void> refresh({Map<String, String>? courses}) async {
    final UserProfile? user = _user;
    final SupabaseClient? client = _clientOrNull();
    if (user == null || client == null) {
      return;
    }

    try {
      await _ensureNotifiedLoaded();
      if (courses != null) {
        _courseIds.clear();
        _courseTitles.clear();
        _examTitles.clear();
        _applyCourses(courses);
      }
      if (_courseIds.isEmpty) {
        await _loadCourseIds(client, user);
      }
      if (_courseIds.isNotEmpty) {
        await _loadExamCatalog(client);
      }

      final bool priming = _primedUserId != user.id;
      if (user.isTeacher) {
        await _checkTeacherSubmissions(client, priming: priming);
      } else {
        await _checkPublishedExams(client, priming: priming);
        await _checkStudentGrades(client, user, priming: priming);
      }
      _primedUserId = user.id;
    } catch (error) {
      debugPrint('Assessment notification refresh failed: $error');
    }
  }

  Future<void> stop() async {
    _user = null;
    _onOpenAssessments = null;
    _courseIds.clear();
    _courseTitles.clear();
    _examTitles.clear();
    await _stopChannels();
  }

  void _applyCourses(Map<String, String> courses) {
    courses.forEach((String id, String title) {
      final String trimmedId = id.trim();
      if (trimmedId.isEmpty) {
        return;
      }
      _courseIds.add(trimmedId);
      final String trimmedTitle = title.trim();
      if (trimmedTitle.isNotEmpty) {
        _courseTitles[trimmedId] = trimmedTitle;
      }
    });
  }

  Future<void> _loadCourseIds(
    SupabaseClient client,
    UserProfile user,
  ) async {
    if (user.isTeacher) {
      final dynamic response = await client
          .from('courses')
          .select('id,title')
          .eq('teacher_id', user.id);
      _collectCourses(response);
      return;
    }

    final dynamic response = await client
        .from('enrollments')
        .select('course_id')
        .eq('student_id', user.id);
    for (final Map<String, dynamic> row in _asRows(response)) {
      final String courseId = _readString(row['course_id']);
      if (courseId.isNotEmpty) {
        _courseIds.add(courseId);
      }
    }
    if (_courseIds.isEmpty) {
      return;
    }
    final dynamic coursesResponse = await client
        .from('courses')
        .select('id,title')
        .inFilter('id', _courseIds.toList());
    _collectCourses(coursesResponse);
  }

  void _collectCourses(dynamic response) {
    for (final Map<String, dynamic> row in _asRows(response)) {
      final String id = _readString(row['id']);
      if (id.isEmpty) {
        continue;
      }
      _courseIds.add(id);
      final String title = _readString(row['title']);
      if (title.isNotEmpty) {
        _courseTitles[id] = title;
      }
    }
  }

  Future<void> _loadExamCatalog(SupabaseClient client) async {
    if (_courseIds.isEmpty) {
      return;
    }
    final dynamic response = await client
        .from('exams')
        .select('id,title,course_id')
        .inFilter('course_id', _courseIds.toList())
        .limit(300);
    for (final Map<String, dynamic> row in _asRows(response)) {
      final String id = _readString(row['id']);
      if (id.isEmpty) {
        continue;
      }
      final String title = _readString(row['title']);
      if (title.isNotEmpty) {
        _examTitles[id] = title;
      }
    }
  }

  Future<void> _checkPublishedExams(
    SupabaseClient client, {
    required bool priming,
  }) async {
    if (_courseIds.isEmpty) {
      return;
    }
    final dynamic response = await client
        .from('exams')
        .select()
        .inFilter('course_id', _courseIds.toList())
        .limit(100);
    for (final Map<String, dynamic> row in _asRows(response)) {
      await _handleExamRecord(row, priming: priming);
    }
  }

  Future<void> _checkStudentGrades(
    SupabaseClient client,
    UserProfile user, {
    required bool priming,
  }) async {
    final dynamic response = await client
        .from('exam_attempts')
        .select()
        .eq('student_id', user.id)
        .limit(100);
    for (final Map<String, dynamic> row in _asRows(response)) {
      await _handleStudentAttemptRecord(row, priming: priming);
    }
  }

  Future<void> _checkTeacherSubmissions(
    SupabaseClient client, {
    required bool priming,
  }) async {
    if (_examTitles.isEmpty) {
      return;
    }
    final List<String> examIds = _examTitles.keys.take(100).toList();
    final dynamic response = await client
        .from('exam_attempts')
        .select()
        .inFilter('exam_id', examIds)
        .limit(200);
    for (final Map<String, dynamic> row in _asRows(response)) {
      await _handleTeacherAttemptRecord(row, priming: priming);
    }
  }

  Future<void> _handleExamRecord(
    Map<String, dynamic> record, {
    bool priming = false,
  }) async {
    final UserProfile? user = _user;
    if (user == null || user.isTeacher || !_isPublished(record)) {
      return;
    }

    final String examId = _readString(record['id']);
    if (examId.isEmpty) {
      return;
    }
    final String courseId = _readString(record['course_id']);
    if (_courseIds.isEmpty || !_courseIds.contains(courseId)) {
      return;
    }

    final String title = _readString(record['title']);
    final String safeTitle = title.isEmpty ? 'Untitled assessment' : title;
    _examTitles[examId] = safeTitle;
    final String notificationTitle =
        _courseTitles[courseId] ?? 'New Assessment Sent';

    await _notifyOnce(
      'exam:$examId',
      title: notificationTitle,
      body: '$safeTitle is now available',
      category: 'assessment',
      silent: priming,
      onTap: _onOpenAssessments,
    );
  }

  Future<void> _handleStudentAttemptRecord(
    Map<String, dynamic> record, {
    bool priming = false,
  }) async {
    final UserProfile? user = _user;
    if (user == null || user.isTeacher) {
      return;
    }
    if (_readString(record['student_id']) != user.id) {
      return;
    }
    final String status = _readString(record['status']).toLowerCase();
    if (status != 'graded') {
      return;
    }
    final String attemptId = _readString(record['id']);
    if (attemptId.isEmpty) {
      return;
    }
    final String examId = _readString(record['exam_id']);
    final String title = _examTitles[examId] ?? 'Assessment';
    await _notifyOnce(
      'graded:$attemptId',
      title: 'Assessment Graded',
      body: '$title has been graded',
      category: 'grade',
      silent: priming,
      onTap: _onOpenAssessments,
    );
  }

  Future<void> _handleTeacherAttemptRecord(
    Map<String, dynamic> record, {
    bool priming = false,
  }) async {
    final UserProfile? user = _user;
    if (user == null || !user.isTeacher) {
      return;
    }
    final String status = _readString(record['status']).toLowerCase();
    if (status != 'submitted') {
      return;
    }
    final String attemptId = _readString(record['id']);
    if (attemptId.isEmpty) {
      return;
    }
    final String examId = _readString(record['exam_id']);
    final String? title = _examTitles[examId];
    if (title == null || title.isEmpty) {
      return;
    }
    await _notifyOnce(
      'submission:$attemptId',
      title: 'New Assessment Submission',
      body: '$title has a new submission',
      category: 'submission',
      silent: priming,
      onTap: _onOpenAssessments,
    );
  }

  Future<void> _notifyOnce(
    String key, {
    required String title,
    required String body,
    required String category,
    bool silent = false,
    VoidCallback? onTap,
  }) async {
    final bool isNew = _notifiedIds.add(key);
    if (!isNew) {
      return;
    }
    unawaited(_persistNotifiedIds());
    if (silent) {
      return;
    }
    AppNotificationService.instance.showHeadsUpNotification(
      id: key,
      title: title,
      body: body,
      category: category,
      onTap: onTap,
    );
  }

  Future<void> _subscribe() async {
    final UserProfile? user = _user;
    final SupabaseClient? client = _clientOrNull();
    if (user == null || client == null) {
      return;
    }

    await _stopChannels();
    try {
      if (user.isTeacher) {
        final RealtimeChannel attempts = client.channel(
          'lms-assessment-attempts-${user.id}',
        );
        attempts.onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'exam_attempts',
          callback: (PostgresChangePayload payload) {
            unawaited(_handleTeacherAttemptRecord(payload.newRecord));
          },
        );
        attempts.onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'exam_attempts',
          callback: (PostgresChangePayload payload) {
            unawaited(_handleTeacherAttemptRecord(payload.newRecord));
          },
        );
        _channels.add(attempts);
      } else {
        final RealtimeChannel exams = client.channel(
          'lms-assessment-exams-${user.id}',
        );
        exams.onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'exams',
          filter: const PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'is_published',
            value: true,
          ),
          callback: (PostgresChangePayload payload) {
            unawaited(_handleExamRecord(payload.newRecord));
          },
        );
        exams.onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'exams',
          filter: const PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'is_published',
            value: true,
          ),
          callback: (PostgresChangePayload payload) {
            unawaited(_handleExamRecord(payload.newRecord));
          },
        );
        _channels.add(exams);

        final RealtimeChannel attempts = client.channel(
          'lms-assessment-grades-${user.id}',
        );
        attempts.onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'exam_attempts',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'student_id',
            value: user.id,
          ),
          callback: (PostgresChangePayload payload) {
            unawaited(_handleStudentAttemptRecord(payload.newRecord));
          },
        );
        _channels.add(attempts);
      }

      for (final RealtimeChannel channel in _channels) {
        channel.subscribe((RealtimeSubscribeStatus status, Object? error) {
          if (status == RealtimeSubscribeStatus.channelError) {
            debugPrint('Assessment channel error: $error');
          }
        });
      }
    } catch (error) {
      debugPrint('Unable to subscribe to assessment updates: $error');
    }
  }

  Future<void> _stopChannels() async {
    final List<RealtimeChannel> channels =
        List<RealtimeChannel>.of(_channels);
    _channels.clear();
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }
    for (final RealtimeChannel channel in channels) {
      try {
        await client.removeChannel(channel);
      } catch (error) {
        debugPrint('Unable to remove assessment channel: $error');
      }
    }
  }

  Future<void> _ensureNotifiedLoaded() async {
    if (_notifiedLoaded) {
      return;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String>? stored =
          prefs.getStringList(_notifiedPreferenceKey);
      if (stored != null) {
        _notifiedIds.addAll(stored);
      }
      _notifiedLoaded = true;
    } catch (error) {
      debugPrint('Unable to load notified assessments: $error');
    }
  }

  Future<void> _persistNotifiedIds() async {
    try {
      while (_notifiedIds.length > _maxStoredIds) {
        _notifiedIds.remove(_notifiedIds.first);
      }
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _notifiedPreferenceKey,
        _notifiedIds.toList(),
      );
    } catch (error) {
      debugPrint('Unable to persist notified assessments: $error');
    }
  }

  bool _isPublished(Map<String, dynamic> record) {
    final dynamic rawFlag = record['is_published'];
    if (rawFlag is bool) {
      if (rawFlag) {
        return true;
      }
    } else if (rawFlag != null) {
      final String flag = rawFlag.toString().trim().toLowerCase();
      if (flag == 'true' || flag == '1') {
        return true;
      }
    }
    final String status = _readString(record['status']).toLowerCase();
    return status == 'published' || status == 'open';
  }

  List<Map<String, dynamic>> _asRows(dynamic response) {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    if (response is List) {
      for (final dynamic item in response) {
        if (item is Map) {
          rows.add(Map<String, dynamic>.from(item));
        }
      }
    } else if (response is Map) {
      rows.add(Map<String, dynamic>.from(response));
    }
    return rows;
  }

  String _readString(dynamic value) {
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }
}
