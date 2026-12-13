/*
 * FILE: courses_dashboard_screen.dart
 * PURPOSE: Canonical Monochrome Liquid Glass student workspace. Hosts the
 *          dashboard, course library, AI assessments, lecture repository,
 *          performance insights, and account settings for a signed-in student.
 * INPUT: Authenticated student `UserProfile`, `getMyCourses()`,
 *        `getMyResults()`, `getCourseExams()`, and `joinCourseByCode()`.
 * PROCESS: Loads courses and results, hydrates a lightweight upcoming-exam rail
 *          from published course exams, and renders a `GlassNavShell` with a
 *          frosted sidebar, breadcrumb top bar, search, and course grid.
 * OUTPUT: Navigates to `StudentCourseScreen`, `AttemptResultScreen`, or
 *         `LoginScreen`.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/course.dart';
import '../models/exam_lifecycle.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../services/assessment_notification_watcher.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/course_card_skeleton.dart';
import '../widgets/glass_nav_shell.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/reactive_glass_tap.dart';
import '../widgets/status_views.dart';
import '../widgets/student_assessments_table.dart';
import 'attempt_result_screen.dart';
import 'login_screen.dart';
import 'messages_screen.dart';
import 'student_course_screen.dart';
import 'take_exam_screen.dart';

class CoursesDashboardScreen extends StatefulWidget {
  const CoursesDashboardScreen({super.key, required this.user});

  final UserProfile user;

  @override
  State<CoursesDashboardScreen> createState() => _CoursesDashboardScreenState();
}

class _UpcomingExam {
  const _UpcomingExam({required this.course, required this.exam});

  final Course course;
  final ExamSummary exam;
}

class _CoursesDashboardScreenState extends State<CoursesDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Course> _courses = <Course>[];
  List<MyExamResult> _results = <MyExamResult>[];
  List<_UpcomingExam> _upcomingExams = <_UpcomingExam>[];
  List<StudentAssessmentEntry> _assessmentEntries =
      <StudentAssessmentEntry>[];

  bool _isLoading = true;
  bool _isLoadingAssessments = false;
  bool _isJoining = false;
  int _selectedIndex = 0;
  String _searchQuery = '';
  String? _errorMessage;

  static const List<GlassNavItem> _navItems = <GlassNavItem>[
    GlassNavItem(
      label: 'Dashboard',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard_rounded,
    ),
    GlassNavItem(
      label: 'My Courses',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    GlassNavItem(
      label: 'Assessments',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
    ),
    GlassNavItem(
      label: 'Lecture Repository',
      icon: Icons.folder_copy_outlined,
      selectedIcon: Icons.folder_copy_rounded,
    ),
    GlassNavItem(
      label: 'Performance Insights',
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights_rounded,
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
    _loadData();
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
      _selectedIndex = 6;
    });
  }

  void _openAssessments() {
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedIndex = 2;
    });
    unawaited(_loadAssessmentEntries(_courses));
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<Course> courses = await ApiService.instance.getMyCourses();
      final List<MyExamResult> results =
          await ApiService.instance.getMyResults();
      if (!mounted) {
        return;
      }
      setState(() {
        _courses = courses;
        _results = results;
        _isLoading = false;
      });
      unawaited(_loadUpcomingExams(courses));
      unawaited(_loadAssessmentEntries(courses));
      unawaited(
        AssessmentNotificationWatcher.instance.refresh(
          courses: <String, String>{
            for (final Course course in courses)
              if (course.isEnrolled) course.id: course.title,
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
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'We could not load your workspace right now.';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadUpcomingExams(List<Course> courses) async {
    final List<Course> targets = <Course>[];
    for (final Course course in courses) {
      if (course.isEnrolled || course.isOwned) {
        targets.add(course);
      }
      if (targets.length >= 6) {
        break;
      }
    }
    if (targets.isEmpty) {
      return;
    }

    final List<Future<List<_UpcomingExam>>> futures =
        <Future<List<_UpcomingExam>>>[];
    for (final Course course in targets) {
      futures.add(_examsForCourse(course));
    }

    final List<List<_UpcomingExam>> groups = await Future.wait(futures);
    final List<_UpcomingExam> collected = <_UpcomingExam>[];
    for (final List<_UpcomingExam> group in groups) {
      collected.addAll(group);
    }
    collected.sort((_UpcomingExam a, _UpcomingExam b) {
      final String left = a.exam.createdAt ?? '';
      final String right = b.exam.createdAt ?? '';
      return right.compareTo(left);
    });

    if (!mounted) {
      return;
    }
    setState(() {
      _upcomingExams = collected;
    });
  }

  Future<List<_UpcomingExam>> _examsForCourse(Course course) async {
    try {
      final List<ExamSummary> exams = await ApiService.instance.getCourseExams(
        course.id,
      );
      final List<_UpcomingExam> published = <_UpcomingExam>[];
      for (final ExamSummary exam in exams) {
        if (exam.isOpenNow) {
          published.add(_UpcomingExam(course: course, exam: exam));
        }
      }
      return published;
    } catch (error) {
      return <_UpcomingExam>[];
    }
  }

  Future<void> _loadAssessmentEntries(List<Course> courses) async {
    if (mounted) {
      setState(() {
        _isLoadingAssessments = true;
      });
    }

    final List<StudentAssessmentEntry> collected =
        <StudentAssessmentEntry>[];
    for (final Course course in courses) {
      try {
        final List<ExamSummary> assessments = await ApiService.instance
            .getCourseAssessments(course.id);
        for (final ExamSummary assessment in assessments) {
          collected.add(
            StudentAssessmentEntry(
              course: course,
              assessment: assessment,
              result: _resultForExamId(assessment.id),
            ),
          );
        }
      } catch (error) {
        continue;
      }
    }

    collected.sort((StudentAssessmentEntry a, StudentAssessmentEntry b) {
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

  MyExamResult? _resultForExamId(String examId) {
    for (final MyExamResult result in _results) {
      if (result.examId == examId) {
        return result;
      }
    }
    return null;
  }

  Future<void> _openAssessment(StudentAssessmentEntry entry) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return TakeExamScreen(exam: entry.assessment);
        },
      ),
    );
    if (!mounted) {
      return;
    }
    await _loadData();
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

  Future<void> _joinCourse() async {
    final TextEditingController controller = TextEditingController();
    final String? code = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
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
                          'Join a course',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the enrollment code shared by your instructor.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Enrollment code',
                      hintText: 'ABCD-EFGH',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                    onSubmitted: (String value) {
                      Navigator.of(context).pop(value);
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop(controller.text);
                          },
                          child: const Text('Join'),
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

    controller.dispose();
    if (code == null || code.trim().length < 4) {
      return;
    }

    setState(() {
      _isJoining = true;
    });

    try {
      final Course course = await ApiService.instance.joinCourseByCode(code);
      if (!mounted) {
        return;
      }
      HapticFeedback.lightImpact();
      showAppSnackBar(
        context,
        'Joined ${course.title}.',
        type: AppSnackBarType.success,
      );
      await _loadData();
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
        'We could not join that course. Please try again.',
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  Future<void> _openCourse(Course course) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return StudentCourseScreen(course: course, user: widget.user);
        },
      ),
    );
    if (!mounted) {
      return;
    }
    await _loadData();
  }

  Future<void> _openResult(MyExamResult result) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AttemptResultScreen(attemptId: result.attemptId);
        },
      ),
    );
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

  int get _completedCount {
    int count = 0;
    for (final Course course in _courses) {
      if (course.isCompleted) {
        count = count + 1;
      }
    }
    return count;
  }

  int get _averageScore {
    int scored = 0;
    int total = 0;
    for (final MyExamResult result in _results) {
      final double? maximum = result.maximumScore;
      if (result.score != null && maximum != null) {
        if (maximum > 0) {
          scored = scored + 1;
          total = total + ((result.score! / maximum) * 100).round();
        }
      }
    }
    if (scored == 0) {
      return 0;
    }
    return (total / scored).round();
  }

  String get _pageTitle {
    if (_selectedIndex == 1) {
      return 'My Courses';
    }
    if (_selectedIndex == 2) {
      return 'Assessments';
    }
    if (_selectedIndex == 3) {
      return 'Lecture Repository';
    }
    if (_selectedIndex == 4) {
      return 'Performance Insights';
    }
    if (_selectedIndex == 5) {
      return 'Settings';
    }
    if (_selectedIndex == 6) {
      return 'Messages';
    }
    return 'Dashboard';
  }

  @override
  Widget build(BuildContext context) {
    return GlassNavShell(
      user: widget.user,
      title: _pageTitle,
      breadcrumb: 'Student Workspace',
      roleBadge: 'STUDENT',
      navItems: _navItems,
      selectedIndex: _selectedIndex,
      onSelectIndex: (int index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      onLogout: _confirmLogout,
      navBadges: <int, int>{
        6: ChatService.instance.totalUnreadCount.value,
      },
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_selectedIndex == 1) {
      return _buildCoursesPage();
    }
    if (_selectedIndex == 2) {
      return _buildAssessmentsPage();
    }
    if (_selectedIndex == 3) {
      return _buildLectureRepositoryPage();
    }
    if (_selectedIndex == 4) {
      return _buildPerformancePage();
    }
    if (_selectedIndex == 5) {
      return _buildSettingsPage();
    }
    if (_selectedIndex == 6) {
      return MessagesScreen(user: widget.user);
    }
    return _buildDashboardPage();
  }

  Widget _scroll(List<Widget> children) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children,
      ),
    );
  }

  Widget _buildDashboardPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildGreeting(palette),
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
      _buildStatsRow(palette),
      const SizedBox(height: 20),
      _buildSearchJoinRow(palette),
      const SizedBox(height: 22),
      LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Widget courses = _buildCoursesSection(palette);
          final Widget rail = _buildRightRail(palette);
          if (constraints.maxWidth >= 1080) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: courses),
                const SizedBox(width: 18),
                SizedBox(width: 336, child: rail),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              courses,
              const SizedBox(height: 20),
              rail,
            ],
          );
        },
      ),
    ]);
  }

  Widget _buildGreeting(MonochromePalette palette) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'GOOD DAY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Welcome back, ${widget.user.firstName}.',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Pick up where you left off — ${_courses.length} courses, '
                '${_results.length} graded assessments.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.calendar_today_outlined,
                  size: 14, color: palette.textMuted),
              const SizedBox(width: 6),
              Text(
                'Semester active',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(MonochromePalette palette) {
    final List<Widget> cards = <Widget>[
      _StatCard(
        label: 'Enrolled',
        value: '${_courses.length}',
        icon: Icons.school_outlined,
      ),
      _StatCard(
        label: 'Completed',
        value: '$_completedCount',
        icon: Icons.task_alt_rounded,
      ),
      _StatCard(
        label: 'Average score',
        value: '$_averageScore%',
        icon: Icons.percent_rounded,
      ),
      _StatCard(
        label: 'Assessments live',
        value: '${_upcomingExams.length}',
        icon: Icons.auto_awesome_outlined,
      ),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 880
            ? 4
            : (constraints.maxWidth >= 520 ? 2 : 1);
        final double spacing = 12;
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

  Widget _buildSearchJoinRow(MonochromePalette palette) {
    final Widget search = TextField(
      controller: _searchController,
      onChanged: (String value) {
        setState(() {
          _searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search courses, lectures, and assessments...',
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

    final Widget joinButton = SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: _isJoining ? null : _joinCourse,
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(_isJoining ? 'Joining...' : 'Join Course with Code'),
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              search,
              const SizedBox(height: 10),
              joinButton,
            ],
          );
        }
        return Row(
          children: <Widget>[
            Expanded(child: search),
            const SizedBox(width: 12),
            joinButton,
          ],
        );
      },
    );
  }

  Widget _buildCoursesSection(MonochromePalette palette) {
    final List<Course> visible = _filteredCourses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              _searchQuery.trim().isEmpty ? 'My Courses' : 'Search results',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(width: 10),
            _CountPill(count: visible.length),
            const Spacer(),
            IconButton(
              onPressed: _loadData,
              tooltip: 'Refresh workspace',
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_isLoading)
          const CourseListSkeleton(itemCount: 4)
        else if (_courses.isEmpty)
          EmptyState(
            icon: Icons.school_outlined,
            title: 'No courses yet',
            message:
                'Ask your instructor for an enrollment code, then join your first course.',
            actionLabel: 'Join course',
            actionIcon: Icons.vpn_key_outlined,
            onAction: _joinCourse,
          )
        else if (visible.isEmpty)
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No matching courses',
            message: 'Nothing matched "$_searchQuery". Try a different keyword.',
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
      ],
    );
  }

  Widget _buildCourseGrid(List<Course> courses) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool twoUp = constraints.maxWidth >= 620;
        final double spacing = 14;
        final double width = twoUp
            ? (constraints.maxWidth - spacing) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final Course course in courses)
              SizedBox(
                width: width,
                child: _CourseTile(
                  course: course,
                  onTap: () {
                    _openCourse(course);
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRightRail(MonochromePalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LiquidGlassContainer(
          borderRadius: AppRadii.card,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.assignment_outlined,
                    size: 17,
                    color: palette.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Upcoming Assessments',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  _CountPill(count: _upcomingExams.length),
                ],
              ),
              const SizedBox(height: 12),
              if (_upcomingExams.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Published assessments from your courses will appear here.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                for (final _UpcomingExam item in _upcomingExams.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _UpcomingExamTile(
                      item: item,
                      onTap: () {
                        _openCourse(item.course);
                      },
                    ),
                  ),
              const SizedBox(height: 4),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedIndex = 2;
                    });
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: const Text('Open assessments'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LiquidGlassContainer(
          borderRadius: AppRadii.card,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.assessment_outlined,
                    size: 17,
                    color: palette.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Recent Graded Assessments',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_results.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Complete a published assessment to see your graded results.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                for (final MyExamResult result in _results.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ResultTile(
                      result: result,
                      onTap: () {
                        _openResult(result);
                      },
                    ),
                  ),
              const SizedBox(height: 4),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedIndex = 4;
                    });
                  },
                  icon: const Icon(Icons.insights_rounded, size: 17),
                  label: const Text('View insights'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCoursesPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildPageIntro(
        palette: palette,
        eyebrow: 'COURSE LIBRARY',
        title: 'Every course, one shelf.',
        message:
            'Open a course to stream lectures, take published assessments, and review results.',
      ),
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
      _buildSearchJoinRow(palette),
      const SizedBox(height: 20),
      _buildCoursesSection(palette),
    ]);
  }

  Widget _buildAssessmentsPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildPageIntro(
        palette: palette,
        eyebrow: 'ASSESSMENTS',
        title: 'Everything you owe, in one place.',
        message:
              'Assessments, quizzes, and activities across every course. Timed work '
            'starts a countdown, and uploaded work stays attached to your attempt.',
      ),
      const SizedBox(height: 18),
      if (_isLoading)
        const CourseListSkeleton(itemCount: 3)
      else if (_courses.isEmpty)
        EmptyState(
          icon: Icons.assignment_outlined,
          title: 'No assessments yet',
          message: 'Join a course to unlock its assessments.',
          actionLabel: 'Join course',
          actionIcon: Icons.vpn_key_outlined,
          onAction: _joinCourse,
        )
      else ...<Widget>[
        if (_isLoadingAssessments)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(minHeight: 2),
          )
        else
          StudentAssessmentsTable(
            entries: _assessmentEntries,
            onOpen: _openAssessment,
            onViewResult: (StudentAssessmentEntry entry) {
              if (entry.result != null) {
                _openResult(entry.result!);
              }
            },
          ),
        const SizedBox(height: 22),
        Text(
          'Recent attempts',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        if (_results.isEmpty)
          Text(
            'No attempts yet. Your graded results will appear here.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final MyExamResult result in _results) ...<Widget>[
            _ResultTile(
              result: result,
              onTap: () {
                _openResult(result);
              },
            ),
            const SizedBox(height: 8),
          ],
      ],
    ]);
  }

  Widget _buildLectureRepositoryPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildPageIntro(
        palette: palette,
        eyebrow: 'LECTURE REPOSITORY',
        title: 'The reading room.',
        message:
              'Every lecture file stays attached to its course. Open a course to browse and read.',
      ),
      const SizedBox(height: 18),
      if (_isLoading)
        const CourseListSkeleton(itemCount: 3)
      else if (_courses.isEmpty)
        EmptyState(
          icon: Icons.folder_copy_outlined,
          title: 'No lectures yet',
          message: 'Join a course to access its lecture repository.',
          actionLabel: 'Join course',
          actionIcon: Icons.vpn_key_outlined,
          onAction: _joinCourse,
        )
      else
        for (final Course course in _courses) ...<Widget>[
          _ActionListTile(
            icon: Icons.folder_open_rounded,
            title: course.title,
            subtitle: 'Lectures, notes, and downloadable files',
            actionLabel: 'Open',
            onTap: () {
              _openCourse(course);
            },
          ),
          const SizedBox(height: 10),
        ],
    ]);
  }

  Widget _buildPerformancePage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildPageIntro(
        palette: palette,
        eyebrow: 'PERFORMANCE INSIGHTS',
        title: 'Numbers with context.',
        message:
            'A quiet read on your graded attempts. Tap any result to review the reasoning behind each answer.',
      ),
      const SizedBox(height: 18),
      _buildStatsRow(palette),
      const SizedBox(height: 22),
      if (_isLoading)
        const CourseListSkeleton(itemCount: 4)
      else if (_results.isEmpty)
        const EmptyState(
          icon: Icons.insights_outlined,
          title: 'No assessment attempts yet',
          message:
              'Open a course and complete a published assessment to see detailed grading here.',
        )
      else ...<Widget>[
        Text(
          'All graded attempts',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        for (final MyExamResult result in _results) ...<Widget>[
          _ResultTile(
            result: result,
            onTap: () {
              _openResult(result);
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    ]);
  }

  Widget _buildSettingsPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return _scroll(<Widget>[
      _buildPageIntro(
        palette: palette,
        eyebrow: 'SETTINGS',
        title: 'Your account, quietly tuned.',
        message: 'Review your profile, appearance, and secure session.',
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                        'Switch between Light and Dark monochrome canvas.',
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
                Icon(Icons.shield_outlined,
                    size: 18, color: palette.textPrimary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Signed in with a secure bearer token stored on this device.',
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

  Widget _buildPageIntro({
    required MonochromePalette palette,
    required String eyebrow,
    required String title,
    required String message,
  }) {
    return Column(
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
              eyebrow,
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
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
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
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontSize: 28,
            ),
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

class _CourseTile extends StatelessWidget {
  const _CourseTile({required this.course, required this.onTap});

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final int progress = course.progress.clamp(0, 100);

    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      baseColor: palette.surface,
      semanticLabel: 'Open ${course.title}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 188),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      Icons.menu_book_rounded,
                      size: 21,
                      color: palette.onAccent,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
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
                    ? 'Open this course to view lectures and assessments.'
                    : course.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Text(
                    'Progress',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$progress%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: LinearProgressIndicator(
                  value: progress / 100,
                  minHeight: 6,
                  backgroundColor: palette.border,
                  valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionListTile extends StatelessWidget {
  const _ActionListTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      baseColor: palette.surface,
      semanticLabel: '$actionLabel $title',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              child: Icon(icon, size: 20, color: palette.onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}

class _UpcomingExamTile extends StatelessWidget {
  const _UpcomingExamTile({required this.item, required this.onTap});

  final _UpcomingExam item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      baseColor: palette.subtleFill,
      semanticLabel: 'Open ${item.exam.title}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.assignment_rounded,
                size: 17,
                color: palette.onAccent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.exam.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${item.course.title} · ${item.exam.timeLimitLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded,
                size: 17, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.onTap});

  final MyExamResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool inProgress = result.status == 'in_progress';
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      baseColor: palette.surface,
      semanticLabel: 'Open result for ${result.examTitle}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: inProgress ? palette.subtleFill : palette.accent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Icon(
                inProgress
                    ? Icons.timelapse_rounded
                    : Icons.check_circle_outline_rounded,
                size: 18,
                color: inProgress ? palette.textPrimary : palette.onAccent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    result.examTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    result.courseTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                result.scoreLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
