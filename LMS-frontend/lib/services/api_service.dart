/*
 * FILE: api_service.dart
 * PURPOSE: Provides authenticated HTTP client methods communicating with the
 *          FastAPI LMS backend (`http://127.0.0.1:8001` / `ApiConfig.baseUrl`).
 * INPUT: User credentials, course/lecture payloads, exam attempts, and
 *        persisted access tokens from `FlutterSecureStorage`.
 * PROCESS: Attaches bearer tokens, handles timeouts/retries/error mapping,
 *          and parses JSON into typed domain models.
 * OUTPUT: Exposes `ApiService.instance` methods returning domain models or
 *         throwing `ApiException`.
 */

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/api_config.dart';
import '../core/file_type_utils.dart';
import '../core/json_utils.dart';
import '../core/supabase_config.dart';
import '../models/course.dart';
import '../models/enrollment.dart';
import '../models/exam_lifecycle.dart';
import '../models/exam_question.dart';
import '../models/lecture.dart';
import '../models/user_profile.dart';
import 'api_exception.dart';

class RegistrationResult {
  const RegistrationResult({
    required this.message,
    required this.needsEmailConfirmation,
  });

  final String message;
  final bool needsEmailConfirmation;
}

class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  static const String _accessTokenKey = 'ai_lms_access_token';
  static const String _refreshTokenKey = 'ai_lms_refresh_token';
  static const String _userKey = 'ai_lms_user_profile';

  final http.Client _client = http.Client();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String? _accessToken;
  UserProfile? _currentUser;

  UserProfile? get currentUser {
    return _currentUser;
  }

  Future<UserProfile?> restoreSession() async {
    String? token;
    String? refreshToken;
    try {
      token = await _storage.read(key: _accessTokenKey);
      refreshToken = await _storage.read(key: _refreshTokenKey);
    } catch (error) {
      token = null;
      refreshToken = null;
    }
    if (token == null || token.trim().isEmpty) {
      _accessToken = null;
      return null;
    }
    _accessToken = token;
    await _syncSupabaseSession(token, refreshToken ?? '');
    try {
      final UserProfile profile = await fetchMe();
      return profile;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await clearSession();
        return null;
      }
      rethrow;
    }
  }

  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    final http.Response response = await _send(
      '/auth/login',
      method: 'POST',
      requiresAuth: false,
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );

    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    final Map<String, dynamic> data = JsonUtils.readMap(decoded);
    String accessToken = JsonUtils.readString(data['access_token']);
    if (accessToken.trim().isEmpty) {
      accessToken = JsonUtils.readString(data['token']);
    }
    if (accessToken.trim().isEmpty) {
      throw const ApiException(
        'The server did not return an access token. Please try again.',
      );
    }
    final String refreshToken = JsonUtils.readString(data['refresh_token']);
    _accessToken = accessToken;
    await _persistTokens(accessToken, refreshToken);
    await _syncSupabaseSession(accessToken, refreshToken);

    UserProfile loginUser = UserProfile.fromJson(
      JsonUtils.readMap(data['user']),
    );
    if (loginUser.id.trim().isEmpty) {
      loginUser = loginUser.copyWith(email: email.trim());
    }
    _currentUser = loginUser;

    try {
      final UserProfile profile = await fetchMe();
      _currentUser = profile;
      return profile;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await clearSession();
        rethrow;
      }
      await _saveUser(loginUser);
      return loginUser;
    }
  }

  Future<RegistrationResult> registerStudent({
    required String fullName,
    required String email,
    required String password,
    String role = 'student',
  }) async {
    final http.Response response = await _send(
      '/auth/register',
      method: 'POST',
      requiresAuth: false,
      body: <String, dynamic>{
        'full_name': fullName.trim(),
        'email': email.trim(),
        'password': password,
        'role': role,
      },
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      final dynamic decoded = _decodeJson(response);
      final Map<String, dynamic> data = JsonUtils.readMap(decoded);
      String message = JsonUtils.readString(data['message']);
      if (message.trim().isEmpty) {
        message = 'Registration successful. You can now sign in.';
      }
      bool needsConfirmation = JsonUtils.readBool(
        data['needs_email_confirmation'],
      );
      if (!needsConfirmation) {
        needsConfirmation = JsonUtils.readBool(data['needs_confirmation']);
      }
      return RegistrationResult(
        message: message,
        needsEmailConfirmation: needsConfirmation,
      );
    }

    throw _errorFromResponse(response);
  }

  Future<String> requestPasswordReset(
    String email, {
    String? redirectTo,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'email': email.trim(),
    };
    if (redirectTo != null && redirectTo.trim().isNotEmpty) {
      body['redirect_to'] = redirectTo.trim();
    }

    final http.Response response = await _send(
      '/auth/forgot-password',
      method: 'POST',
      requiresAuth: false,
      body: body,
    );

    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    final Map<String, dynamic> data = JsonUtils.readMap(decoded);
    String message = JsonUtils.readString(data['message']);
    if (message.trim().isEmpty) {
      message =
          'If an account exists for this email, a password reset link has been sent.';
    }
    return message;
  }

  Future<String> confirmPasswordReset({
    required String accessToken,
    required String newPassword,
  }) async {
    final http.Response response = await _send(
      '/auth/reset-password',
      method: 'POST',
      requiresAuth: false,
      body: <String, dynamic>{
        'access_token': accessToken,
        'new_password': newPassword,
      },
    );

    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    final Map<String, dynamic> data = JsonUtils.readMap(decoded);
    String message = JsonUtils.readString(data['message']);
    if (message.trim().isEmpty) {
      message = 'Your password has been updated. You can now sign in.';
    }
    return message;
  }

  Future<UserProfile> fetchMe() async {
    final http.Response response = await _send(
      '/auth/me',
      method: 'GET',
      requiresAuth: true,
    );

    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    final Map<String, dynamic> data = JsonUtils.readMap(decoded);
    final UserProfile profile = UserProfile.fromJson(data);
    if (profile.id.trim().isEmpty) {
      throw const ApiException(
        'Your profile could not be loaded. Please sign in again.',
        statusCode: 401,
      );
    }
    _currentUser = profile;
    await _saveUser(profile);
    return profile;
  }

  Future<void> logout() async {
    try {
      await _send('/auth/logout', method: 'POST', requiresAuth: true);
    } catch (error) {
      await clearSession();
      return;
    }
    await clearSession();
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _currentUser = null;
    try {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);
      await _storage.delete(key: _userKey);
    } catch (error) {
      return;
    }
    await _clearSupabaseSession();
  }

  Future<List<Course>> getCourses() async {
    final http.Response response = await _send(
      '/courses',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    List<dynamic> rows = <dynamic>[];
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map) {
      final Map<String, dynamic> map = JsonUtils.readMap(decoded);
      final dynamic coursesValue = map['courses'];
      final dynamic dataValue = map['data'];
      final dynamic itemsValue = map['items'];
      if (coursesValue is List) {
        rows = coursesValue;
      } else if (dataValue is List) {
        rows = dataValue;
      } else if (itemsValue is List) {
        rows = itemsValue;
      }
    }

    final List<Course> courses = <Course>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        final Course course = Course.fromJson(JsonUtils.readMap(item));
        if (course.id.trim().isNotEmpty) {
          courses.add(course);
        }
      }
    }
    return courses;
  }

  Future<Course> getCourse(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    Map<String, dynamic> data = JsonUtils.readMap(decoded);
    final dynamic courseValue = data['course'];
    if (courseValue is Map) {
      data = JsonUtils.readMap(courseValue);
    }
    return Course.fromJson(data);
  }

  Future<void> enrollInCourse(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId/enroll',
      method: 'POST',
      requiresAuth: true,
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return;
    }
    if (response.statusCode == 409) {
      return;
    }

    throw _errorFromResponse(response);
  }

  Future<List<Lecture>> getLectures(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId/lectures',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    List<dynamic> rows = <dynamic>[];
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map) {
      final Map<String, dynamic> map = JsonUtils.readMap(decoded);
      final dynamic lecturesValue = map['lectures'];
      final dynamic dataValue = map['data'];
      if (lecturesValue is List) {
        rows = lecturesValue;
      } else if (dataValue is List) {
        rows = dataValue;
      }
    }

    final List<Lecture> lectures = <Lecture>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        final Lecture lecture = Lecture.fromJson(JsonUtils.readMap(item));
        if (lecture.id.trim().isNotEmpty) {
          lectures.add(lecture);
        }
      }
    }
    return lectures;
  }

  Future<String> getLectureDownloadUrl(String lectureId) async {
    final http.Response response = await _send(
      '/lectures/$lectureId/download',
      method: 'GET',
      requiresAuth: true,
      timeout: ApiConfig.downloadTimeout,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    final Map<String, dynamic> data = JsonUtils.readMap(decoded);
    String url = JsonUtils.readString(data['signed_url']);
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedURL']);
    }
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedUrl']);
    }
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['download_url']);
    }
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['url']);
    }
    if (url.trim().isEmpty) {
      throw const ApiException(
        'The server did not return a download link for this lecture.',
      );
    }
    return url;
  }

  Future<GeneratedExam> generateExam({
    required String lectureId,
    required int numberOfQuestions,
    required String difficulty,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'number_of_questions': numberOfQuestions,
      'difficulty': difficulty,
    };

    http.Response response = await _send(
      '/lectures/$lectureId/generate-exam',
      method: 'POST',
      requiresAuth: true,
      body: body,
      timeout: ApiConfig.generationTimeout,
    );

    if (response.statusCode == 404 || response.statusCode == 405) {
      final Map<String, dynamic> alternativeBody = <String, dynamic>{
        'lecture_id': lectureId,
        'number_of_questions': numberOfQuestions,
        'difficulty': difficulty,
      };
      response = await _send(
        '/exams/generate',
        method: 'POST',
        requiresAuth: true,
        body: alternativeBody,
        timeout: ApiConfig.generationTimeout,
      );
    }

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    Map<String, dynamic> data = JsonUtils.readMap(decoded);
    final dynamic examValue = data['exam'];
    if (examValue is Map) {
      data = JsonUtils.readMap(examValue);
    } else {
      final dynamic dataValue = data['data'];
      if (dataValue is Map) {
        data = JsonUtils.readMap(dataValue);
      }
    }

    GeneratedExam exam = GeneratedExam.fromJson(data);

    if (exam.questions.isEmpty && exam.examId.trim().isNotEmpty) {
      final List<ExamQuestion> fetched = await getExamQuestions(exam.examId);
      if (fetched.isNotEmpty) {
        exam = GeneratedExam(
          examId: exam.examId,
          courseId: exam.courseId,
          lectureId: exam.lectureId,
          title: exam.title,
          difficulty: exam.difficulty,
          questions: fetched,
          status: exam.status,
        );
      }
    }

    if (exam.questions.isEmpty) {
      throw const ApiException(
        'The AI did not return any questions. Please try generating the exam again.',
      );
    }
    return exam;
  }

  Future<List<ExamQuestion>> getExamQuestions(String examId) async {
    final http.Response response = await _send(
      '/exams/$examId/questions',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode == 404) {
      return <ExamQuestion>[];
    }
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    List<dynamic> rows = <dynamic>[];
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map) {
      final Map<String, dynamic> map = JsonUtils.readMap(decoded);
      final dynamic questionsValue = map['questions'];
      final dynamic dataValue = map['data'];
      if (questionsValue is List) {
        rows = questionsValue;
      } else if (dataValue is List) {
        rows = dataValue;
      }
    }

    final List<ExamQuestion> questions = <ExamQuestion>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        questions.add(ExamQuestion.fromJson(JsonUtils.readMap(item)));
      }
    }
    return questions;
  }

  Future<List<Course>> getMyCourses() async {
    final http.Response response = await _send(
      '/my-courses',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final List<dynamic> rows = _readRows(
      _decodeJson(response),
      const <String>['courses', 'data', 'items'],
    );
    final List<Course> courses = <Course>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        final Course course = Course.fromJson(JsonUtils.readMap(item));
        if (course.id.trim().isNotEmpty) {
          courses.add(course);
        }
      }
    }
    return courses;
  }

  Future<Course> createCourse({
    required String title,
    required String description,
  }) async {
    final http.Response response = await _send(
      '/courses',
      method: 'POST',
      requiresAuth: true,
      body: <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
      },
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final dynamic decoded = _decodeJson(response);
    Map<String, dynamic> data = JsonUtils.readMap(decoded);
    final dynamic courseValue = data['course'];
    if (courseValue is Map) {
      data = JsonUtils.readMap(courseValue);
    }
    return Course.fromJson(data);
  }

  Future<Course> updateCourse(
    String courseId, {
    required String title,
    required String description,
  }) async {
    final http.Response response = await _send(
      '/courses/$courseId',
      method: 'PUT',
      requiresAuth: true,
      body: <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
      },
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return Course.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<void> deleteCourse(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId',
      method: 'DELETE',
      requiresAuth: true,
    );
    if (response.statusCode != 204 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
  }

  Future<Course> joinCourseByCode(String code) async {
    final http.Response response = await _send(
      '/enrollments/join',
      method: 'POST',
      requiresAuth: true,
      body: <String, dynamic>{'code': code.trim()},
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final Map<String, dynamic> data = JsonUtils.readMap(
      _decodeJson(response),
    );
    final dynamic courseValue = data['course'];
    if (courseValue is Map) {
      return Course.fromJson(
        JsonUtils.readMap(courseValue),
      ).copyWith(isEnrolled: true);
    }
    throw const ApiException(
      'The course was joined but its details could not be read.',
    );
  }

  Future<EnrollmentCodeStatus> getEnrollmentCodeStatus(
    String courseId,
  ) async {
    final http.Response response = await _send(
      '/courses/$courseId/enrollment-code',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return EnrollmentCodeStatus.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<EnrollmentCode> createEnrollmentCode(
    String courseId, {
    bool isOpen = true,
    DateTime? expiresAt,
    int? maxStudents,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'is_open': isOpen,
      'expires_at': expiresAt?.toUtc().toIso8601String(),
      'max_students': maxStudents,
    };
    final http.Response response = await _send(
      '/courses/$courseId/enrollment-code',
      method: 'POST',
      requiresAuth: true,
      body: body,
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return EnrollmentCode.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<EnrollmentCodeStatus> updateEnrollmentCodeSettings(
    String courseId, {
    required bool isOpen,
    DateTime? expiresAt,
    int? maxStudents,
  }) async {
    final http.Response response = await _send(
      '/courses/$courseId/enrollment-code',
      method: 'PUT',
      requiresAuth: true,
      body: <String, dynamic>{
        'is_open': isOpen,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'max_students': maxStudents,
      },
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return EnrollmentCodeStatus.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<List<EnrolledStudent>> getEnrolledStudents(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId/students',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final List<dynamic> rows = _readRows(
      _decodeJson(response),
      const <String>['students', 'data', 'items'],
    );
    final List<EnrolledStudent> students = <EnrolledStudent>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        students.add(
          EnrolledStudent.fromJson(JsonUtils.readMap(item)),
        );
      }
    }
    return students;
  }

  Future<List<ExamSummary>> getCourseExams(String courseId) async {
    final http.Response response = await _send(
      '/courses/$courseId/exams',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final List<dynamic> rows = _readRows(
      _decodeJson(response),
      const <String>['exams', 'data', 'items'],
    );
    final List<ExamSummary> exams = <ExamSummary>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        exams.add(ExamSummary.fromJson(JsonUtils.readMap(item)));
      }
    }
    return exams;
  }

  Future<List<ExamSummary>> getCourseAssessments(String courseId) {
    return getCourseExams(courseId);
  }

  Future<ExamSummary> uploadAssessment({
    required String courseId,
    required String title,
    required String assessmentType,
    required int timeLimitMinutes,
    required String instructions,
    required String fileName,
    required List<int> bytes,
    String? availableFrom,
    String? dueAt,
    bool isPublished = true,
    String? mimeType,
  }) async {
    final Map<String, String> fields = <String, String>{
      'title': title.trim(),
      'assessment_type': assessmentType.trim(),
      'time_limit_minutes': timeLimitMinutes.toString(),
      'instructions': instructions.trim(),
      'is_published': isPublished ? 'true' : 'false',
    };
    if (availableFrom != null && availableFrom.trim().isNotEmpty) {
      fields['available_from'] = availableFrom.trim();
    }
    if (dueAt != null && dueAt.trim().isNotEmpty) {
      fields['due_at'] = dueAt.trim();
    }

    final http.Response response = await _sendMultipart(
      path: '/courses/$courseId/assessments/upload',
      fields: fields,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    return ExamSummary.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<ExamSummary> updateAssessmentSchedule({
    required String assessmentId,
    String? title,
    String? assessmentType,
    int? timeLimitMinutes,
    String? availableFrom,
    String? dueAt,
    String? instructions,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};
    if (title != null) {
      body['title'] = title.trim();
    }
    if (assessmentType != null) {
      body['assessment_type'] = assessmentType.trim();
    }
    if (timeLimitMinutes != null) {
      body['time_limit_minutes'] = timeLimitMinutes;
    }
    if (availableFrom != null) {
      body['available_from'] = availableFrom.trim();
    }
    if (dueAt != null) {
      body['due_at'] = dueAt.trim();
    }
    if (instructions != null) {
      body['instructions'] = instructions.trim();
    }

    final http.Response response = await _send(
      '/assessments/$assessmentId/schedule',
      method: 'PUT',
      requiresAuth: true,
      body: body,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return ExamSummary.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<ExamSummary> updateExamStatus(
    String examId,
    String status,
  ) async {
    final http.Response response = await _send(
      '/exams/$examId/status',
      method: 'PUT',
      requiresAuth: true,
      body: <String, dynamic>{'status': status},
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return ExamSummary.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<void> deleteExam(String examId) async {
    final http.Response response = await _send(
      '/exams/$examId',
      method: 'DELETE',
      requiresAuth: true,
    );
    if (response.statusCode != 204 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
  }

  Future<String> getAssessmentAttachmentUrl(String examId) async {
    final http.Response response = await _send(
      '/exams/$examId/attachment',
      method: 'GET',
      requiresAuth: true,
      timeout: ApiConfig.downloadTimeout,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final Map<String, dynamic> data = JsonUtils.readMap(
      _decodeJson(response),
    );
    String url = JsonUtils.readString(data['signed_url']);
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedURL']);
    }
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedUrl']);
    }
    if (url.trim().isEmpty) {
      throw const ApiException(
        'The server did not return a download link for this assessment.',
      );
    }
    return url;
  }

  Future<String> getAttemptSubmissionUrl(String attemptId) async {
    final http.Response response = await _send(
      '/attempts/$attemptId/submission',
      method: 'GET',
      requiresAuth: true,
      timeout: ApiConfig.downloadTimeout,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final Map<String, dynamic> data = JsonUtils.readMap(
      _decodeJson(response),
    );
    String url = JsonUtils.readString(data['signed_url']);
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedURL']);
    }
    if (url.trim().isEmpty) {
      url = JsonUtils.readString(data['signedUrl']);
    }
    if (url.trim().isEmpty) {
      throw const ApiException(
        'The server did not return a download link for this submission.',
      );
    }
    return url;
  }

  Future<List<TeacherExamResult>> getExamResults(String examId) async {
    final http.Response response = await _send(
      '/exams/$examId/results',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final List<dynamic> rows = _readRows(
      _decodeJson(response),
      const <String>['results', 'data', 'items'],
    );
    final List<TeacherExamResult> results = <TeacherExamResult>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        results.add(
          TeacherExamResult.fromJson(JsonUtils.readMap(item)),
        );
      }
    }
    return results;
  }

  Future<ExamAttemptStart> startExamAttempt(String examId) async {
    final http.Response response = await _send(
      '/exams/$examId/start',
      method: 'POST',
      requiresAuth: true,
    );
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return ExamAttemptStart.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<ExamAttemptStart> startAssessmentAttempt(String examId) {
    return startExamAttempt(examId);
  }

  Future<void> saveExamAnswers(
    String attemptId,
    Map<String, String> answers,
  ) async {
    if (answers.isEmpty) {
      return;
    }

    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    answers.forEach((String questionId, String selectedOption) {
      rows.add(<String, dynamic>{
        'question_id': questionId,
        'selected_option': selectedOption,
      });
    });

    final http.Response response = await _send(
      '/attempts/$attemptId/answers',
      method: 'POST',
      requiresAuth: true,
      body: <String, dynamic>{'answers': rows},
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw _errorFromResponse(response);
    }
  }

  Future<AttemptResult> submitExamAttempt(String attemptId) async {
    final http.Response response = await _send(
      '/attempts/$attemptId/submit',
      method: 'POST',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return AttemptResult.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<AttemptResult> submitAttemptFile({
    required String attemptId,
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    final http.Response response = await _sendMultipart(
      path: '/attempts/$attemptId/submit-file',
      fields: const <String, String>{},
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw _errorFromResponse(response);
    }

    return AttemptResult.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<AttemptResult> getAttemptResult(String attemptId) async {
    final http.Response response = await _send(
      '/attempts/$attemptId',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return AttemptResult.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<AttemptResult> gradeAttempt({
    required String attemptId,
    required double score,
    required double maxScore,
    String? feedback,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'score': score,
      'max_score': maxScore,
    };
    if (feedback != null && feedback.trim().isNotEmpty) {
      body['feedback'] = feedback.trim();
    }

    final http.Response response = await _send(
      '/attempts/$attemptId/grade',
      method: 'PUT',
      requiresAuth: true,
      body: body,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }
    return AttemptResult.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<List<MyExamResult>> getMyResults() async {
    final http.Response response = await _send(
      '/my-results',
      method: 'GET',
      requiresAuth: true,
    );
    if (response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    final List<dynamic> rows = _readRows(
      _decodeJson(response),
      const <String>['results', 'data', 'items'],
    );
    final List<MyExamResult> results = <MyExamResult>[];
    for (final dynamic item in rows) {
      if (item is Map) {
        results.add(MyExamResult.fromJson(JsonUtils.readMap(item)));
      }
    }
    return results;
  }

  Future<Lecture> createLecture({
    required String courseId,
    required String title,
    required String description,
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    final http.Response response = await _sendMultipart(
      path: '/courses/$courseId/lectures',
      fields: <String, String>{
        'title': title.trim(),
        'description': description.trim(),
      },
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _errorFromResponse(response);
    }

    return Lecture.fromJson(
      JsonUtils.readMap(_decodeJson(response)),
    );
  }

  Future<http.Response> _sendMultipart({
    required String path,
    required Map<String, String> fields,
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    String baseUrl = ApiConfig.baseUrl.trim();
    if (baseUrl.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
    }
    final String token = await _requireAccessToken();

    final String resolvedMimeType =
        (mimeType == null || mimeType.trim().isEmpty)
            ? FileTypeHelper.mimeTypeFor(fileName)
            : mimeType.trim();
    final MediaTypeParts? parts =
        FileTypeHelper.splitMimeType(resolvedMimeType);
    MediaType fileMediaType = MediaType('application', 'octet-stream');
    if (parts != null) {
      fileMediaType = MediaType(parts.type, parts.subtype);
    }

    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl$path'),
    );
    request.headers['Accept'] = 'application/json';
    request.headers['Authorization'] = 'Bearer $token';

    for (final MapEntry<String, String> entry in fields.entries) {
      request.fields[entry.key] = entry.value;
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: fileMediaType,
      ),
    );

    try {
      final http.StreamedResponse streamed = await _client
          .send(request)
          .timeout(ApiConfig.generationTimeout);
      return http.Response.fromStream(streamed);

    } on TimeoutException {
      throw ApiException.timeout();

    } on http.ClientException {
      throw ApiException.network();
    }
  }

  List<dynamic> _readRows(dynamic decoded, List<String> mapKeys) {
    if (decoded is List) {
      return decoded;
    }
    if (decoded is Map) {
      final Map<String, dynamic> map = JsonUtils.readMap(decoded);
      for (final String key in mapKeys) {
        final dynamic value = map[key];
        if (value is List) {
          return value;
        }
      }
    }
    return <dynamic>[];
  }

  Future<String> _requireAccessToken() async {
    String? token = _accessToken;
    if (token == null || token.trim().isEmpty) {
      try {
        token = await _storage.read(key: _accessTokenKey);
      } catch (error) {
        token = null;
      }
      _accessToken = token;
    }
    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }
    return token;
  }

  Future<void> _persistTokens(String accessToken, String refreshToken) async {
    try {
      await _storage.write(key: _accessTokenKey, value: accessToken);
      if (refreshToken.trim().isEmpty) {
        await _storage.delete(key: _refreshTokenKey);
      } else {
        await _storage.write(key: _refreshTokenKey, value: refreshToken);
      }
    } catch (error) {
      return;
    }
  }

  Future<void> _saveUser(UserProfile profile) async {
    try {
      await _storage.write(key: _userKey, value: profile.encode());
    } catch (error) {
      return;
    }
  }

  Future<void> _syncSupabaseSession(
    String accessToken,
    String refreshToken,
  ) async {
    if (!SupabaseConfig.isReady) {
      return;
    }
    final String trimmedRefresh = refreshToken.trim();
    if (trimmedRefresh.isEmpty || accessToken.trim().isEmpty) {
      return;
    }
    try {
      await Supabase.instance.client.auth.setSession(
        trimmedRefresh,
        accessToken: accessToken,
      );
    } catch (error) {
      debugPrint('Supabase session sync skipped: $error');
    }
  }

  Future<void> _clearSupabaseSession() async {
    if (!SupabaseConfig.isReady) {
      return;
    }
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      debugPrint('Supabase sign-out skipped: $error');
    }
  }

  Future<http.Response> _send(
    String path, {
    required String method,
    required bool requiresAuth,
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    String baseUrl = ApiConfig.baseUrl.trim();
    if (baseUrl.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
    }
    final Uri uri = Uri.parse('$baseUrl$path');

    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
    };

    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    if (requiresAuth) {
      String? token = _accessToken;
      if (token == null || token.trim().isEmpty) {
        try {
          token = await _storage.read(key: _accessTokenKey);
        } catch (error) {
          token = null;
        }
        _accessToken = token;
      }
      if (token == null || token.trim().isEmpty) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
          statusCode: 401,
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final Duration requestLimit = timeout ?? ApiConfig.requestTimeout;
    final String encodedBody = jsonEncode(body ?? <String, dynamic>{});

    try {
      if (method == 'GET') {
        return await _client.get(uri, headers: headers).timeout(requestLimit);
      }
      if (method == 'POST') {
        return await _client
            .post(uri, headers: headers, body: encodedBody)
            .timeout(requestLimit);
      }
      if (method == 'PUT') {
        return await _client
            .put(uri, headers: headers, body: encodedBody)
            .timeout(requestLimit);
      }
      if (method == 'DELETE') {
        return await _client
            .delete(uri, headers: headers)
            .timeout(requestLimit);
      }
      throw ApiException('Unsupported HTTP method: $method');
    } on TimeoutException {
      throw ApiException.timeout();
    } on http.ClientException {
      throw ApiException.network();
    } on FormatException {
      throw const ApiException('The server returned an unexpected response.');
    }
  }

  dynamic _decodeJson(http.Response response) {
    final String body = response.body.trim();
    if (body.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(body);
    } catch (error) {
      throw const ApiException(
        'The server returned a response we could not read.',
      );
    }
  }

  ApiException _errorFromResponse(http.Response response) {
    final String detail = _extractDetail(response);
    if (detail.trim().isNotEmpty) {
      return ApiException(detail, statusCode: response.statusCode);
    }
    if (response.statusCode == 401) {
      return const ApiException(
        'Incorrect email or password.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 403) {
      return const ApiException(
        'You do not have permission to do that.',
        statusCode: 403,
      );
    }
    if (response.statusCode == 404) {
      return const ApiException(
        'The requested item could not be found.',
        statusCode: 404,
      );
    }
    if (response.statusCode == 409) {
      return const ApiException(
        'That action was already completed.',
        statusCode: 409,
      );
    }
    if (response.statusCode == 422) {
      return const ApiException(
        'Please check the form and try again.',
        statusCode: 422,
      );
    }
    if (response.statusCode >= 500) {
      return ApiException(
        'The server ran into a problem. Please try again in a moment.',
        statusCode: response.statusCode,
      );
    }
    return ApiException(
      'Request failed with status ${response.statusCode}.',
      statusCode: response.statusCode,
    );
  }

  String _extractDetail(http.Response response) {
    final String body = response.body.trim();
    if (body.isEmpty) {
      return '';
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (error) {
      return '';
    }
    if (decoded is Map) {
      final Map<String, dynamic> map = JsonUtils.readMap(decoded);
      final dynamic detail = map['detail'];
      if (detail is String) {
        return detail;
      }
      if (detail is List) {
        final List<String> messages = <String>[];
        for (final dynamic item in detail) {
          if (item is Map) {
            final Map<String, dynamic> itemMap = JsonUtils.readMap(item);
            final String message = JsonUtils.readString(itemMap['msg']);
            if (message.trim().isNotEmpty) {
              messages.add(message);
            }
          }
          if (item is String) {
            messages.add(item);
          }
        }
        if (messages.isNotEmpty) {
          return messages.join(' ');
        }
      }
      final dynamic message = map['message'];
      if (message is String) {
        return message;
      }
      final dynamic error = map['error'];
      if (error is String) {
        return error;
      }
      if (error is Map) {
        final Map<String, dynamic> errorMap = JsonUtils.readMap(error);
        final String errorMessage = JsonUtils.readString(errorMap['message']);
        if (errorMessage.trim().isNotEmpty) {
          return errorMessage;
        }
      }
    }
    return '';
  }
}
