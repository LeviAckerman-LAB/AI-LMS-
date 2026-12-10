import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/course.dart';
import '../models/exam_question.dart';
import '../models/lecture.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_generation_dialog.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/exam_settings_sheet.dart';
import '../widgets/primary_button.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/status_views.dart';
import 'ai_quiz_screen.dart';
import 'login_screen.dart';

class LectureDetailScreen extends StatefulWidget {
  const LectureDetailScreen({
    super.key,
    required this.course,
    required this.user,
  });

  final Course course;
  final UserProfile user;

  @override
  State<LectureDetailScreen> createState() => _LectureDetailScreenState();
}

class _LectureDetailScreenState extends State<LectureDetailScreen> {
  late Course _course;
  List<Lecture> _lectures = <Lecture>[];
  bool _isLoading = true;
  String? _errorMessage;
  String? _selectedLectureId;
  String? _downloadingLectureId;

  @override
  void initState() {
    super.initState();
    _course = widget.course;
    _loadLectures();
  }

  Future<void> _loadLectures({bool showSkeleton = true}) async {
    if (showSkeleton) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      try {
        final Course refreshed = await ApiService.instance.getCourse(
          widget.course.id,
        );
        _course = refreshed;
      } on ApiException catch (error) {
        if (error.statusCode == 401) {
          await _handleExpiredSession();
          return;
        }
      }

      final List<Lecture> lectures = await ApiService.instance.getLectures(
        widget.course.id,
      );
      if (!mounted) {
        return;
      }
      String? nextSelected = _selectedLectureId;
      bool selectionExists = false;
      for (final Lecture lecture in lectures) {
        if (lecture.id == nextSelected) {
          selectionExists = true;
        }
      }
      if (!selectionExists) {
        if (lectures.isNotEmpty) {
          nextSelected = lectures.first.id;
        } else {
          nextSelected = null;
        }
      }
      setState(() {
        _lectures = lectures;
        _selectedLectureId = nextSelected;
        _isLoading = false;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.statusCode == 401) {
        await _handleExpiredSession();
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
        _errorMessage =
            'We could not load the lecture modules. Pull down to try again.';
      });
    }
  }

  Future<void> _handleExpiredSession() async {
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
      (Route<dynamic> route) {
        return false;
      },
    );
  }

  Lecture? get _selectedLecture {
    if (_lectures.isEmpty) {
      return null;
    }
    if (_selectedLectureId == null) {
      return _lectures.first;
    }
    for (final Lecture lecture in _lectures) {
      if (lecture.id == _selectedLectureId) {
        return lecture;
      }
    }
    return _lectures.first;
  }

  void _selectLecture(Lecture lecture) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedLectureId = lecture.id;
    });
  }

  Future<void> _openPdf(Lecture lecture) async {
    if (!lecture.hasFile) {
      showAppSnackBar(
        context,
        'This lecture does not have a PDF file yet.',
        type: AppSnackBarType.error,
      );
      return;
    }

    setState(() {
      _downloadingLectureId = lecture.id;
    });

    try {
      final String url = await ApiService.instance.getLectureDownloadUrl(
        lecture.id,
      );
      if (!mounted) {
        return;
      }
      final Uri uri = Uri.parse(url);
      final bool didLaunch = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) {
        return;
      }
      if (!didLaunch) {
        showAppSnackBar(
          context,
          'No app was available to open the PDF link.',
          type: AppSnackBarType.error,
        );
      }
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
        'We could not open this PDF right now.',
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _downloadingLectureId = null;
        });
      }
    }
  }

  Future<void> _generateExam(Lecture lecture) async {
    final ExamSettings? settings = await showExamSettingsSheet(
      context,
      lectureTitle: lecture.title,
    );
    if (settings == null) {
      return;
    }
    if (!mounted) {
      return;
    }

    final GeneratedExam? exam = await showAiGenerationDialog(
      context,
      generate: () {
        return ApiService.instance.generateExam(
          lectureId: lecture.id,
          numberOfQuestions: settings.questionCount,
          difficulty: settings.difficulty,
        );
      },
    );

    if (exam == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    if (exam.questions.isEmpty) {
      showAppSnackBar(
        context,
        'The AI did not return any questions. Please try again.',
        type: AppSnackBarType.error,
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AiQuizScreen(exam: exam, course: _course, user: widget.user);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadLectures(showSkeleton: false);
        },
        color: AppColors.emerald,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverAppBar(
              pinned: true,
              expandedHeight: 304,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: IconButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    tooltip: 'Back',
                  ),
                ),
              ),
              title: const Text(
                'Course modules',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(background: _buildCourseHeader()),
            ),
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Lecture Modules',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _isLoading
                                    ? 'Preparing your course library...'
                                    : '${_lectures.length} AI-ready ${_lectures.length == 1 ? 'module' : 'modules'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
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
                            color: AppColors.emeraldSoft,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: AppColors.emerald.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 12,
                                color: AppColors.emerald,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.user.isTeacher ? 'TEACHER' : 'STUDENT',
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: AppColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      ..._buildLectureSkeletons()
                    else if (_errorMessage != null)
                      ErrorStateView(
                        message: _errorMessage!,
                        onRetry: () {
                          _loadLectures();
                        },
                      )
                    else if (_lectures.isEmpty)
                      EmptyState(
                        icon: Icons.picture_as_pdf_outlined,
                        title: 'No lecture modules yet',
                        message:
                            'Your instructor has not published any PDF lectures for this course yet. Check back soon.',
                        actionLabel: 'Refresh',
                        onAction: () {
                          _loadLectures();
                        },
                      )
                    else
                      for (
                        int index = 0;
                        index < _lectures.length;
                        index = index + 1
                      )
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: index == _lectures.length - 1 ? 4 : 12,
                          ),
                          child: _LectureCard(
                            lecture: _lectures[index],
                            moduleNumber: index + 1,
                            isSelected:
                                _selectedLecture?.id == _lectures[index].id,
                            isDownloading:
                                _downloadingLectureId == _lectures[index].id,
                            onSelect: () {
                              _selectLecture(_lectures[index]);
                            },
                            onOpenPdf: () {
                              _openPdf(_lectures[index]);
                            },
                            onGenerate: () {
                              _generateExam(_lectures[index]);
                            },
                          ),
                        ),
                    const SizedBox(height: 8),
                    _buildAiNote(),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildCourseHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.navyGradient,
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                color: AppColors.emeraldBright.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -70,
            left: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + kToolbarHeight + 10,
              20,
              22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 11,
                            color: AppColors.emeraldBright,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'AI-LMS COURSE',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_lectures.length} modules',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    height: 1.12,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _course.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                const Spacer(),
                Row(
                  children: <Widget>[
                    _HeaderChip(
                      icon: Icons.picture_as_pdf_outlined,
                      label: 'PDF lectures',
                    ),
                    const SizedBox(width: 8),
                    _HeaderChip(icon: Icons.bolt_rounded, label: 'Mistral AI'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLectureSkeletons() {
    final List<Widget> items = <Widget>[];
    for (int index = 0; index < 3; index = index + 1) {
      items.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppRadii.large),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: <Widget>[
              const ShimmerSkeleton(
                width: 48,
                height: 48,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const ShimmerSkeleton(
                      height: 13,
                      borderRadius: BorderRadius.all(Radius.circular(6)),
                    ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      alignment: Alignment.centerLeft,
                      child: ShimmerSkeleton(
                        height: 10,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.4,
                      alignment: Alignment.centerLeft,
                      child: ShimmerSkeleton(
                        height: 9,
                        borderRadius: BorderRadius.circular(5),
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
    return items;
  }

  Widget _buildAiNote() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppColors.emeraldSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.psychology_alt_outlined,
              size: 16,
              color: AppColors.emerald,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Select a module, then generate an AI practice exam. Every question comes with an explanation to help you learn from mistakes.',
              style: TextStyle(
                fontSize: 10.5,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final Lecture? selected = _selectedLecture;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 15,
                    color: AppColors.emerald,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'SELECTED MODULE',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        selected == null
                            ? 'Choose a lecture to begin'
                            : selected.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: 'Generate AI Exam',
                icon: Icons.auto_awesome_rounded,
                height: 48,
                onPressed: selected == null
                    ? null
                    : () {
                        _generateExam(selected);
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: AppColors.emeraldBright),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _LectureCard extends StatelessWidget {
  const _LectureCard({
    required this.lecture,
    required this.moduleNumber,
    required this.isSelected,
    required this.isDownloading,
    required this.onSelect,
    required this.onOpenPdf,
    required this.onGenerate,
  });

  final Lecture lecture;
  final int moduleNumber;
  final bool isSelected;
  final bool isDownloading;
  final VoidCallback onSelect;
  final VoidCallback onOpenPdf;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadii.large),
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(AppRadii.large),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.large),
            border: Border.all(
              color: isSelected ? AppColors.emerald : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
            boxShadow: isSelected
                ? <BoxShadow>[
                    BoxShadow(
                      color: AppColors.emerald.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : <BoxShadow>[],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.15),
                      ),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppColors.danger,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.emeraldSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'MODULE $moduleNumber',
                                style: const TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: AppColors.emerald,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: AppColors.emerald,
                              )
                            else
                              const Icon(
                                Icons.radio_button_unchecked_rounded,
                                size: 18,
                                color: AppColors.textMuted,
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          lecture.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                            letterSpacing: -0.1,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                lecture.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.insert_drive_file_outlined,
                    size: 13,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      lecture.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 3,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: AppColors.textMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    lecture.fileSizeText,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isDownloading ? null : onOpenPdf,
                      icon: isDownloading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_rounded, size: 17),
                      label: Text(
                        isDownloading ? 'Opening...' : 'Open PDF',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onGenerate,
                      icon: const Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: AppColors.emerald,
                      ),
                      label: const Text(
                        'AI Exam',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.emerald,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        backgroundColor: AppColors.emeraldSoft,
                        side: BorderSide(
                          color: AppColors.emerald.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
