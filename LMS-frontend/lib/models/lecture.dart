import '../core/file_type_utils.dart';
import '../core/json_utils.dart';

class Lecture {
  const Lecture({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.filePath,
    this.fileType = 'pdf',
    this.mimeType,
    this.createdAt,
    this.updatedAt,
    this.fileSizeLabel,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final String filePath;
  final String fileType;
  final String? mimeType;
  final String? createdAt;
  final String? updatedAt;
  final String? fileSizeLabel;

  String get normalizedFileType {
    final String normalized = FileTypeHelper.normalize(fileType, fileName);
    if (normalized.isEmpty) {
      return 'pdf';
    }
    return normalized;
  }

  String get fileTypeLabel {
    return FileTypeHelper.badgeFor(fileType, fileName);
  }

  bool get canExtractText {
    return FileTypeHelper.canExtractText(fileType, fileName);
  }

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
    String decoded = last;
    try {
      decoded = Uri.decodeComponent(last);
    } catch (error) {
      decoded = last;
    }
    final int underscoreIndex = decoded.indexOf('_');
    if (underscoreIndex > 0 && underscoreIndex < decoded.length - 1) {
      final String possibleHash = decoded.substring(0, underscoreIndex);
      if (possibleHash.length >= 16) {
        return decoded.substring(underscoreIndex + 1);
      }
    }
    return decoded;
  }

  String get fileSizeText {
    if (fileSizeLabel != null) {
      if (fileSizeLabel!.trim().isNotEmpty) {
        return fileSizeLabel!.trim();
      }
    }
    return '$fileTypeLabel file';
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

    String fileType = JsonUtils.readString(json['file_type']).toLowerCase();
    if (fileType.trim().isEmpty) {
      final String rawPath = JsonUtils.readString(json['file_path']);
      final int dotIndex = rawPath.lastIndexOf('.');
      if (dotIndex >= 0 && dotIndex < rawPath.length - 1) {
        fileType = rawPath.substring(dotIndex + 1).toLowerCase();
      }
    }
    if (fileType.trim().isEmpty) {
      fileType = 'pdf';
    }

    return Lecture(
      id: JsonUtils.readString(json['id']),
      courseId: JsonUtils.readString(json['course_id']),
      title: JsonUtils.readString(json['title']),
      description: JsonUtils.readString(json['description']),
      filePath: JsonUtils.readString(json['file_path']),
      fileType: fileType,
      mimeType: JsonUtils.readNullableString(json['mime_type']),
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
      fileSizeLabel: fileSizeLabel,
    );
  }
}
