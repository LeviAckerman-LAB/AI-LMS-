/*
 * FILE: chat_models.dart
 * PURPOSE: Defines the messaging domain models used by the Messenger-style
 *          chat UI and `ChatService`.
 * INPUT: Supabase `profiles` and `messages` row maps.
 * PROCESS: Parses snake_case columns into immutable `ChatContact` and
 *          `ChatMessage` instances, computes live presence labels from
 *          `last_seen_at`, and exposes convenience flags for the UI.
 * OUTPUT: Exposes `ChatContact` and `ChatMessage`.
 */

class ChatContact {
  const ChatContact({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.lastSeenAt,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
  });

  final String id;
  final String fullName;
  final String email;
  final String role;
  final DateTime? lastSeenAt;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;

  bool get isOnline {
    final DateTime? seen = lastSeenAt;
    if (seen == null) {
      return false;
    }
    final int seconds = DateTime.now()
        .toUtc()
        .difference(seen.toUtc())
        .inSeconds;
    return seconds <= 75;
  }

  String get presenceLabel {
    final DateTime? seen = lastSeenAt;
    if (isOnline) {
      return 'Active now';
    }
    if (seen == null) {
      return 'Offline';
    }
    final Duration elapsed = DateTime.now().toUtc().difference(seen.toUtc());
    if (elapsed.inMinutes < 1) {
      return 'Active just now';
    }
    if (elapsed.inMinutes < 60) {
      return 'Active ${elapsed.inMinutes}m ago';
    }
    if (elapsed.inHours < 24) {
      return 'Active ${elapsed.inHours}h ago';
    }
    return 'Active ${elapsed.inDays}d ago';
  }

  bool get isTeacher {
    return role.toLowerCase().trim() == 'teacher';
  }

  String get roleLabel {
    if (isTeacher) {
      return 'Instructor';
    }
    return 'Student';
  }

  String get displayName {
    final String trimmed = fullName.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
    final String mail = email.trim();
    if (mail.isNotEmpty) {
      final int atIndex = mail.indexOf('@');
      if (atIndex > 0) {
        return mail.substring(0, atIndex);
      }
      return mail;
    }
    return 'Learner';
  }

  String get initials {
    final String name = displayName.trim();
    if (name.isEmpty) {
      return 'AI';
    }
    final List<String> parts = name.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      final String first = parts.first.substring(0, 1);
      final String last = parts.last.substring(0, 1);
      return (first + last).toUpperCase();
    }
    if (name.length >= 2) {
      return name.substring(0, 2).toUpperCase();
    }
    return name.toUpperCase();
  }

  ChatContact copyWith({
    String? id,
    String? fullName,
    String? email,
    String? role,
    DateTime? lastSeenAt,
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ChatContact(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  factory ChatContact.fromJson(Map<String, dynamic> json) {
    String role = _readString(json['role']).toLowerCase().trim();
    if (role.isEmpty) {
      role = 'student';
    }
    return ChatContact(
      id: _readString(json['id']),
      fullName: _readString(json['full_name']).trim().isNotEmpty
          ? _readString(json['full_name'])
          : _readString(json['fullName']),
      email: _readString(json['email']),
      role: role,
      lastSeenAt: _readDateTime(json['last_seen_at']),
      lastMessage: _readNullableString(json['last_message']),
      lastMessageAt: _readDateTime(json['last_message_at']),
      unreadCount: _readInt(json['unread_count']),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.messageType,
    required this.isRead,
    required this.createdAt,
    this.courseId,
    this.callRoomUrl,
  });

  final String id;
  final String senderId;
  final String receiverId;
  final String? courseId;
  final String content;
  final String messageType;
  final String? callRoomUrl;
  final bool isRead;
  final DateTime createdAt;

  bool get isText {
    return messageType == 'text';
  }

  bool get isCallInvite {
    return messageType == 'call_invite';
  }

  bool get hasCallRoom {
    final String? room = callRoomUrl;
    return room != null && room.trim().isNotEmpty;
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    String type = _readString(json['message_type']).toLowerCase().trim();
    if (type.isEmpty) {
      type = 'text';
    }
    return ChatMessage(
      id: _readString(json['id']),
      senderId: _readString(json['sender_id']),
      receiverId: _readString(json['receiver_id']),
      courseId: _readNullableString(json['course_id']),
      content: _readString(json['content']),
      messageType: type,
      callRoomUrl: _readNullableString(json['call_room_url']),
      isRead: _readBool(json['is_read']),
      createdAt: _readDateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

String _readString(dynamic value) {
  if (value == null) {
    return '';
  }
  if (value is String) {
    return value;
  }
  return value.toString();
}

String? _readNullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is String) {
    if (value.trim().isEmpty) {
      return null;
    }
    return value;
  }
  final String text = value.toString().trim();
  if (text.isEmpty) {
    return null;
  }
  return text;
}

int _readInt(dynamic value) {
  if (value == null) {
    return 0;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value.toString()) ?? 0;
}

bool _readBool(dynamic value) {
  if (value == null) {
    return false;
  }
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  final String text = value.toString().toLowerCase().trim();
  return text == 'true' || text == '1';
}

DateTime? _readDateTime(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is DateTime) {
    return value;
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
  }
  final String text = value.toString().trim();
  if (text.isEmpty) {
    return null;
  }
  final DateTime? parsed = DateTime.tryParse(text);
  if (parsed != null) {
    return parsed;
  }
  return null;
}
