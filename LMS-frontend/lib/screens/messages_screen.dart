/*
 * FILE: messages_screen.dart
 * PURPOSE: Messenger-style real-time chat, active/online presence, and video
 *          call invitations rendered in the Monochrome Liquid Glass design.
 * INPUT: Signed-in `UserProfile` and Supabase Realtime data from `ChatService`.
 * PROCESS: Starts the presence heartbeat, loads contacts, streams the selected
 *          conversation, renders a 320px contacts sidebar plus chat thread on
 *          desktop/tablet, and a contacts-to-thread flow on mobile. Calls are
 *          launched through `meet.jit.si` with `LaunchMode.externalApplication`.
 * OUTPUT: Renders `MessagesScreen` inside both dashboards.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_models.dart';
import '../models/user_profile.dart';
import '../services/app_notification_service.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/reactive_glass_tap.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.user});

  final UserProfile user;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final ChatService _chat = ChatService.instance;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ChatContact> _contacts = <ChatContact>[];
  List<ChatMessage> _messages = <ChatMessage>[];
  StreamSubscription<List<ChatMessage>>? _messageSubscription;
  Timer? _refreshTimer;
  String _searchQuery = '';
  String? _selectedContactId;
  String? _contactsError;
  bool _isLoadingContacts = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _chat.onlineUserIds.addListener(_onPresenceChanged);
    unawaited(_chat.startPresenceHeartbeat(widget.user.id));
    unawaited(_loadContacts());
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (
      Timer timer,
    ) {
      unawaited(_loadContacts(silent: true));
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _chat.activeContactId = null;
    _chat.onlineUserIds.removeListener(_onPresenceChanged);
    _refreshTimer?.cancel();
    _messageSubscription?.cancel();
    _searchController.dispose();
    _composerController.dispose();
    _scrollController.dispose();
    unawaited(_chat.stopPresenceHeartbeat());
    super.dispose();
  }

  void _onPresenceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadContacts({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoadingContacts = true;
        _contactsError = null;
      });
    }
    try {
      final List<ChatContact> contacts = await _chat.getContacts(widget.user);
      if (!mounted) {
        return;
      }
      setState(() {
        _contacts = contacts;
        _isLoadingContacts = false;
        _contactsError = null;
      });
      final String? activeId = _selectedContactId;
      bool found = false;
      if (activeId != null) {
        for (final ChatContact contact in contacts) {
          if (contact.id == activeId) {
            found = true;
            break;
          }
        }
      }
      if (found) {
        return;
      }
      final bool isWide = MediaQuery.sizeOf(context).width >= 780;
      if (isWide && contacts.isNotEmpty) {
        _selectContact(contacts.first);
      } else if (activeId != null) {
        _closeConversation();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingContacts = false;
        _contactsError = 'We could not load your conversations right now.';
      });
    }
  }

  bool _isContactOnline(ChatContact contact) {
    if (contact.isOnline) {
      return true;
    }
    return _chat.onlineUserIds.value.contains(contact.id);
  }

  String _contactPresenceLabel(ChatContact contact) {
    if (_isContactOnline(contact)) {
      return 'Active now';
    }
    return contact.presenceLabel;
  }

  List<ChatContact> get _filteredContacts {
    final String query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return _contacts;
    }
    final List<ChatContact> matches = <ChatContact>[];
    for (final ChatContact contact in _contacts) {
      final bool nameMatch = contact.displayName.toLowerCase().contains(query);
      final bool emailMatch = contact.email.toLowerCase().contains(query);
      if (nameMatch || emailMatch) {
        matches.add(contact);
      }
    }
    return matches;
  }

  List<ChatContact> get _onlineContacts {
    final List<ChatContact> online = <ChatContact>[];
    for (final ChatContact contact in _contacts) {
      if (_isContactOnline(contact)) {
        online.add(contact);
      }
    }
    return online;
  }

  ChatContact? _activeContact(bool isWide) {
    final String? activeId = _selectedContactId;
    if (activeId != null) {
      for (final ChatContact contact in _contacts) {
        if (contact.id == activeId) {
          return contact;
        }
      }
      return null;
    }
    if (isWide && _contacts.isNotEmpty) {
      return _contacts.first;
    }
    return null;
  }

  void _selectContact(ChatContact contact) {
    _chat.activeContactId = contact.id;
    setState(() {
      _selectedContactId = contact.id;
      _messages = <ChatMessage>[];
    });
    _patchUnreadCount(contact.id);
    _subscribeToConversation(contact.id);
  }

  void _closeConversation() {
    _chat.activeContactId = null;
    _messageSubscription?.cancel();
    _messageSubscription = null;
    setState(() {
      _selectedContactId = null;
      _messages = <ChatMessage>[];
    });
  }

  void _patchUnreadCount(String contactId) {
    final List<ChatContact> patched = <ChatContact>[];
    for (final ChatContact contact in _contacts) {
      if (contact.id == contactId) {
        patched.add(contact.copyWith(unreadCount: 0));
      } else {
        patched.add(contact);
      }
    }
    _contacts = patched;
  }

  void _subscribeToConversation(String contactId) {
    _messageSubscription?.cancel();
    _messageSubscription = _chat
        .streamConversation(widget.user.id, contactId)
        .listen(
          (List<ChatMessage> messages) {
            if (!mounted) {
              return;
            }
            setState(() {
              _messages = messages;
            });
            _scrollToBottom();
          },
          onError: (Object error) {
            debugPrint('Conversation stream error: $error');
          },
        );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendMessage(ChatContact contact) async {
    final String text = _composerController.text.trim();
    if (text.isEmpty || _isSending) {
      return;
    }
    setState(() {
      _isSending = true;
    });
    try {
      await _chat.sendTextMessage(
        senderId: widget.user.id,
        receiverId: contact.id,
        content: text,
      );
      if (!mounted) {
        return;
      }
      _composerController.clear();
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Your message could not be sent. Please try again.',
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _startVideoCall(ChatContact contact) async {
    try {
      final String url = await _chat.startVideoCall(
        senderId: widget.user.id,
        receiverId: contact.id,
        senderName: widget.user.displayName,
      );
      await _launchCall(url);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'We could not start the video call.',
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _joinVideoCall(String url) async {
    await _launchCall(url);
  }

  Future<void> _launchCall(String url) async {
    try {
      final Uri uri = Uri.parse(url);
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        showAppSnackBar(
          context,
          'The video call could not be opened.',
          type: AppSnackBarType.error,
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'The video call could not be opened.',
        type: AppSnackBarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isWide = constraints.maxWidth >= 780;
        final ChatContact? active = _activeContact(isWide);
        if (isWide) {
          return _buildSplitLayout(active);
        }
        if (active == null) {
          return _buildContactsPane();
        }
        return _buildChatPane(active, showBack: true);
      },
    );
  }

  Widget _buildSplitLayout(ChatContact? active) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(width: 320, child: _buildContactsPane()),
          const SizedBox(width: 12),
          Expanded(
            child: active == null
                ? _buildChatPlaceholder()
                : _buildChatPane(active, showBack: false),
          ),
        ],
      ),
    );
  }

  Widget _buildContactsPane() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final List<ChatContact> visible = _filteredContacts;
    final List<ChatContact> online = _onlineContacts;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
      child: LiquidGlassContainer(
        borderRadius: AppRadii.card,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: <Widget>[
                  Text(
                    'Messages',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  if (_selectedContactId == null)
                    ValueListenableBuilder<bool>(
                    valueListenable: AppNotificationService.instance.isMuted,
                    builder: (
                      BuildContext context,
                      bool muted,
                      Widget? child,
                    ) {
                      return IconButton(
                        onPressed: () {
                          unawaited(
                            AppNotificationService.instance.toggleMuted(),
                          );
                        },
                        tooltip: muted ? 'Unmute alerts' : 'Mute alerts',
                        icon: Icon(
                          muted
                              ? Icons.notifications_off_rounded
                              : Icons.notifications_active_rounded,
                          size: 20,
                          color: palette.textPrimary,
                        ),
                      );
                    },
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.subtleFill,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      '${_contacts.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (String value) {
                setState(() {
                  _searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search people...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.trim().isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
              ),
            ),
            if (!_chat.isAvailable) ...<Widget>[
              const SizedBox(height: 10),
              const InlineBanner(
                message:
                    'Realtime messaging is not configured yet. Add your '
                    'Supabase URL and anon key to enable live chat.',
                type: InlineBannerType.info,
              ),
            ],
            if (_contactsError != null) ...<Widget>[
              const SizedBox(height: 10),
              InlineBanner(
                message: _contactsError!,
                onDismiss: () {
                  setState(() {
                    _contactsError = null;
                  });
                },
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF22C55E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'ACTIVE NOW',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (online.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'No one is active right now.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: online.length,
                  separatorBuilder: (BuildContext context, int index) {
                    return const SizedBox(width: 10);
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final ChatContact contact = online[index];
                    return _ActiveContactChip(
                      contact: contact,
                      isOnline: true,
                      isSelected: contact.id == _selectedContactId,
                      onTap: () {
                        _selectContact(contact);
                      },
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Expanded(
              child: _isLoadingContacts
                  ? const Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (visible.isEmpty
                        ? _buildNoContacts()
                        : ListView.builder(
                            padding: EdgeInsets.zero,
                            itemCount: visible.length,
                            itemBuilder: (BuildContext context, int index) {
                              final ChatContact contact = visible[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: _ContactTile(
                                  contact: contact,
                                  isOnline: _isContactOnline(contact),
                                  presenceLabel: _contactPresenceLabel(contact),
                                  isSelected:
                                      contact.id == _selectedContactId,
                                  onTap: () {
                                    _selectContact(contact);
                                  },
                                ),
                              );
                            },
                          )),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoContacts() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.forum_outlined,
              size: 32,
              color: AppTheme.paletteOf(context).textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              _searchQuery.trim().isEmpty
                  ? 'No conversations yet'
                  : 'No matching people',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              _searchQuery.trim().isEmpty
                  ? 'Instructors and classmates will appear here.'
                  : 'Try a different name or email.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatPlaceholder() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 40,
                color: palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Select a conversation',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Pick a classmate or instructor to start chatting.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatPane(ChatContact contact, {required bool showBack}) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool online = _isContactOnline(contact);

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
      child: LiquidGlassContainer(
        borderRadius: AppRadii.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                children: <Widget>[
                  if (showBack) ...<Widget>[
                    IconButton(
                      onPressed: _closeConversation,
                      tooltip: 'Back to conversations',
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 2),
                  ],
                  _ContactAvatar(
                    contact: contact,
                    size: 42,
                    isOnline: online,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          contact.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _contactPresenceLabel(contact),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: online
                                ? palette.textPrimary
                                : palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<bool>(
                    valueListenable: AppNotificationService.instance.isMuted,
                    builder: (
                      BuildContext context,
                      bool muted,
                      Widget? child,
                    ) {
                      return IconButton(
                        onPressed: () {
                          unawaited(
                            AppNotificationService.instance.toggleMuted(),
                          );
                        },
                        tooltip: muted ? 'Unmute alerts' : 'Mute alerts',
                        icon: Icon(
                          muted
                              ? Icons.notifications_off_rounded
                              : Icons.notifications_active_rounded,
                          color: palette.textPrimary,
                        ),
                      );
                    },
                  ),
                  IconButton(
                    onPressed: () {
                      _startVideoCall(contact);
                    },
                    tooltip: 'Video call',
                    icon: Icon(
                      Icons.videocam_rounded,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: _messages.isEmpty
                  ? _buildEmptyConversation()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      itemCount: _messages.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessage message = _messages[index];
                        return _MessageBubble(
                          message: message,
                          isMine: message.senderId == widget.user.id,
                          timeLabel: _formatTime(message.createdAt),
                          onJoinCall: _joinVideoCall,
                        );
                      },
                    ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _composerController,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 1,
                      onSubmitted: (String value) {
                        _sendMessage(contact);
                      },
                      decoration: InputDecoration(
                        hintText: 'Message ${contact.displayName}...',
                        prefixIcon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: FilledButton(
                      onPressed: _isSending
                          ? null
                          : () {
                              _sendMessage(contact);
                            },
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 48),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyConversation() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.waving_hand_outlined,
              size: 34,
              color: palette.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'Start the conversation',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Send a message or tap the video icon to call.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final DateTime local = time.toLocal();
    final int hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String period = local.hour >= 12 ? 'PM' : 'AM';
    final String minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }
}

class _ContactAvatar extends StatelessWidget {
  const _ContactAvatar({
    required this.contact,
    required this.isOnline,
    this.size = 44,
  });

  final ChatContact contact;
  final bool isOnline;
  final double size;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final double dotSize = size * 0.28;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
              border: Border.all(color: palette.border),
            ),
            child: Text(
              contact.initials,
              style: TextStyle(
                fontSize: size * 0.34,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
                color: palette.onAccent,
              ),
            ),
          ),
          if (isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E),
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.canvas, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActiveContactChip extends StatelessWidget {
  const _ActiveContactChip({
    required this.contact,
    required this.isOnline,
    required this.isSelected,
    required this.onTap,
  });

  final ChatContact contact;
  final bool isOnline;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return SizedBox(
      width: 68,
      child: ReactiveGlassTap(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.button),
        baseColor: isSelected ? palette.subtleFill : Colors.transparent,
        borderColor: isSelected ? palette.border : Colors.transparent,
        semanticLabel: 'Open chat with ${contact.displayName}',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _ContactAvatar(
                contact: contact,
                isOnline: isOnline,
                size: 42,
              ),
              const SizedBox(height: 6),
              Text(
                contact.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.contact,
    required this.isOnline,
    required this.presenceLabel,
    required this.isSelected,
    required this.onTap,
  });

  final ChatContact contact;
  final bool isOnline;
  final String presenceLabel;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final String preview = contact.lastMessage == null
        ? 'No messages yet'
        : contact.lastMessage!;

    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      baseColor: isSelected ? palette.subtleFill : palette.surface,
      borderColor: isSelected ? palette.textPrimary : palette.border,
      semanticLabel: 'Open chat with ${contact.displayName}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: <Widget>[
            _ContactAvatar(
              contact: contact,
              isOnline: isOnline,
              size: 44,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          contact.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.subtleFill,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          contact.roleLabel.toUpperCase(),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    presenceLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isOnline ? palette.textPrimary : palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (contact.unreadCount > 0) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  '${contact.unreadCount}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: palette.onAccent,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.timeLabel,
    required this.onJoinCall,
  });

  final ChatMessage message;
  final bool isMine;
  final String timeLabel;
  final Future<void> Function(String url) onJoinCall;

  @override
  Widget build(BuildContext context) {
    if (message.isCallInvite) {
      return _buildCallInvite(context);
    }
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color background = isMine ? palette.accent : palette.surface;
    final Color foreground = isMine ? palette.onAccent : palette.textPrimary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(
          top: 4,
          bottom: 4,
          left: isMine ? 48 : 0,
          right: isMine ? 0 : 48,
        ),
        child: Column(
          crossAxisAlignment: isMine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              constraints: const BoxConstraints(maxWidth: 520),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(AppRadii.large),
                border: Border.all(
                  color: isMine ? palette.accent : palette.border,
                ),
              ),
              child: Text(
                message.content,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: foreground,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              timeLabel,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: palette.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallInvite(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: LiquidGlassContainer(
            borderRadius: AppRadii.large,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(AppRadii.button),
                      ),
                      child: Icon(
                        Icons.videocam_rounded,
                        size: 20,
                        color: palette.onAccent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Video Call Invitation',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  message.content,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  timeLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: message.hasCallRoom
                        ? () {
                            onJoinCall(message.callRoomUrl!);
                          }
                        : null,
                    icon: const Icon(Icons.video_call_rounded, size: 18),
                    label: const Text('Join Video Call'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
