/*
 * FILE: ai_exam_generator_modal.dart
 * PURPOSE: Provides the Monochrome Liquid Glass AI exam generator for teachers:
 *          choose a lecture, tune difficulty and question count, generate with
 *          AI, preview every MCQ with collapsible explanations, regenerate, and
 *          publish the exam to students.
 * INPUT: Target `Course`, `getLectures()`, `generateExam()`, and
 *        `updateExamStatus()`.
 * PROCESS: Loads lectures, collects settings, runs `showAiGenerationDialog` for
 *          the generation pipeline, then renders a scrollable question preview.
 * OUTPUT: Exposes `showAiExamGeneratorModal` and `AiExamGeneratorModal`.
 */

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/course.dart';
import '../models/exam_question.dart';
import '../models/lecture.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'ai_generation_dialog.dart';
import 'inline_banner.dart';
import 'liquid_glass_container.dart';
import 'primary_button.dart';
import 'reactive_glass_tap.dart';

Future<bool?> showAiExamGeneratorModal(
  BuildContext context, {
  required Course course,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return AiExamGeneratorModal(course: course);
    },
  );
}

class AiExamGeneratorModal extends StatefulWidget {
  const AiExamGeneratorModal({super.key, required this.course});

  final Course course;

  @override
  State<AiExamGeneratorModal> createState() => _AiExamGeneratorModalState();
}

class _AiExamGeneratorModalState extends State<AiExamGeneratorModal> {
  static const List<String> _difficulties = <String>['Easy', 'Medium', 'Hard'];
  static const List<int> _questionCounts = <int>[5, 10, 20, 30];

  final Set<String> _expandedQuestions = <String>{};

  List<Lecture> _lectures = <Lecture>[];
  Lecture? _selectedLecture;
  GeneratedExam? _exam;
  String _difficulty = 'Medium';
  int _questionCount = 5;
  bool _isLoadingLectures = true;
  bool _isPublishing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLectures();
  }

  Future<void> _loadLectures() async {
    setState(() {
      _isLoadingLectures = true;
      _errorMessage = null;
    });
    try {
      final List<Lecture> lectures = await ApiService.instance.getLectures(
        widget.course.id,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _lectures = lectures;
        _isLoadingLectures = false;
        if (lectures.isNotEmpty) {
          _selectedLecture = lectures.first;
        }
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingLectures = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoadingLectures = false;
        _errorMessage = 'We could not load this course\u2019s lectures.';
      });
    }
  }

  Future<void> _generate() async {
    final Lecture? lecture = _selectedLecture;
    if (lecture == null) {
      setState(() {
        _errorMessage = 'Select a lecture before generating an exam.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    final GeneratedExam? exam = await showAiGenerationDialog(
      context,
      generate: () {
        return ApiService.instance.generateExam(
          lectureId: lecture.id,
          numberOfQuestions: _questionCount,
          difficulty: _difficulty,
        );
      },
    );

    if (!mounted) {
      return;
    }
    if (exam != null) {
      setState(() {
        _exam = exam;
        _expandedQuestions.clear();
      });
    }
  }

  Future<void> _publish() async {
    final GeneratedExam? exam = _exam;
    if (exam == null) {
      return;
    }
    setState(() {
      _isPublishing = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.updateExamStatus(exam.examId, 'published');
      if (!mounted) {
        return;
      }
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isPublishing = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isPublishing = false;
        _errorMessage = 'We could not publish this exam.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 780, maxHeight: maxHeight),
        child: LiquidGlassContainer(
          borderRadius: AppRadii.dialog,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 14, 8),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(AppRadii.button),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 22,
                        color: palette.onAccent,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'AI Exam Generator',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.course.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isPublishing
                          ? null
                          : () {
                              Navigator.of(context).pop(false);
                            },
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                  child: _buildContent(palette),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(MonochromePalette palette) {
    if (_isLoadingLectures) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }

    final Widget body = _exam == null
        ? _buildSettings(palette)
        : _buildPreview(palette);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_errorMessage != null) ...<Widget>[
          InlineBanner(
            message: _errorMessage!,
            type: InlineBannerType.error,
            onDismiss: () {
              setState(() {
                _errorMessage = null;
              });
            },
          ),
          const SizedBox(height: 12),
        ],
        Expanded(child: body),
      ],
    );
  }

  Widget _buildSettings(MonochromePalette palette) {
    if (_lectures.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.border),
                    ),
                    child: Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 28,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No lectures to generate from',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Upload a lecture PDF inside this course first, then come back.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _loadLectures,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh lectures'),
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('LECTURE SOURCE', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          for (final Lecture lecture in _lectures)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _LectureChoice(
                lecture: lecture,
                isSelected: _selectedLecture?.id == lecture.id,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedLecture = lecture;
                  });
                },
              ),
            ),
          const SizedBox(height: 18),
          Text('DIFFICULTY', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final String difficulty in _difficulties) ...<Widget>[
                Expanded(
                  child: _ChoicePill(
                    label: difficulty,
                    isSelected: _difficulty == difficulty,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _difficulty = difficulty;
                      });
                    },
                  ),
                ),
                if (difficulty != _difficulties.last)
                  const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'NUMBER OF QUESTIONS',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final int count in _questionCounts) ...<Widget>[
                Expanded(
                  child: _ChoicePill(
                    label: '$count',
                    isSelected: _questionCount == count,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _questionCount = count;
                      });
                    },
                  ),
                ),
                if (count != _questionCounts.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.bolt_rounded, size: 18, color: palette.textPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mistral AI reads the selected lecture and drafts fresh MCQs with explanations. You can review and regenerate before publishing.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Generate with AI',
            icon: Icons.auto_awesome_rounded,
            onPressed: _generate,
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(MonochromePalette palette) {
    final GeneratedExam exam = _exam!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    exam.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${exam.questions.length} questions \u00b7 ${exam.difficulty} difficulty',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _isPublishing ? null : _generate,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Regenerate'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: exam.questions.length,
            separatorBuilder: (BuildContext context, int index) {
              return const SizedBox(height: 10);
            },
            itemBuilder: (BuildContext context, int index) {
              final ExamQuestion question = exam.questions[index];
              return _QuestionCard(
                question: question,
                index: index,
                isExpanded: _expandedQuestions.contains(question.id),
                onToggleExplanation: () {
                  setState(() {
                    if (_expandedQuestions.contains(question.id)) {
                      _expandedQuestions.remove(question.id);
                    } else {
                      _expandedQuestions.add(question.id);
                    }
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Publish Exam',
          icon: Icons.publish_rounded,
          isLoading: _isPublishing,
          onPressed: _isPublishing ? null : _publish,
        ),
      ],
    );
  }
}

class _LectureChoice extends StatelessWidget {
  const _LectureChoice({
    required this.lecture,
    required this.isSelected,
    required this.onTap,
  });

  final Lecture lecture;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      baseColor: isSelected ? palette.accent : palette.surface,
      borderColor: isSelected ? palette.accent : palette.border,
      semanticLabel: 'Select lecture ${lecture.title}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: <Widget>[
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: isSelected ? palette.onAccent : palette.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    lecture.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? palette.onAccent
                          : palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    lecture.fileSizeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? palette.onAccent.withValues(alpha: 0.8)
                          : palette.textMuted,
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
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      baseColor: isSelected ? palette.accent : palette.surface,
      borderColor: isSelected ? palette.accent : palette.border,
      semanticLabel: label,
      child: SizedBox(
        height: 48,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isSelected ? palette.onAccent : palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.index,
    required this.isExpanded,
    required this.onToggleExplanation,
  });

  final ExamQuestion question;
  final int index;
  final bool isExpanded;
  final VoidCallback onToggleExplanation;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  'Q${index + 1}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: palette.onAccent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${question.points} pt',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            question.questionText,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          for (final QuizOption option in question.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _OptionRow(
                option: option,
                isCorrect:
                    option.letter.toUpperCase() ==
                    question.correctOption.toUpperCase(),
              ),
            ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: onToggleExplanation,
            icon: Icon(
              isExpanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
            ),
            label: Text(isExpanded ? 'Hide explanation' : 'Show explanation'),
          ),
          if (isExpanded) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.subtleFill,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                question.explanation.trim().isEmpty
                    ? 'No explanation was returned for this question.'
                    : question.explanation,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.option, required this.isCorrect});

  final QuizOption option;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isCorrect ? palette.subtleFill : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(
          color: isCorrect ? palette.textPrimary : palette.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${option.letter}.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              option.text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textPrimary,
              ),
            ),
          ),
          if (isCorrect)
            Icon(
              Icons.check_circle_rounded,
              size: 15,
              color: palette.textPrimary,
            ),
        ],
      ),
    );
  }
}
