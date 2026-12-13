/*
 * FILE: app_notification_service.dart
 * PURPOSE: Cross-platform Messenger-style alert engine for chat, video calls,
 *          and assessment updates.
 * INPUT: Notification title/body/category plus an optional tap callback.
 * PROCESS: Shows Android heads-up notifications through
 *          `flutter_local_notifications` (high-importance `eduai_alerts`
 *          channel), plays an in-memory PCM WAV two-tone chime with
 *          `audioplayers`, falls back to the system alert sound + haptics, and
 *          renders an animated Monochrome Liquid Glass top banner via the app
 *          overlay on Web and Android.
 * OUTPUT: Exposes `AppNotificationService.instance`, the shared navigator key,
 *         mute state, and `showHeadsUpNotification(...)`.
 */

import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass_container.dart';

class AppNotificationService with WidgetsBindingObserver {
  AppNotificationService._();

  static final AppNotificationService instance = AppNotificationService._();

  static const String _mutedPreferenceKey = 'chat_sound_muted';
  static const String _channelId = 'eduai_alerts';
  static const String _channelName = 'EduAI Alerts';
  static const String _channelDescription =
      'Chat messages, video calls, and assessment alerts';

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<bool> isMuted = ValueNotifier<bool>(false);

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _webUnlockPlayer = AudioPlayer();
  final Map<String, VoidCallback> _tapCallbacks = <String, VoidCallback>{};

  late final Uint8List _chimeBytes = _buildChimeWav();

  OverlayEntry? _bannerEntry;
  bool _initialized = false;
  bool _nativeReady = false;
  bool _webAudioUnlocked = false;
  bool _isForeground = true;
  AppLifecycleState? _lifecycleState;

  bool get supportsNativeHeadsUp {
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (error) {
      debugPrint('Unable to observe app lifecycle: $error');
    }

    await _loadMutePreference();

    try {
      _lifecycleState = WidgetsBinding.instance.lifecycleState;
      _isForeground =
          _lifecycleState == null || _lifecycleState == AppLifecycleState.resumed;
    } catch (error) {
      _isForeground = true;
    }

    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(0.9);
    } catch (error) {
      debugPrint('Unable to prepare alert audio player: $error');
    }

    if (kIsWeb) {
      try {
        GestureBinding.instance.pointerRouter.addGlobalRoute(_unlockWebAudio);
      } catch (error) {
        debugPrint('Unable to prepare web audio unlock: $error');
      }
    }

    if (!supportsNativeHeadsUp) {
      return;
    }

    try {
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const InitializationSettings settings = InitializationSettings(
        android: androidSettings,
      );
      await _notifications.initialize(
        settings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      await _prepareAndroidChannel();
      _nativeReady = true;
    } catch (error) {
      _nativeReady = false;
      debugPrint('Unable to initialize native notifications: $error');
    }
  }

  Future<void> _prepareAndroidChannel() async {
    final AndroidFlutterLocalNotificationsPlugin? android =
        _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return;
    }
    try {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: false,
          enableVibration: true,
          showBadge: true,
        ),
      );
    } catch (error) {
      debugPrint('Unable to create notification channel: $error');
    }
    try {
      await android.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Notification permission request failed: $error');
    }
  }

  Future<void> _loadMutePreference() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      isMuted.value = prefs.getBool(_mutedPreferenceKey) ?? false;
    } catch (error) {
      debugPrint('Unable to read mute preference: $error');
    }
  }

  Future<void> setMuted(bool muted) async {
    isMuted.value = muted;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mutedPreferenceKey, muted);
    } catch (error) {
      debugPrint('Unable to save mute preference: $error');
    }
  }

  Future<void> toggleMuted() async {
    await setMuted(!isMuted.value);
  }

  void showHeadsUpNotification({
    required String id,
    required String title,
    required String body,
    required String category,
    VoidCallback? onTap,
  }) {
    if (!isMuted.value) {
      unawaited(_playChime());
    }

    if (supportsNativeHeadsUp) {
      unawaited(
        _showNativeNotification(
          id: id,
          title: title,
          body: body,
          category: category,
          onTap: onTap,
        ),
      );
    }

    _showInAppBanner(
      title: title,
      body: body,
      category: category,
      onTap: onTap,
    );
  }

  Future<void> _showNativeNotification({
    required String id,
    required String title,
    required String body,
    required String category,
    VoidCallback? onTap,
  }) async {
    if (!_nativeReady) {
      return;
    }
    if (onTap != null) {
      _tapCallbacks[id] = onTap;
      while (_tapCallbacks.length > 40) {
        _tapCallbacks.remove(_tapCallbacks.keys.first);
      }
    }

    final AndroidNotificationCategory androidCategory =
        category == 'video_call'
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message;

    final AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: false,
      enableVibration: true,
      category: androidCategory,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(body),
    );

    try {
      await _notifications.show(
        _notificationNumericId(id),
        title,
        body,
        NotificationDetails(android: androidDetails),
        payload: id,
      );
    } catch (error) {
      debugPrint('Unable to show native notification: $error');
    }
  }

  int _notificationNumericId(String id) {
    return id.hashCode & 0x7FFFFFFF;
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final String? payload = response.payload;
    if (payload == null || payload.isEmpty) {
      return;
    }
    final VoidCallback? callback = _tapCallbacks.remove(payload);
    if (callback == null) {
      return;
    }
    try {
      callback();
    } catch (error) {
      debugPrint('Notification tap callback failed: $error');
    }
  }

  void _showInAppBanner({
    required String title,
    required String body,
    required String category,
    VoidCallback? onTap,
  }) {
    final OverlayState? overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
        final OverlayState? retry = navigatorKey.currentState?.overlay;
        if (retry != null) {
          _insertBanner(
            retry,
            title: title,
            body: body,
            category: category,
            onTap: onTap,
          );
        }
      });
      return;
    }
    _insertBanner(
      overlay,
      title: title,
      body: body,
      category: category,
      onTap: onTap,
    );
  }

  void _insertBanner(
    OverlayState overlay, {
    required String title,
    required String body,
    required String category,
    VoidCallback? onTap,
  }) {
    _bannerEntry?.remove();
    _bannerEntry = null;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext context) {
        return _HeadsUpOverlayBanner(
          title: title,
          body: body,
          category: category,
          onTap: onTap,
          onDismissed: () {
            if (identical(_bannerEntry, entry)) {
              entry.remove();
              _bannerEntry = null;
            }
          },
        );
      },
    );
    _bannerEntry = entry;
    overlay.insert(entry);
  }

  Future<void> _playChime() async {
    if (isMuted.value) {
      return;
    }
    final bool shouldVibrate = supportsNativeHeadsUp;
    try {
      await _player.stop();
      await _player.play(
        BytesSource(_chimeBytes, mimeType: 'audio/wav'),
        volume: 0.9,
      );
      if (shouldVibrate) {
        await HapticFeedback.lightImpact();
      }
    } catch (error) {
      debugPrint('Alert chime unavailable, using system sound: $error');
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (soundError) {
        debugPrint('System alert sound unavailable: $soundError');
      }
      try {
        await HapticFeedback.mediumImpact();
      } catch (hapticError) {
        debugPrint('Haptic feedback unavailable: $hapticError');
      }
    }
  }

  void _unlockWebAudio(PointerEvent event) {
    if (_webAudioUnlocked) {
      return;
    }
    _webAudioUnlocked = true;
    try {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_unlockWebAudio);
    } catch (error) {
      debugPrint('Unable to remove web audio unlock listener: $error');
    }
    unawaited(_primeWebAudio());
  }

  Future<void> _primeWebAudio() async {
    try {
      await _webUnlockPlayer.play(
        BytesSource(_chimeBytes, mimeType: 'audio/wav'),
        volume: 0,
      );
      await _webUnlockPlayer.stop();
    } catch (error) {
      debugPrint('Unable to unlock web audio: $error');
    }
  }

  Uint8List _buildChimeWav() {
    const int sampleRate = 44100;
    const int channelCount = 1;
    const int bitsPerSample = 16;
    final List<double> samples = <double>[];

    void addTone(double frequency, double seconds) {
      final int sampleCount = (sampleRate * seconds).round();
      final int fadeSamples = math.max(1, (sampleRate * 0.012).round());
      for (int index = 0; index < sampleCount; index = index + 1) {
        double envelope = 1;
        if (index < fadeSamples) {
          envelope = index / fadeSamples;
        }
        final int remaining = sampleCount - index - 1;
        if (remaining < fadeSamples) {
          envelope = math.min(envelope, remaining / fadeSamples);
        }
        final double wave = math.sin(
          2 * math.pi * frequency * (index / sampleRate),
        );
        samples.add(wave * 0.28 * envelope);
      }
    }

    void addSilence(double seconds) {
      final int sampleCount = (sampleRate * seconds).round();
      for (int index = 0; index < sampleCount; index = index + 1) {
        samples.add(0);
      }
    }

    addTone(880, 0.15);
    addSilence(0.025);
    addTone(1318.51, 0.21);

    final int dataSize = samples.length * channelCount * (bitsPerSample ~/ 8);
    final ByteData data = ByteData(44 + dataSize);

    void writeAscii(int offset, String value) {
      for (int index = 0; index < value.length; index = index + 1) {
        data.setUint8(offset + index, value.codeUnitAt(index));
      }
    }

    writeAscii(0, 'RIFF');
    data.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, channelCount, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(
      28,
      sampleRate * channelCount * (bitsPerSample ~/ 8),
      Endian.little,
    );
    data.setUint16(32, channelCount * (bitsPerSample ~/ 8), Endian.little);
    data.setUint16(34, bitsPerSample, Endian.little);
    writeAscii(36, 'data');
    data.setUint32(40, dataSize, Endian.little);

    int offset = 44;
    for (final double sample in samples) {
      final double clamped = sample.clamp(-1.0, 1.0);
      final int value = (clamped * 32767).round();
      data.setInt16(offset, value, Endian.little);
      offset = offset + 2;
    }

    return data.buffer.asUint8List();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _isForeground = state == AppLifecycleState.resumed;
  }

  bool get isForeground {
    return _isForeground;
  }
}

class _HeadsUpOverlayBanner extends StatefulWidget {
  const _HeadsUpOverlayBanner({
    required this.title,
    required this.body,
    required this.category,
    required this.onDismissed,
    this.onTap,
  });

  final String title;
  final String body;
  final String category;
  final VoidCallback onDismissed;
  final VoidCallback? onTap;

  @override
  State<_HeadsUpOverlayBanner> createState() => _HeadsUpOverlayBannerState();
}

class _HeadsUpOverlayBannerState extends State<_HeadsUpOverlayBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _autoDismissTimer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    unawaited(_controller.forward());
    _autoDismissTimer = Timer(const Duration(seconds: 4), _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_closing) {
      return;
    }
    _closing = true;
    _autoDismissTimer?.cancel();
    if (mounted) {
      await _controller.reverse();
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  Future<void> _handleTap() async {
    final VoidCallback? callback = widget.onTap;
    await _dismiss();
    if (callback == null) {
      return;
    }
    try {
      callback();
    } catch (error) {
      debugPrint('Heads-up banner tap callback failed: $error');
    }
  }

  IconData get _categoryIcon {
    final String category = widget.category.toLowerCase().trim();
    if (category == 'video_call') {
      return Icons.videocam_rounded;
    }
    if (category == 'assessment') {
      return Icons.assignment_rounded;
    }
    if (category == 'submission') {
      return Icons.upload_file_rounded;
    }
    if (category == 'grade') {
      return Icons.grading_rounded;
    }
    return Icons.chat_bubble_rounded;
  }

  String get _categoryLabel {
    final String category = widget.category.toLowerCase().trim();
    if (category == 'video_call') {
      return 'VIDEO CALL';
    }
    if (category == 'assessment') {
      return 'ASSESSMENT';
    }
    if (category == 'submission') {
      return 'SUBMISSION';
    }
    if (category == 'grade') {
      return 'RESULT';
    }
    return 'MESSAGE';
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _fade,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Material(
                color: Colors.transparent,
                child: LiquidGlassContainer(
                  borderRadius: AppRadii.card,
                  padding: const EdgeInsets.all(12),
                  child: InkWell(
                    onTap: _handleTap,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(AppRadii.button),
                          ),
                          child: Icon(
                            _categoryIcon,
                            size: 21,
                            color: palette.onAccent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      widget.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _categoryLabel,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: _dismiss,
                          tooltip: 'Dismiss alert',
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
