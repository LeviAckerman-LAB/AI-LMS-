import '../core/json_utils.dart';

class Lecture {
  const Lecture({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.filePath,
    this.createdAt,
    this.updatedAt,
    this.fileSizeLabel,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final String filePath;
  final String? createdAt;
  final String? updatedAt;
  final String? fileSizeLabel;

  String get fileName {
    if (filePath.trim().isEmpty) {
      return 'Lecture.pdf';
    }
    String cleaned = filePath;
    final int queryIndex = cleaned.indexOf('?');
    if (queryIndex >= 0) {
      cleaned = cleaned.substring(0, queryIndex);
    }
    final List<String> parts = cleaned.split('/');
    final String last = parts.last;
    if (last.trim().isEmpty) {
      return 'Lecture.pdf';
    }
    try {
      return Uri.decodeComponent(last);
    } catch (error) {
      return last;
    }
  }

  String get fileSizeText {
    if (fileSizeLabel != null) {
      if (fileSizeLabel!.trim().isNotEmpty) {
        return fileSizeLabel!.trim();
      }
    }
    return 'PDF module';
  }

  bool get hasFile {
    if (filePath.trim().isEmpty) {
      return false;
    } else {
      return true;
    }
  }

  factory Lecture.fromJson(Map<String, dynamic> json) {
    String fileSize = JsonUtils.readString(json['file_size_label']);
    if (fileSize.isEmpty) {
      fileSize = JsonUtils.readString(json['file_size']);
    }
    if (fileSize.isEmpty) {
      fileSize = JsonUtils.readString(json['size']);
    }
    final String? fileSizeLabel = JsonUtils.readNullableString(fileSize);

    return Lecture(
      id: JsonUtils.readString(json['id']),
      courseId: JsonUtils.readString(json['course_id']),
      title: JsonUtils.readString(json['title']),
      description: JsonUtils.readString(json['description']),
      filePath: JsonUtils.readString(json['file_path']),
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
      fileSizeLabel: fileSizeLabel,
    );
  }
}
