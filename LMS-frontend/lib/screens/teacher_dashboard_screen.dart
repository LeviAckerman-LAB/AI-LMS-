/*
 * FILE: teacher_dashboard_screen.dart
 * PURPOSE: Monochrome Liquid Glass faculty workspace for managing courses,
 *          enrollment codes, lecture uploads, and assessments.
 * INPUT: Authenticated instructor `UserProfile`, course and enrollment APIs,
 *        `getCourseAssessments()`, `uploadAssessment()`, and exam lifecycle
 *        endpoints.
 * PROCESS: Renders a `GlassNavShell` with a frosted sidebar, course grid with
 *          copyable enrollment codes, an upload policy card, and an Assessments
 *          page with upload, AI generation, publish, delete, and download.
 * OUTPUT: Navigates to `TeacherCourseScreen`, opens the AI generator modal, or
 *         signs out to `LoginScreen`.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/course.dart';
import '../models/enrollment.dart';
import '../models/exam_lifecycle.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../services/assessment_notification_watcher.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_exam_generator_modal.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/assessment_schedule_dialog.dart';
import '../widgets/assessment_upload_sheet.dart';
import '../widgets/course_card_skeleton.dart';
import '../widgets/glass_nav_shell.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/status_views.dart';
import '../widgets/teacher_assessments_table.dart';
import '../widgets/teacher_submissions_sheet.dart';
import 'login_screen.dart';
import 'messages_screen.dart';
import 'teacher_course_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key, required this.user});

  final UserProfile user;

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Course> _courses = <Course>[];
  List<TeacherAssessmentEntry> _assessmentEntries = <TeacherAssessmentEntry>[];
  final Map<String, EnrollmentCodeStatus> _codeStatuses =
      <String, EnrollmentCodeStatus>{};

  bool _isLoading = true;
  bool _isLoadingAssessments = false;
  bool _isUploadingAssessment = false;
  bool _isCreating = false;
  int _selectedIndex = 0;
  String _searchQuery = '';
  String? _errorMessage;
  String? _copyingCourseId;

  static const List<GlassNavItem> _navItems = <GlassNavItem>[
    GlassNavItem(
      label: 'Faculty Courses',
      icon: Icons.co_present_outlined,
      selectedIcon: Icons.co_present_rounded,
    ),
    GlassNavItem(
      label: 'Assessments',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
    ),
    GlassNavItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
    GlassNavItem(
      label: 'Messages',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    ChatService.instance.totalUnreadCount.addListener(_onUnreadCountChanged);
    unawaited(
      ChatService.instance.startGlobalMessageListener(
        widget.user.id,
        getActiveContactId: () => ChatService.instance.activeContactId,
        onOpenMessages: _openMessages,
      ),
    );
    unawaited(
      AssessmentNotificationWatcher.instance.start(
        user: widget.user,
        onOpenAssessments: _openAssessments,
      ),
    );
    _loadCourses();
  }

  @override
  void dispose() {
    ChatService.instance.totalUnreadCount.removeListener(
      _onUnreadCountChanged,
    );
    unawaited(ChatService.instance.stopGlobalMessageListener());
    unawaited(AssessmentNotificationWatcher.instance.stop());
    _searchController.dispose();
    super.dispose();
  }

  void _onUnreadCountChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _openMessages() {
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedIndex = 3;
    });
  }

  void _openAssessments() {
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedIndex = 1;
    });
    unawaited(_loadAssessments(_courses));
  }

  Future<void> _loadCourses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final List<Course> courses = await ApiService.instance.getMyCourses();
      if (!mounted) {
        return;
      }
      setState(() {
        _courses = courses;
        _isLoading = false;
      });
      unawaited(_loadCodeStatuses(courses));
      unawaited(_loadAssessments(courses));
      unawaited(
        AssessmentNotificationWatcher.instance.refresh(
          courses: <String, String>{
            for (final Course course in courses)
              if (course.isOwned) course.id: course.title,
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 401) {
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = 'We could not load your courses right now.';
      });
    }
  }

  Future<void> _loadCodeStatuses(List<Course> courses) async {
    for (final Course course in courses.take(10)) {
      try {
        final EnrollmentCodeStatus status = await ApiService.instance
            .getEnrollmentCodeStatus(course.id);
        if (!mounted) {
          return;
        }
        setState(() {
          _codeStatuses[course.id] = status;
        });
      } catch (error) {
        continue;
      }
    }
  }

  Future<void> _loadAssessments([List<Course>? courses]) async {
    final List<Course> source = courses ?? _courses;
    if (source.isEmpty) {
      if (mounted) {
        setState(() {
          _assessmentEntries = <TeacherAssessmentEntry>[];
          _isLoadingAssessments = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingAssessments = true;
      });
    }

    final List<TeacherAssessmentEntry> collected = <TeacherAssessmentEntry>[];
    for (final Course course in source) {
      try {
        final List<ExamSummary> assessments = await ApiService.instance
            .getCourseAssessments(course.id);
        for (final ExamSummary assessment in assessments) {
          collected.add(
            TeacherAssessmentEntry(course: course, assessment: assessment),
          );
        }
      } catch (error) {
        continue;
      }
    }

    collected.sort((TeacherAssessmentEntry a, TeacherAssessmentEntry b) {
      final String aDate = a.assessment.createdAt ?? '';
      final String bDate = b.assessment.createdAt ?? '';
      return bDate.compareTo(aDate);
    });

    if (!mounted) {
      return;
    }
    setState(() {
      _assessmentEntries = collected;
      _isLoadingAssessments = false;
    });
  }

  Future<void> _handleSessionExpired() async {
    unawaited(ChatService.instance.stopGlobalMessageListener());
    unawaited(AssessmentNotificationWatcher.instance.stop());
    await ApiService.instance.clearSession();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const LoginScreen(
            initialMessage: 'Your session expired. Please sign in again.',
          );
        },
      ),
      (Route<dynamic> route) => false,
    );
  }

  Future<void> _createCourse() async {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();

    final bool? shouldCreate = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LiquidGlassContainer(
              borderRadius: AppRadii.dialog,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Create a course',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop(false);
                        },
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Set the course shell first. Add lectures and assessments next.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleController,
                    autofocus: true,
                    maxLength: 200,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Course title',
                      hintText: 'Introduction to Statistics',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'What will students learn?',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop(false);
                          },
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop(true);
                          },
                          child: const Text('Create course'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final String title = titleController.text.trim();
    final String description = descriptionController.text.trim();
    titleController.dispose();
    descriptionController.dispose();

    if (shouldCreate != true) {
      return;
    }
    if (title.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a course title.';
      });
      return;
    }

    setState(() {
      _isCreating = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.createCourse(
        title: title,
        description: description,
      );
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Course created. Share the enrollment code with your students.',
        type: AppSnackBarType.success,
      );
      await _loadCourses();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'We could not create that course.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  Future<void> _copyEnrollmentCode(Course course) async {
    setState(() {
      _copyingCourseId = course.id;
    });
    try {
      final EnrollmentCode code = await ApiService.instance
          .createEnrollmentCode(course.id);
      await Clipboard.setData(ClipboardData(text: code.code));
      if (!mounted) {
        return;
      }
      HapticFeedback.lightImpact();
      showAppSnackBar(
        context,
        'New enrollment code copied: ${code.code}. Previous code retired.',
        type: AppSnackBarType.success,
      );
      setState(() {
        _codeStatuses[course.id] = EnrollmentCodeStatus(
          courseId: code.courseId,
          hasCode: true,
          codeHint: code.codeHint,
          isOpen: code.isOpen,
          enrolledCount: code.enrolledCount,
          expiresAt: code.expiresAt,
          maxStudents: code.maxStudents,
          createdAt: code.createdAt,
          updatedAt: code.updatedAt,
        );
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'We could not copy the enrollment code.',
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _copyingCourseId = null;
        });
      }
    }
  }

  Future<void> _openCourse(Course course) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return TeacherCourseScreen(course: course);
        },
      ),
    );
    if (!mounted) {
      return;
    }
    await _loadCourses();
  }

  Future<void> _openGenerator(Course course) async {
    final bool? published = await showAiExamGeneratorModal(
      context,
      course: course,
    );
    if (!mounted) {
      return;
    }
    if (published == true) {
      showAppSnackBar(
        context,
        'Assessment published. Students can open it now.',
        type: AppSnackBarType.success,
      );
      await _loadCourses();
    }
  }

  Future<void> _uploadAssessment() async {
    if (_courses.isEmpty) {
      showAppSnackBar(
        context,
        'Create a course before uploading an assessment.',
        type: AppSnackBarType.error,
      );
      return;
    }

    final AssessmentUploadDraft? draft = await showAssessmentUploadSheet(
      context,
      courses: _courses,
    );
    if (draft == null) {
      return;
    }

    setState(() {
      _isUploadingAssessment = true;
    });

    try {
      await ApiService.instance.uploadAssessment(
        courseId: draft.courseId,
        title: draft.title,
        assessmentType: draft.assessmentType,
        timeLimitMinutes: draft.timeLimitMinutes,
        instructions: draft.instructions,
        fileName: draft.fileName,
        bytes: draft.bytes,
        availableFrom: draft.availableFrom,
        dueAt: draft.dueAt,
        isPublished: draft.isPublished,
      );
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Assessment uploaded successfully.',
        type: AppSnackBarType.success,
      );
      await _loadAssessments();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'We could not upload that assessment.',
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingAssessment = false;
        });
      }
    }
  }

  Future<void> _editAssessmentSchedule(TeacherAssessmentEntry entry) async {
    final AssessmentScheduleDraft? draft = await showAssessmentScheduleDialog(
      context,
      title: entry.assessment.title,
      availableFrom: entry.assessment.availableFrom,
      dueAt: entry.assessment.dueAt,
      timeLimitMinutes: entry.assessment.timeLimitMinutes,
    );
    if (draft == null) {
      return;
    }

    try {
      await ApiService.instance.updateAssessmentSchedule(
        assessmentId: entry.assessment.id,
        timeLimitMinutes: draft.timeLimitMinutes,
        availableFrom: draft.availableFrom ?? '',
        dueAt: draft.dueAt ?? '',
      );
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Assessment schedule updated.',
        type: AppSnackBarType.success,
      );
      await _loadAssessments();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Could not update the assessment schedule.',
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _openAssessmentResults(TeacherAssessmentEntry entry) async {
    await showTeacherSubmissionsSheet(context, exam: entry.assessment);
    if (!mounted) {
      return;
    }
    await _loadAssessments();
  }

  Future<void> _downloadAssessment(TeacherAssessmentEntry entry) async {
    if (!entry.assessment.hasAttachment) {
      return;
    }
    try {
      final String url = await ApiService.instance.getAssessmentAttachmentUrl(
        entry.assessment.id,
      );
      await launchUrl(Uri.parse(url), mode: LaunchMode.platformDefault);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Could not open the assessment attachment.',
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _toggleAssessmentPublish(TeacherAssessmentEntry entry) async {
    String targetStatus = 'published';
    if (entry.assessment.isPublished) {
      targetStatus = 'draft';
    }

    try {
      await ApiService.instance.updateExamStatus(
        entry.assessment.id,
        targetStatus,
      );
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        targetStatus == 'published'
            ? 'Assessment published.'
            : 'Assessment moved back to draft.',
        type: AppSnackBarType.success,
      );
      await _loadAssessments();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Could not update the assessment.',
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _deleteAssessment(TeacherAssessmentEntry entry) async {
    final bool? shouldDelete = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: LiquidGlassContainer(
              borderRadius: AppRadii.dialog,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Delete assessment?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${entry.assessment.title} and all of its student attempts '
                    'will be removed.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop(false);
                          },
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop(true);
                          },
                          child: const Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (shouldDelete != true) {
      return;
    }

    try {
      await ApiService.instance.deleteExam(entry.assessment.id);
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Assessment deleted.',
        type: AppSnackBarType.success,
      );
      await _loadAssessments();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.message, type: AppSnackBarType.error);
    } catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        'Could not delete the assessment.',
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _chooseCourseForGeneration() async {
    if (_courses.isEmpty) {
      showAppSnackBar(
        context,
        'Create a course before generating an assessment.',
        type: AppSnackBarType.error,
      );
      return;
    }
    if (_courses.length == 1) {
      await _openGenerator(_courses.first);
      return;
    }

    final Course? course = await showDialog<Course>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LiquidGlassContainer(
              borderRadius: AppRadii.dialog,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Choose a course',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  for (final Course item in _courses)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.school_outlined),
                      title: Text(item.title),
                      subtitle: Text(item.description),
                      onTap: () {
                        Navigator.of(context).pop(item);
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (course == null) {
      return;
    }
    await _openGenerator(course);
  }

  Future<void> _confirmLogout() async {
    final bool? shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: LiquidGlassContainer(
              borderRadius: AppRadii.dialog,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppTheme.paletteOf(context).accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      color: AppTheme.paletteOf(context).onAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sign out?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your secure session will be cleared from this device.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop(false);
                          },
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop(true);
                          },
                          child: const Text('Sign out'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (shouldLogout != true) {
      return;
    }
    unawaited(ChatService.instance.stopGlobalMessageListener());
    unawaited(AssessmentNotificationWatcher.instance.stop());
    await ApiService.instance.logout();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const LoginScreen();
        },
      ),
      (Route<dynamic> route) => false,
    );
  }

  List<Course> get _filteredCourses {
    final String query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return _courses;
    }
    final List<Course> matches = <Course>[];
    for (final Course course in _courses) {
      final String title = course.title.toLowerCase();
      final String description = course.description.toLowerCase();
      if (title.contains(query) || description.contains(query)) {
        matches.add(course);
      }
    }
    return matches;
  }

  int get _openCodeCount {
    int count = 0;
    for (final EnrollmentCodeStatus status in _codeStatuses.values) {
      if (status.hasCode && status.isOpen) {
        count = count + 1;
      }
    }
    return count;
  }

  String get _pageTitle {
    if (_selectedIndex == 1) {
      return 'Assessments';
    }
    if (_selectedIndex == 2) {
      return 'Settings';
    }
    if (_selectedIndex == 3) {
      return 'Messages';
    }
    return 'Faculty Courses';
  }

  String get _breadcrumb {
    if (_selectedIndex == 1) {
      return 'Teacher Dashboard / Assessments';
    }
    if (_selectedIndex == 2) {
      return 'Teacher Dashboard / Settings';
    }
    if (_selectedIndex == 3) {
      return 'Teacher Dashboard / Messages';
    }
    return 'Teacher Dashboard / Courses';
  }

  @override
  Widget build(BuildContext context) {
    return GlassNavShell(
      user: widget.user,
      title: _pageTitle,
      breadcrumb: _breadcrumb,
      roleBadge: 'INSTRUCTOR',
      navItems: _navItems,
      selectedIndex: _selectedIndex,
      onSelectIndex: (int index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      onLogout: _confirmLogout,
      navBadges: <int, int>{
        3: ChatService.instance.totalUnreadCount.value,
      },
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_selectedIndex == 1) {
      return _buildAssessmentsPage();
    }
    if (_selectedIndex == 2) {
      return _buildSettingsPage();
    }
    if (_selectedIndex == 3) {
      return MessagesScreen(user: widget.user);
    }
    return _buildCoursesPage();
  }

  Widget _scroll(List<Widget> children) {
    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoursesPage() {
    final List<Course> visible = _filteredCourses;

    return _scroll(<Widget>[
      _buildCoursesHeader(),
      const SizedBox(height: 18),
      if (_errorMessage != null) ...<Widget>[
        InlineBanner(
          message: _errorMessage!,
          onDismiss: () {
            setState(() {
              _errorMessage = null;
            });
          },
        ),
        const SizedBox(height: 16),
      ],
      _buildStatsRow(),
      const SizedBox(height: 20),
      _buildSearchRow(),
      const SizedBox(height: 20),
      Row(
        children: <Widget>[
          Text(
            _searchQuery.trim().isEmpty ? 'Active courses' : 'Search results',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(width: 10),
          _CountPill(count: visible.length),
        ],
      ),
      const SizedBox(height: 10),
      if (_isLoading)
        const CourseListSkeleton(itemCount: 4)
      else if (_courses.isEmpty)
        EmptyState(
          icon: Icons.add_business_outlined,
          title: 'Create your first course',
          message:
              'Create a course, share the enrollment code with students, and upload lecture PDFs.',
          actionLabel: 'New course',
          actionIcon: Icons.add_rounded,
          onAction: _createCourse,
        )
      else if (visible.isEmpty)
        EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No matching courses',
          message: 'Nothing matched "$_searchQuery".',
          actionLabel: 'Clear search',
          actionIcon: Icons.close_rounded,
          onAction: () {
            _searchController.clear();
            setState(() {
              _searchQuery = '';
            });
          },
        )
      else
        _buildCourseGrid(visible),
    ]);
  }

  Widget _buildCoursesHeader() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Widget titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'FACULTY WORKSPACE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            color: palette.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Teach and assess',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Hello, ${widget.user.firstName}. Manage courses, enrollment '
          'codes, lecture uploads, and assessments.',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
        ),
      ],
    );
    final Widget createButton = FilledButton.icon(
      onPressed: _isCreating ? null : _createCourse,
      icon: Icon(
        _isCreating ? Icons.hourglass_top_rounded : Icons.add_rounded,
        size: 18,
      ),
      label: Text(_isCreating ? 'Creating...' : 'New course'),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              titleBlock,
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, height: 48, child: createButton),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(child: titleBlock),
            const SizedBox(width: 16),
            SizedBox(height: 48, child: createButton),
          ],
        );
      },
    );
  }

  Widget _buildStatsRow() {
    final List<Widget> cards = <Widget>[
      _StatCard(
        label: 'Courses',
        value: '${_courses.length}',
        icon: Icons.co_present_outlined,
      ),
      _StatCard(
        label: 'Open codes',
        value: '$_openCodeCount',
        icon: Icons.vpn_key_outlined,
      ),
      _StatCard(
        label: 'Assessments',
        value: '${_assessmentEntries.length}',
        icon: Icons.assignment_outlined,
      ),
      _StatCard(
        label: 'Max upload',
        value: '50 MB',
        icon: Icons.upload_file_outlined,
      ),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 880
            ? 4
            : (constraints.maxWidth >= 520 ? 2 : 1);
        const double spacing = 12;
        final double width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final Widget card in cards)
              SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  Widget _buildSearchRow() {
    final Widget searchField = _buildSearchField();
    final Widget refreshButton = IconButton(
      onPressed: _loadCourses,
      tooltip: 'Refresh courses',
      icon: const Icon(Icons.refresh_rounded, size: 20),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              searchField,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: refreshButton),
            ],
          );
        }
        return Row(
          children: <Widget>[
            Expanded(child: searchField),
            const SizedBox(width: 12),
            refreshButton,
          ],
        );
      },
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (String value) {
        setState(() {
          _searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search courses by title or description...',
        prefixIcon: const Icon(Icons.search_rounded),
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
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }

  Widget _buildCourseGrid(List<Course> courses) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        int columns = 1;
        if (constraints.maxWidth >= 1080) {
          columns = 3;
        } else if (constraints.maxWidth >= 680) {
          columns = 2;
        }
        const double spacing = 16;
        final double width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final Course course in courses)
              SizedBox(
                width: width,
                child: _TeacherCourseCard(
                  course: course,
                  codeStatus: _codeStatuses[course.id],
                  isCopying: _copyingCourseId == course.id,
                  onOpen: () {
                    _openCourse(course);
                  },
                  onCopyCode: () {
                    _copyEnrollmentCode(course);
                  },
                  onGenerate: () {
                    _openGenerator(course);
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAssessmentsPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.textPrimary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ASSESSMENTS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Assessments, quizzes, and activities.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              'Upload a prepared assessment file or generate one from a lecture. '
              'Publish when you are ready for students to open it.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          FilledButton.icon(
            onPressed: _isUploadingAssessment ? null : _uploadAssessment,
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: Text(
              _isUploadingAssessment ? 'Uploading...' : 'Upload assessment',
            ),
          ),
          OutlinedButton.icon(
            onPressed: _chooseCourseForGeneration,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Generate with AI'),
          ),
          IconButton(
            onPressed: () {
              _loadAssessments();
            },
            tooltip: 'Refresh assessments',
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (_isLoading || _isLoadingAssessments)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      if (!_isLoading && _courses.isEmpty)
        EmptyState(
          icon: Icons.assignment_outlined,
          title: 'No courses yet',
          message: 'Create a course before adding assessments.',
          actionLabel: 'New course',
          actionIcon: Icons.add_rounded,
          onAction: _createCourse,
        )
      else if (!_isLoading)
        TeacherAssessmentsTable(
          entries: _assessmentEntries,
          onViewResults: _openAssessmentResults,
          onDownload: _downloadAssessment,
          onEditSchedule: _editAssessmentSchedule,
          onTogglePublish: _toggleAssessmentPublish,
          onDelete: _deleteAssessment,
        ),
    ]);
  }

  Widget _buildSettingsPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.textPrimary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'SETTINGS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Instructor account.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Review your teaching profile, appearance, and secure session.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
      const SizedBox(height: 18),
      LiquidGlassContainer(
        borderRadius: AppRadii.card,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                  child: Text(
                    widget.user.initials,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: palette.onAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.user.displayName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.user.email,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.subtleFill,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    widget.user.roleLabel.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Appearance',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Switch between Light and Dark monochrome.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const ThemeToggleButton(compact: true),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Icon(
                  Icons.shield_outlined,
                  size: 18,
                  color: palette.textPrimary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Secured',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _confirmLogout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 17, color: palette.textMuted),
              const Spacer(),
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontSize: 26),
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: palette.subtleFill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
      ),
    );
  }
}

class _TeacherCourseCard extends StatelessWidget {
  const _TeacherCourseCard({
    required this.course,
    required this.codeStatus,
    required this.isCopying,
    required this.onOpen,
    required this.onCopyCode,
    required this.onGenerate,
  });

  final Course course;
  final EnrollmentCodeStatus? codeStatus;
  final bool isCopying;
  final VoidCallback onOpen;
  final VoidCallback onCopyCode;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final String codeLabel;
    if (codeStatus == null) {
      codeLabel = 'Code loading...';
    } else if (codeStatus!.hasCode) {
      final String? hint = codeStatus!.codeHint;
      if (hint != null && hint.trim().isNotEmpty) {
        codeLabel = hint;
      } else {
        codeLabel = 'Code active';
      }
    } else {
      codeLabel = 'No code yet';
    }

    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                child: Icon(
                  Icons.co_present_rounded,
                  size: 21,
                  color: palette.onAccent,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.subtleFill,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  course.statusLabel.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            course.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            course.description.trim().isEmpty
                ? 'No course description provided.'
                : course.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.vpn_key_outlined,
                  size: 16,
                  color: palette.textPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    codeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                isCopying
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        onPressed: onCopyCode,
                        tooltip: 'Regenerate and copy enrollment code',
                        icon: const Icon(Icons.autorenew_rounded, size: 18),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Widget manageButton = SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: onOpen,
                  child: const Text('Manage course'),
                ),
              );
              final Widget examButton = SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: onGenerate,
                  child: const Text('AI Exam'),
                ),
              );
              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    manageButton,
                    const SizedBox(height: 8),
                    examButton,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: manageButton),
                  const SizedBox(width: 8),
                  examButton,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
