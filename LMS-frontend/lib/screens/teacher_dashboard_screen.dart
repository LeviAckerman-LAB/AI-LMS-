/*
 * FILE: teacher_dashboard_screen.dart
 * PURPOSE: Monochrome Liquid Glass faculty workspace for managing courses,
 *          enrollment codes, lecture uploads, and AI exam generation.
 * INPUT: Authenticated instructor `UserProfile`, `getMyCourses()`,
 *        `createCourse()`, `getEnrollmentCodeStatus()`, and
 *        `createEnrollmentCode()`.
 * PROCESS: Renders a `GlassNavShell` with a frosted sidebar, course grid with
 *          copyable enrollment codes, a PDF upload policy card, and an AI Exam
 *          Generator page that launches `AiExamGeneratorModal`.
 * OUTPUT: Navigates to `TeacherCourseScreen`, opens the AI generator modal, or
 *         signs out to `LoginScreen`.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/course.dart';
import '../models/enrollment.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_exam_generator_modal.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/course_card_skeleton.dart';
import '../widgets/glass_nav_shell.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/reactive_glass_tap.dart';
import '../widgets/status_views.dart';
import 'login_screen.dart';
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
  final Map<String, EnrollmentCodeStatus> _codeStatuses =
      <String, EnrollmentCodeStatus>{};

  bool _isLoading = true;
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
      label: 'AI Exam Generator',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
    ),
    GlassNavItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        final EnrollmentCodeStatus status =
            await ApiService.instance.getEnrollmentCodeStatus(course.id);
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

  Future<void> _handleSessionExpired() async {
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
                    'Set the course shell first. Add lectures and AI exams next.',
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
        'Exam published. Students can take it now.',
        type: AppSnackBarType.success,
      );
      await _loadCourses();
    }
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
      return 'AI Exam Generator';
    }
    if (_selectedIndex == 2) {
      return 'Settings';
    }
    return 'Faculty Courses';
  }

  String get _breadcrumb {
    if (_selectedIndex == 1) {
      return 'Teacher Dashboard / Courses / AI Exam Generator';
    }
    if (_selectedIndex == 2) {
      return 'Teacher Dashboard / Settings';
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
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_selectedIndex == 1) {
      return _buildGeneratorPage();
    }
    if (_selectedIndex == 2) {
      return _buildSettingsPage();
    }
    return _buildCoursesPage();
  }

  Widget _scroll(List<Widget> children) {
    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children,
      ),
    );
  }

  Widget _buildCoursesPage() {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final List<Course> visible = _filteredCourses;

    return _scroll(<Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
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
                  'codes, lecture uploads, and AI exams.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _isCreating ? null : _createCourse,
              icon: Icon(
                _isCreating ? Icons.hourglass_top_rounded : Icons.add_rounded,
                size: 18,
              ),
              label: Text(_isCreating ? 'Creating...' : 'New course'),
            ),
          ),
        ],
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
      _buildStatsRow(palette),
      const SizedBox(height: 16),
      _buildPdfPolicyCard(palette),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          if (constraints.maxWidth < 620) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildSearchField(),
                const SizedBox(height: 16),
                _buildCourseGrid(visible),
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: _buildSearchField()),
              const SizedBox(width: 12),
              IconButton(
                onPressed: _loadCourses,
                tooltip: 'Refresh courses',
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          );
        },
      ),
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

  Widget _buildStatsRow(MonochromePalette palette) {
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
        label: 'PDF limit',
        value: '10 MB',
        icon: Icons.picture_as_pdf_outlined,
      ),
      _StatCard(
        label: 'Instructor',
        value: widget.user.roleLabel,
        icon: Icons.verified_outlined,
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

  Widget _buildPdfPolicyCard(MonochromePalette palette) {
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(AppRadii.button),
            ),
            child: Icon(
              Icons.upload_file_rounded,
              size: 21,
              color: palette.onAccent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Lecture upload status',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'PDF only, up to 10 MB per lecture. Upload inside a course.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'READY',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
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
        final bool twoUp = constraints.maxWidth >= 720;
        const double spacing = 14;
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

  Widget _buildGeneratorPage() {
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
                'AI EXAM GENERATOR',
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
            'Turn a lecture into a draft exam.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              'Pick a course, choose a lecture, tune difficulty and length, then '
              'review every MCQ before publishing.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (_isLoading)
        const CourseListSkeleton(itemCount: 3)
      else if (_courses.isEmpty)
        EmptyState(
          icon: Icons.auto_awesome_outlined,
          title: 'No courses to generate from',
          message: 'Create a course and upload a lecture before generating exams.',
          actionLabel: 'New course',
          actionIcon: Icons.add_rounded,
          onAction: _createCourse,
        )
      else
        for (final Course course in _courses) ...<Widget>[
          _ActionListTile(
            icon: Icons.auto_awesome_outlined,
            title: course.title,
            subtitle: 'Open the AI generator for this course',
            actionLabel: 'Generate',
            onTap: () {
              _openGenerator(course);
            },
          ),
          const SizedBox(height: 10),
        ],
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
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
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontSize: 26,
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
                Icon(Icons.vpn_key_outlined,
                    size: 16, color: palette.textPrimary),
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
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: onOpen,
                    child: const Text('Manage course'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: onGenerate,
                  child: const Text('AI exam'),
                ),
              ),
            ],
          ),
        ],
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
