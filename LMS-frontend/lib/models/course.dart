import '../core/json_utils.dart';

class Course {
  const Course({
    required this.id,
    required this.teacherId,
    required this.title,
    required this.description,
    this.createdAt,
    this.updatedAt,
    this.isEnrolled = false,
    this.isOwned = false,
    this.progress = 0,
  });

  final String id;
  final String teacherId;
  final String title;
  final String description;
  final String? createdAt;
  final String? updatedAt;
  final bool isEnrolled;
  final bool isOwned;
  final int progress;

  bool get isCompleted {
    if (progress >= 100) {
      return true;
    } else {
      return false;
    }
  }

  bool get isInProgress {
    if (progress > 0 && progress < 100) {
      return true;
    } else {
      return false;
    }
  }

  String get statusLabel {
    if (isCompleted) {
      return 'Completed';
    }
    if (isInProgress) {
      return 'In progress';
    }
    if (isEnrolled) {
      return 'Enrolled';
    }
    if (isOwned) {
      return 'Teaching';
    }
    return 'Available';
  }

  factory Course.fromJson(Map<String, dynamic> json) {
    final String id = JsonUtils.readString(json['id']);
    final String teacherId = JsonUtils.readString(json['teacher_id']);
    final String title = JsonUtils.readString(json['title']);
    final String description = JsonUtils.readString(json['description']);
    final String? createdAt = JsonUtils.readNullableString(json['created_at']);
    final String? updatedAt = JsonUtils.readNullableString(json['updated_at']);

    bool enrolled = JsonUtils.readBool(json['is_enrolled']);
    if (!enrolled) {
      enrolled = JsonUtils.readBool(json['enrolled']);
    }
    final bool owned = JsonUtils.readBool(json['is_owned']);
    int progress = JsonUtils.readInt(json['progress']);
    if (progress < 0) {
      progress = 0;
    }
    if (progress > 100) {
      progress = 100;
    }

    return Course(
      id: id,
      teacherId: teacherId,
      title: title,
      description: description,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isEnrolled: enrolled,
      isOwned: owned,
      progress: progress,
    );
  }

  Course copyWith({
    String? id,
    String? teacherId,
    String? title,
    String? description,
    String? createdAt,
    String? updatedAt,
    bool? isEnrolled,
    bool? isOwned,
    int? progress,
  }) {
    return Course(
      id: id ?? this.id,
      teacherId: teacherId ?? this.teacherId,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isEnrolled: isEnrolled ?? this.isEnrolled,
      isOwned: isOwned ?? this.isOwned,
      progress: progress ?? this.progress,
    );
  }
}
