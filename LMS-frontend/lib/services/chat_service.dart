/*
 * FILE: chat_service.dart
 * PURPOSE: Supabase Realtime messaging, presence, and video-call invite engine
 *          for the Messenger-style chat experience.
 * INPUT: Signed-in `UserProfile`, conversation pairs, message text, and the
 *        optional active course id.
 * PROCESS: Maintains `profiles.last_seen_at` (immediate + every 30s), tracks a
 *          Supabase `Presence` channel named `lms-online-users`, streams the
 *          `public.messages` table, marks incoming unread messages as read, and
 *          inserts text and `call_invite` rows.
 * OUTPUT: Exposes `ChatService.instance` with contact loading, conversation
 *         streaming, message sending, video call invites, and presence state.
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../models/chat_models.dart';
import '../models/user_profile.dart';
import 'app_notification_service.dart';

class ChatService {
  ChatService._();

  static final ChatService instance = ChatService._();

  static const String _presenceChannelName = 'lms-online-users';
  static const Duration _heartbeatInterval = Duration(seconds: 30);

  final ValueNotifier<Set<String>> onlineUserIds =
      ValueNotifier<Set<String>>(<String>{});

  final ValueNotifier<int> totalUnreadCount = ValueNotifier<int>(0);

  String? activeContactId;

  final Set<String> _readRequests = <String>{};
  final Set<String> _notifiedMessageIds = <String>{};
  final Map<String, String> _senderNameCache = <String, String>{};

  Timer? _heartbeatTimer;
  RealtimeChannel? _presenceChannel;
  String? _presenceUserId;
  RealtimeChannel? _globalMessageChannel;
  String? _globalListenerUserId;
  String? Function()? _getActiveContactId;
  void Function()? _onOpenMessages;

  bool get isAvailable {
    return SupabaseConfig.isReady;
  }

  SupabaseClient? _clientOrNull() {
    if (!SupabaseConfig.isReady) {
      return null;
    }
    try {
      return Supabase.instance.client;
    } catch (error) {
      debugPrint('Supabase client unavailable: $error');
      return null;
    }
  }

  Future<void> startPresenceHeartbeat(String userId) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }
    if (_presenceUserId == userId && _presenceChannel != null) {
      return;
    }

    await stopPresenceHeartbeat();
    _presenceUserId = userId;

    await _touchLastSeen(userId);
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (Timer timer) {
      unawaited(_touchLastSeen(userId));
    });

    try {
      final RealtimeChannel channel = client.channel(
        _presenceChannelName,
        opts: const RealtimeChannelConfig(self: true),
      );
      channel.onPresenceSync((RealtimePresenceSyncPayload payload) {
        _refreshPresence(channel);
      });
      channel.onPresenceJoin((RealtimePresenceJoinPayload payload) {
        _refreshPresence(channel);
      });
      channel.onPresenceLeave((RealtimePresenceLeavePayload payload) {
        _refreshPresence(channel);
      });

      _presenceChannel = channel;
      channel.subscribe((RealtimeSubscribeStatus status, Object? error) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          unawaited(_trackPresence(channel, userId));
        } else if (status == RealtimeSubscribeStatus.channelError) {
          debugPrint('Presence channel error: $error');
        }
      });
    } catch (error) {
      debugPrint('Unable to start presence channel: $error');
    }
  }

  Future<void> stopPresenceHeartbeat() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;

    final RealtimeChannel? channel = _presenceChannel;
    _presenceChannel = null;
    _presenceUserId = null;
    onlineUserIds.value = <String>{};

    if (channel == null) {
      return;
    }
    try {
      await channel.untrack();
    } catch (error) {
      debugPrint('Unable to untrack presence: $error');
    }
    final SupabaseClient? client = _clientOrNull();
    if (client != null) {
      try {
        await client.removeChannel(channel);
      } catch (error) {
        debugPrint('Unable to remove presence channel: $error');
      }
    }
  }

  Future<void> startGlobalMessageListener(
    String currentUserId, {
    String? Function()? getActiveContactId,
    void Function()? onOpenMessages,
  }) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }

    if (_globalListenerUserId == currentUserId &&
        _globalMessageChannel != null) {
      _getActiveContactId = getActiveContactId;
      _onOpenMessages = onOpenMessages;
      return;
    }

    await stopGlobalMessageListener(resetUnread: false);
    _globalListenerUserId = currentUserId;
    _getActiveContactId = getActiveContactId;
    _onOpenMessages = onOpenMessages;

    unawaited(refreshTotalUnreadCount(currentUserId));

    try {
      final RealtimeChannel channel = client.channel(
        'lms-global-messages-$currentUserId',
      );
      channel.onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'receiver_id',
          value: currentUserId,
        ),
        callback: (PostgresChangePayload payload) {
          unawaited(
            _handleIncomingMessage(currentUserId, payload.newRecord),
          );
        },
      );
      _globalMessageChannel = channel;
      channel.subscribe((RealtimeSubscribeStatus status, Object? error) {
        if (status == RealtimeSubscribeStatus.channelError) {
          debugPrint('Global message channel error: $error');
        }
      });
    } catch (error) {
      debugPrint('Unable to start global message listener: $error');
    }
  }

  Future<void> stopGlobalMessageListener({bool resetUnread = true}) async {
    final RealtimeChannel? channel = _globalMessageChannel;
    _globalMessageChannel = null;
    _globalListenerUserId = null;
    _getActiveContactId = null;
    _onOpenMessages = null;
    _notifiedMessageIds.clear();
    if (resetUnread) {
      totalUnreadCount.value = 0;
    }
    if (channel == null) {
      return;
    }
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }
    try {
      await client.removeChannel(channel);
    } catch (error) {
      debugPrint('Unable to stop global message listener: $error');
    }
  }

  Future<void> refreshTotalUnreadCount([String? userId]) async {
    final String? target = userId ?? _globalListenerUserId;
    final SupabaseClient? client = _clientOrNull();
    if (target == null || client == null) {
      return;
    }
    try {
      final dynamic response = await client
          .from('messages')
          .select('id')
          .eq('receiver_id', target)
          .eq('is_read', false)
          .limit(500);
      totalUnreadCount.value = _asRows(response).length;
    } catch (error) {
      debugPrint('Unable to refresh unread message count: $error');
    }
  }

  Future<void> _handleIncomingMessage(
    String currentUserId,
    Map<String, dynamic> record,
  ) async {
    final ChatMessage message = ChatMessage.fromJson(record);
    if (message.id.isEmpty || _notifiedMessageIds.contains(message.id)) {
      return;
    }
    _notifiedMessageIds.add(message.id);

    if (message.receiverId != currentUserId ||
        message.senderId == currentUserId) {
      return;
    }

    final String? activeId = _getActiveContactId?.call() ?? activeContactId;
    if (AppNotificationService.instance.isForeground &&
        activeId != null &&
        activeId == message.senderId) {
      return;
    }

    totalUnreadCount.value = totalUnreadCount.value + 1;
    final String senderName = await _resolveSenderName(message.senderId);
    final bool isCall = message.isCallInvite;
    final String body;
    if (isCall) {
      body = 'Incoming Video Call';
    } else if (message.content.trim().isEmpty) {
      body = 'New message';
    } else {
      body = message.content.trim();
    }

    AppNotificationService.instance.showHeadsUpNotification(
      id: message.id,
      title: senderName,
      body: body,
      category: isCall ? 'video_call' : 'chat',
      onTap: _onOpenMessages,
    );
  }

  Future<String> _resolveSenderName(String senderId) async {
    final String? cached = _senderNameCache[senderId];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return 'New message';
    }
    try {
      final dynamic response = await client
          .from('profiles')
          .select('full_name,email')
          .eq('id', senderId)
          .maybeSingle();
      if (response is Map) {
        final Map<String, dynamic> row = Map<String, dynamic>.from(response);
        String name = (row['full_name'] ?? '').toString().trim();
        if (name.isEmpty) {
          final String email = (row['email'] ?? '').toString().trim();
          final int atIndex = email.indexOf('@');
          name = atIndex > 0 ? email.substring(0, atIndex) : email;
        }
        if (name.isNotEmpty) {
          _senderNameCache[senderId] = name;
          return name;
        }
      }
    } catch (error) {
      debugPrint('Unable to resolve message sender: $error');
    }
    return 'New message';
  }

  Future<void> _trackPresence(RealtimeChannel channel, String userId) async {
    try {
      await channel.track(<String, dynamic>{
        'user_id': userId,
        'online_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      debugPrint('Unable to track presence: $error');
    }
  }

  void _refreshPresence(RealtimeChannel channel) {
    final Set<String> ids = <String>{};
    try {
      for (final SinglePresenceState state in channel.presenceState()) {
        for (final Presence presence in state.presences) {
          final dynamic raw = presence.payload['user_id'];
          if (raw == null) {
            continue;
          }
          final String id = raw.toString().trim();
          if (id.isNotEmpty) {
            ids.add(id);
          }
        }
      }
    } catch (error) {
      debugPrint('Unable to read presence state: $error');
    }
    onlineUserIds.value = ids;
  }

  Future<void> _touchLastSeen(String userId) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }
    try {
      await client.from('profiles').update(<String, dynamic>{
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', userId);
    } catch (error) {
      debugPrint('Presence heartbeat failed: $error');
    }
  }

  Future<List<ChatContact>> getContacts(UserProfile currentUser) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return <ChatContact>[];
    }

    try {
      final List<Map<String, dynamic>> profileRows =
          await _loadProfiles(client, currentUser.id);
      final Set<String> relevantIds = await _loadRelevantUserIds(
        client,
        currentUser,
      );

      List<Map<String, dynamic>> relevant = profileRows;
      if (relevantIds.isNotEmpty) {
        final List<Map<String, dynamic>> filtered = <Map<String, dynamic>>[];
        for (final Map<String, dynamic> row in profileRows) {
          final String id = _readId(row);
          if (relevantIds.contains(id)) {
            filtered.add(row);
          }
        }
        if (filtered.isNotEmpty) {
          relevant = filtered;
        }
      }

      final Map<String, ChatMessage> lastMessages =
          <String, ChatMessage>{};
      final Map<String, int> unreadCounts = <String, int>{};
      await _loadMessageSummary(
        client,
        currentUser.id,
        lastMessages,
        unreadCounts,
      );

      final List<ChatContact> contacts = <ChatContact>[];
      for (final Map<String, dynamic> row in relevant) {
        final ChatContact contact = ChatContact.fromJson(row);
        if (contact.id.isEmpty || contact.id == currentUser.id) {
          continue;
        }
        final ChatMessage? last = lastMessages[contact.id];
        contacts.add(
          contact.copyWith(
            lastMessage: last?.content,
            lastMessageAt: last?.createdAt,
            unreadCount: unreadCounts[contact.id] ?? 0,
          ),
        );
      }

      contacts.sort(_compareContacts);
      return contacts;
    } catch (error) {
      debugPrint('Unable to load chat contacts: $error');
      return <ChatContact>[];
    }
  }

  Future<List<Map<String, dynamic>>> _loadProfiles(
    SupabaseClient client,
    String currentUserId,
  ) async {
    try {
      final dynamic response = await client
          .from('profiles')
          .select()
          .neq('id', currentUserId);
      return _asRows(response);
    } catch (error) {
      debugPrint('Unable to load profiles: $error');
      return <Map<String, dynamic>>[];
    }
  }

  Future<Set<String>> _loadRelevantUserIds(
    SupabaseClient client,
    UserProfile currentUser,
  ) async {
    final Set<String> ids = <String>{};
    try {
      final List<String> courseIds = <String>[];

      if (currentUser.isTeacher) {
        final dynamic coursesResponse = await client
            .from('courses')
            .select('id')
            .eq('teacher_id', currentUser.id);
        for (final Map<String, dynamic> row in _asRows(coursesResponse)) {
          final String id = _readId(row);
          if (id.isNotEmpty) {
            courseIds.add(id);
          }
        }
        if (courseIds.isNotEmpty) {
          final dynamic enrollmentsResponse = await client
              .from('enrollments')
              .select('student_id')
              .inFilter('course_id', courseIds);
          _collectIds(enrollmentsResponse, 'student_id', ids);
        }
      } else {
        final dynamic myEnrollments = await client
            .from('enrollments')
            .select('course_id')
            .eq('student_id', currentUser.id);
        for (final Map<String, dynamic> row in _asRows(myEnrollments)) {
          final String id = _readId(row, key: 'course_id');
          if (id.isNotEmpty) {
            courseIds.add(id);
          }
        }
        if (courseIds.isNotEmpty) {
          final dynamic coursesResponse = await client
              .from('courses')
              .select('teacher_id')
              .inFilter('id', courseIds);
          _collectIds(coursesResponse, 'teacher_id', ids);

          final dynamic classmatesResponse = await client
              .from('enrollments')
              .select('student_id')
              .inFilter('course_id', courseIds);
          _collectIds(classmatesResponse, 'student_id', ids);
        }
      }
    } catch (error) {
      debugPrint('Unable to resolve shared course contacts: $error');
    }
    ids.remove(currentUser.id);
    return ids;
  }

  void _collectIds(
    dynamic response,
    String key,
    Set<String> target,
  ) {
    for (final Map<String, dynamic> row in _asRows(response)) {
      final String id = _readId(row, key: key);
      if (id.isNotEmpty) {
        target.add(id);
      }
    }
  }

  Future<void> _loadMessageSummary(
    SupabaseClient client,
    String currentUserId,
    Map<String, ChatMessage> lastMessages,
    Map<String, int> unreadCounts,
  ) async {
    try {
      final dynamic response = await client
          .from('messages')
          .select()
          .or(
            'sender_id.eq.$currentUserId,receiver_id.eq.$currentUserId',
          )
          .order('created_at', ascending: false)
          .limit(500);

      for (final Map<String, dynamic> row in _asRows(response)) {
        final ChatMessage message = ChatMessage.fromJson(row);
        String otherId = message.receiverId;
        if (message.senderId != currentUserId) {
          otherId = message.senderId;
        }
        if (otherId.isEmpty || otherId == currentUserId) {
          continue;
        }
        if (!lastMessages.containsKey(otherId)) {
          lastMessages[otherId] = message;
        }
        if (message.receiverId == currentUserId && !message.isRead) {
          unreadCounts[otherId] = (unreadCounts[otherId] ?? 0) + 1;
        }
      }
    } catch (error) {
      debugPrint('Unable to load message summaries: $error');
    }
  }

  int _compareContacts(ChatContact a, ChatContact b) {
    final int presenceRank = _presenceRank(a).compareTo(_presenceRank(b));
    if (presenceRank != 0) {
      return presenceRank;
    }
    final DateTime? aTime = a.lastMessageAt;
    final DateTime? bTime = b.lastMessageAt;
    if (aTime == null && bTime == null) {
      return a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          );
    }
    if (aTime == null) {
      return 1;
    }
    if (bTime == null) {
      return -1;
    }
    return bTime.compareTo(aTime);
  }

  int _presenceRank(ChatContact contact) {
    if (contact.isOnline || onlineUserIds.value.contains(contact.id)) {
      return 0;
    }
    return 1;
  }

  Stream<List<ChatMessage>> streamConversation(
    String myId,
    String otherUserId,
  ) {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return Stream<List<ChatMessage>>.value(<ChatMessage>[]);
    }

    return client.from('messages').stream(primaryKey: <String>['id']).map(
      (List<Map<String, dynamic>> rows) {
        final List<ChatMessage> messages = <ChatMessage>[];
        for (final Map<String, dynamic> row in rows) {
          final ChatMessage message = ChatMessage.fromJson(row);
          final bool outgoing =
              message.senderId == myId && message.receiverId == otherUserId;
          final bool incoming =
              message.senderId == otherUserId && message.receiverId == myId;
          if (outgoing || incoming) {
            messages.add(message);
          }
        }
        messages.sort((
          ChatMessage a,
          ChatMessage b,
        ) {
          return a.createdAt.compareTo(b.createdAt);
        });
        _markIncomingAsRead(myId, messages);
        return messages;
      },
    );
  }

  void _markIncomingAsRead(String myId, List<ChatMessage> messages) {
    final List<String> unreadIds = <String>[];
    for (final ChatMessage message in messages) {
      if (message.receiverId != myId || message.isRead) {
        continue;
      }
      if (_readRequests.contains(message.id)) {
        continue;
      }
      _readRequests.add(message.id);
      unreadIds.add(message.id);
    }
    if (unreadIds.isEmpty) {
      return;
    }
    unawaited(_markMessagesRead(unreadIds));
  }

  Future<void> _markMessagesRead(List<String> ids) async {
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }
    try {
      await client.from('messages').update(<String, dynamic>{
        'is_read': true,
      }).inFilter('id', ids);
      unawaited(refreshTotalUnreadCount());
    } catch (error) {
      debugPrint('Unable to mark messages as read: $error');
    }
  }

  Future<void> sendTextMessage({
    required String senderId,
    required String receiverId,
    required String content,
    String? courseId,
  }) async {
    final String trimmed = content.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return;
    }

    try {
      await client.from('messages').insert(<String, dynamic>{
        'sender_id': senderId,
        'receiver_id': receiverId,
        'course_id': courseId,
        'content': trimmed,
        'message_type': 'text',
        'call_room_url': null,
        'is_read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      debugPrint('Unable to send message: $error');
      rethrow;
    }
  }

  Future<String> startVideoCall({
    required String senderId,
    required String receiverId,
    required String senderName,
    String? courseId,
  }) async {
    final String roomUrl =
        'https://meet.jit.si/eduai-lms-${_roomSlug(senderId, receiverId)}';
    final SupabaseClient? client = _clientOrNull();
    if (client == null) {
      return roomUrl;
    }

    try {
      await client.from('messages').insert(<String, dynamic>{
        'sender_id': senderId,
        'receiver_id': receiverId,
        'course_id': courseId,
        'content': '$senderName started a video call',
        'message_type': 'call_invite',
        'call_room_url': roomUrl,
        'is_read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      debugPrint('Unable to create video call invite: $error');
    }
    return roomUrl;
  }

  String _roomSlug(String senderId, String receiverId) {
    final String base = '${senderId}_$receiverId'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final String trimmed = base.length > 40 ? base.substring(0, 40) : base;
    final int stamp = DateTime.now().millisecondsSinceEpoch;
    return '$trimmed-$stamp';
  }

  List<Map<String, dynamic>> _asRows(dynamic response) {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    if (response is List) {
      for (final dynamic item in response) {
        if (item is Map) {
          rows.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return rows;
  }

  String _readId(Map<String, dynamic> row, {String key = 'id'}) {
    final dynamic value = row[key];
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }
}
