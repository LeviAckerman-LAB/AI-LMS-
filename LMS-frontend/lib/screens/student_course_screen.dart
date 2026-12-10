import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/course.dart';
import '../models/exam_lifecycle.dart';
import '../models/lecture.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/inline_banner.dart';
import 'attempt_result_screen.dart';
import 'take_exam_screen.dart';

class StudentCourseScreen extends StatefulWidget {
  const StudentCourseScreen({
    super.key,
    required this.course,
    required this.user,
  });

  final Course course;
  final UserProfile user;

  @override
  State<StudentCourseScreen> createState() => _StudentCourseScreenState();
}

class _StudentCourseScreenState extends State<StudentCourseScreen> {
  List<Lecture> _lectures = <Lecture>[];
  List<ExamSummary> _exams = <ExamSummary>[];
  List<MyExamResult> _results = <MyExamResult>[];
  bool _isLoading = true;
  String? _errorMessage;
  String? _openingLectureId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final List<Lecture> lectures =
          await ApiService.instance.getLectures(widget.course.id);
      final List<ExamSummary> exams =
          await ApiService.instance.getCourseExams(widget.course.id);
      final List<MyExamResult> results =
          await ApiService.instance.getMyResults();
      if (!mounted) {
        return;
      }
      final List<MyExamResult> courseResults = <MyExamResult>[];
      for (final MyExamResult result in results) {
        if (result.courseId == widget.course.id) {
          courseResults.add(result);
        }
      }
      setState(() {
        _lectures = lectures;
        _exams = exams;
        _results = courseResults;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) {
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
        _errorMessage = 'We could not load this course right now.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openPdf(Lecture lecture) async {
    setState(() {
      _openingLectureId = lecture.id;
      _errorMessage = null;
    });
    try {
      final String url =
          await ApiService.instance.getLectureDownloadUrl(lecture.id);
      final Uri uri = Uri.parse(url);
      final bool opened = await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
      );
      if (!opened && mounted) {
        setState(() {
          _errorMessage = 'The PDF could not be opened in a new window.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'The PDF could not be opened.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingLectureId = null;
        });
      }
    }
  }

  Future<void> _startExam(ExamSummary exam) async {
    final bool? finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) {
          return TakeExamScreen(exam: exam);
        },
      ),
    );
    if (finished == true) {
      await _loadData();
    }
  }

  Future<void> _viewResult(MyExamResult result) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AttemptResultScreen(attemptId: result.attemptId);
        },
      ),
    );
    await _loadData();
  }

  MyExamResult? _resultForExam(ExamSummary exam) {
    for (final MyExamResult result in _results) {
      if (result.examId == exam.id) {
        return result;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: Text(widget.course.title),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: <Widget>[
            _buildCourseHeader(),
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
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(),
                ),
              )
            else ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Exams',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    '${_exams.length} available',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_exams.isEmpty)
                const _InfoCard(
                  icon: Icons.quiz_outlined,
                  title: 'No exams yet',
                  message:
                      'Published exams from your teacher will appear here.',
                )
              else
                for (final ExamSummary exam in _exams) ...<Widget>[
                  _ExamCard(
                    exam: exam,
                    result: _resultForExam(exam),
                    onStart: () {
                      _startExam(exam);
                    },
                    onViewResult: (MyExamResult result) {
                      _viewResult(result);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Lectures',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    '${_lectures.length} files',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_lectures.isEmpty)
                const _InfoCard(
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'No lectures yet',
                  message: 'Your teacher has not uploaded course material yet.',
                )
              else
                for (final Lecture lecture in _lectures) ...<Widget>[
                  _LectureCard(
                    lecture: lecture,
                    isOpening: _openingLectureId == lecture.id,
                    onOpen: () {
                      _openPdf(lecture);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCourseHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.emeraldGradient,
        ),
        borderRadius: BorderRadius.circular(AppRadii.extraLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.menu_book_rounded, color: Colors.white, size: 28),
          const SizedBox(height: 14),
          Text(
            widget.course.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.course.description,
            style: const TextStyle(
              color: AppColors.lightGray,
              fontSize: 12.5,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({
    required this.exam,
    required this.result,
    required this.onStart,
    required this.onViewResult,
  });

  final ExamSummary exam;
  final MyExamResult? result;
  final VoidCallback onStart;
  final ValueChanged<MyExamResult> onViewResult;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final MyExamResult? submittedResult = result;
    final bool hasResult = submittedResult != null &&
        submittedResult.status != 'in_progress';
    final bool canStart = exam.isPublished && !hasResult;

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
              Icon(
                exam.isClosed ? Icons.lock_clock_rounded : Icons.quiz_rounded,
                color: exam.isClosed ? AppColors.textMuted : AppColors.indigo,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  exam.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _StatusChip(label: exam.statusLabel, status: exam.status),
            ],
          ),
          if (exam.description.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              exam.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Icon(
                Icons.timer_outlined,
                size: 15,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                '${exam.durationMinutes} minutes',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              if (hasResult)
                TextButton.icon(
                  onPressed: () {
                    onViewResult(submittedResult);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: Text('Score ${submittedResult.scoreLabel}'),
                )
              else if (canStart)
                FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    submittedResult == null ? 'Start exam' : 'Resume exam',
                  ),
                )
              else
                Text(
                  exam.isClosed ? 'Closed' : 'Not open',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LectureCard extends StatelessWidget {
  const _LectureCard({
    required this.lecture,
    required this.isOpening,
    required this.onOpen,
  });

  final Lecture lecture;
  final bool isOpening;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: isOpening ? null : onOpen,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.subtleFill,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  border: Border.all(color: palette.border),
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      lecture.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lecture.fileSizeText,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (isOpening)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.open_in_new_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.status});

  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    Color background = palette.subtleFill;
    Color foreground = palette.textSecondary;
    if (status == 'published') {
      background = palette.accent;
      foreground = palette.onAccent;
    }
    if (status == 'closed') {
      background = palette.subtleFill;
      foreground = palette.textMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.large),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 34, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
