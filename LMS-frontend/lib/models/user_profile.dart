import 'dart:convert';

import '../core/json_utils.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String role;
  final String? createdAt;

  bool get isTeacher {
    final String normalized = role.toLowerCase().trim();
    if (normalized == 'teacher') {
      return true;
    } else {
      return false;
    }
  }

  bool get isStudent {
    final String normalized = role.toLowerCase().trim();
    if (normalized == 'student') {
      return true;
    } else {
      return false;
    }
  }

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    if (email.trim().isNotEmpty) {
      final int atIndex = email.indexOf('@');
      if (atIndex > 0) {
        return email.substring(0, atIndex);
      }
      return email;
    }
    return 'Learner';
  }

  String get firstName {
    final String trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return 'Learner';
    }
    final List<String> parts = trimmed.split(RegExp(r'\s+'));
    return parts.first;
  }

  String get initials {
    final String trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return 'AI';
    }
    final List<String> parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      final String first = parts.first.substring(0, 1);
      final String last = parts.last.substring(0, 1);
      return (first + last).toUpperCase();
    }
    if (trimmed.length >= 2) {
      return trimmed.substring(0, 2).toUpperCase();
    }
    return trimmed.toUpperCase();
  }

  String get roleLabel {
    if (isTeacher) {
      return 'Instructor';
    } else {
      return 'Student';
    }
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final String id = JsonUtils.readString(json['id']);
    final String email = JsonUtils.readString(json['email']);
    String fullName = JsonUtils.readString(json['full_name']);
    if (fullName.isEmpty) {
      fullName = JsonUtils.readString(json['fullName']);
    }
    if (fullName.isEmpty) {
      fullName = JsonUtils.readString(json['name']);
    }
    String role = JsonUtils.readString(json['role']);
    if (role.isEmpty) {
      role = 'student';
    }
    final String? createdAt = JsonUtils.readNullableString(json['created_at']);
    return UserProfile(
      id: id,
      email: email,
      fullName: fullName,
      role: role.toLowerCase(),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'full_name': fullName,
      'role': role,
      'created_at': createdAt,
    };
  }

  String encode() {
    return jsonEncode(toJson());
  }

  static UserProfile? decode(String? raw) {
    if (raw == null) {
      return null;
    }
    if (raw.trim().isEmpty) {
      return null;
    }
    try {
      final dynamic decoded = jsonDecode(raw);
      final Map<String, dynamic> json = JsonUtils.readMap(decoded);
      if (json.isEmpty) {
        return null;
      }
      return UserProfile.fromJson(json);
    } catch (error) {
      return null;
    }
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    String? role,
    String? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
