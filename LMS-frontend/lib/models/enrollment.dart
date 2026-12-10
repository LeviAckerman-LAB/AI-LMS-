import '../core/json_utils.dart';

class EnrollmentCodeStatus {
  const EnrollmentCodeStatus({
    required this.courseId,
    required this.hasCode,
    required this.isOpen,
    required this.enrolledCount,
    this.codeHint,
    this.expiresAt,
    this.maxStudents,
    this.createdAt,
    this.updatedAt,
  });

  final String courseId;
  final bool hasCode;
  final String? codeHint;
  final bool isOpen;
  final String? expiresAt;
  final int? maxStudents;
  final int enrolledCount;
  final String? createdAt;
  final String? updatedAt;

  factory EnrollmentCodeStatus.fromJson(Map<String, dynamic> json) {
    return EnrollmentCodeStatus(
      courseId: JsonUtils.readString(json['course_id']),
      hasCode: JsonUtils.readBool(json['has_code']),
      codeHint: JsonUtils.readNullableString(json['code_hint']),
      isOpen: JsonUtils.readBool(json['is_open']),
      expiresAt: JsonUtils.readNullableString(json['expires_at']),
      maxStudents: _readNullableInt(json['max_students']),
      enrolledCount: JsonUtils.readInt(json['enrolled_count']),
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
    );
  }

  static int? _readNullableInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return null;
  }
}

class EnrollmentCode {
  const EnrollmentCode({
    required this.courseId,
    required this.code,
    required this.codeHint,
    required this.isOpen,
    required this.enrolledCount,
    this.expiresAt,
    this.maxStudents,
    this.createdAt,
    this.updatedAt,
  });

  final String courseId;
  final String code;
  final String codeHint;
  final bool isOpen;
  final String? expiresAt;
  final int? maxStudents;
  final int enrolledCount;
  final String? createdAt;
  final String? updatedAt;

  factory EnrollmentCode.fromJson(Map<String, dynamic> json) {
    return EnrollmentCode(
      courseId: JsonUtils.readString(json['course_id']),
      code: JsonUtils.readString(json['code']),
      codeHint: JsonUtils.readString(json['code_hint']),
      isOpen: JsonUtils.readBool(json['is_open']),
      expiresAt: JsonUtils.readNullableString(json['expires_at']),
      maxStudents: EnrollmentCodeStatus._readNullableInt(json['max_students']),
      enrolledCount: JsonUtils.readInt(json['enrolled_count']),
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
    );
  }
}

class EnrolledStudent {
  const EnrolledStudent({
    required this.enrollmentId,
    required this.studentId,
    required this.fullName,
    this.email,
    this.enrolledAt,
  });

  final String enrollmentId;
  final String studentId;
  final String fullName;
  final String? email;
  final String? enrolledAt;

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    if (email != null && email!.trim().isNotEmpty) {
      return email!.trim();
    }
    return 'Student';
  }

  factory EnrolledStudent.fromJson(Map<String, dynamic> json) {
    return EnrolledStudent(
      enrollmentId: JsonUtils.readString(json['enrollment_id']),
      studentId: JsonUtils.readString(json['student_id']),
      fullName: JsonUtils.readString(json['full_name']),
      email: JsonUtils.readNullableString(json['email']),
      enrolledAt: JsonUtils.readNullableString(json['enrolled_at']),
    );
  }
}
