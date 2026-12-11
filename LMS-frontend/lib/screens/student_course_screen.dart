/*
 * FILE: student_course_screen.dart
 * PURPOSE: Monochrome Liquid Glass course workspace for an enrolled student.
 * INPUT: Enrolled `Course`, authenticated `UserProfile`, `getLectures()`,
 *        `getCourseExams()`, and `getMyResults()`.
 * PROCESS: Loads lectures, published/closed assessments, and attempt results,
 *          then renders the course header, assessment table, and file list.
 * OUTPUT: Opens `TakeExamScreen`, `AttemptResultScreen`, or a signed file URL.
 */

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/course.dart';
import '../models/exam_lifecycle.dart';
import '../models/lecture.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/file_type_badge.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/student_assessments_table.dart';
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
          await ApiService.instance.getCourseAssessments(widget.course.id);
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

  Future<void> _openLecture(Lecture lecture) async {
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
          _errorMessage = 'The file could not be opened in a new window.';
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
          _errorMessage = 'The file could not be opened.';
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

  Future<void> _startAssessment(StudentAssessmentEntry entry) async {
    final bool? finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) {
          return TakeExamScreen(exam: entry.assessment);
        },
      ),
    );
    if (finished == true) {
      await _loadData();
    }
  }

  Future<void> _viewResult(StudentAssessmentEntry entry) async {
    if (entry.result == null) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AttemptResultScreen(attemptId: entry.result!.attemptId);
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

  List<StudentAssessmentEntry> get _assessmentEntries {
    final List<StudentAssessmentEntry> entries = <StudentAssessmentEntry>[];
    for (final ExamSummary exam in _exams) {
      entries.add(
        StudentAssessmentEntry(
          course: widget.course,
          assessment: exam,
          result: _resultForExam(exam),
        ),
      );
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        backgroundColor: palette.canvas,
        title: Text(widget.course.title),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: <Widget>[
            _buildCourseHeader(palette),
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
                      'Assessments',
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
              StudentAssessmentsTable(
                entries: _assessmentEntries,
                onOpen: _startAssessment,
                onViewResult: _viewResult,
              ),
              const SizedBox(height: 22),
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
                _InfoCard(
                  palette: palette,
                  icon: Icons.folder_open_rounded,
                  title: 'No lectures yet',
                  message: 'Your teacher has not uploaded course material yet.',
                )
              else
                for (final Lecture lecture in _lectures) ...<Widget>[
                  _LectureCard(
                    lecture: lecture,
                    isOpening: _openingLectureId == lecture.id,
                    onOpen: () {
                      _openLecture(lecture);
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

  Widget _buildCourseHeader(MonochromePalette palette) {
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(AppRadii.button),
            ),
            child: Icon(
              Icons.menu_book_rounded,
              color: palette.onAccent,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.course.title,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 6),
          Text(
            widget.course.description,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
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
              FileTypeBadge(fileType: lecture.fileType, fileName: lecture.fileName),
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
                      '${lecture.fileName} · ${lecture.fileSizeText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                Icon(
                  Icons.open_in_new_rounded,
                  size: 20,
                  color: palette.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.message,
  });

  final MonochromePalette palette;
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 32, color: palette.textMuted),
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
