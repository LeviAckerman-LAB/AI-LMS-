import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/course.dart';
import '../models/exam_question.dart';
import '../models/quiz_answer.dart';
import '../models/user_profile.dart';
import '../services/local_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_explanation_card.dart';
import '../widgets/primary_button.dart';
import 'exam_result_screen.dart';

class AiQuizScreen extends StatefulWidget {
  const AiQuizScreen({
    super.key,
    required this.exam,
    required this.course,
    required this.user,
  });

  final GeneratedExam exam;
  final Course course;
  final UserProfile user;

  @override
  State<AiQuizScreen> createState() => _AiQuizScreenState();
}

class _AiQuizScreenState extends State<AiQuizScreen> {
  final List<QuizAnswer> _answers = <QuizAnswer>[];
  int _currentIndex = 0;
  String? _selectedOption;
  bool _isFinishing = false;

  ExamQuestion get _question {
    return widget.exam.questions[_currentIndex];
  }

  int get _totalQuestions {
    return widget.exam.questions.length;
  }

  bool get _isLastQuestion {
    if (_currentIndex == _totalQuestions - 1) {
      return true;
    } else {
      return false;
    }
  }

  double get _progress {
    if (_totalQuestions == 0) {
      return 0;
    }
    return (_currentIndex + 1) / _totalQuestions;
  }

  void _selectOption(String letter) {
    if (_selectedOption != null) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _selectedOption = letter;
    });
  }

  Future<void> _confirmExit() async {
    final bool? shouldLeave = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Leave this exam?'),
          content: const Text(
            'Your progress in this attempt will not be saved. You can generate a new exam anytime.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Keep going'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Leave exam'),
            ),
          ],
        );
      },
    );
    if (shouldLeave == true) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    }
  }

  Future<void> _advance() async {
    if (_selectedOption == null) {
      return;
    }
    if (_isFinishing) {
      return;
    }

    final QuizAnswer answer = QuizAnswer(
      question: _question,
      selectedOption: _selectedOption!,
    );
    final List<QuizAnswer> updatedAnswers = List<QuizAnswer>.from(_answers);
    updatedAnswers.add(answer);

    if (_isLastQuestion) {
      await _finishExam(updatedAnswers);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() {
      _answers.add(answer);
      _currentIndex = _currentIndex + 1;
      _selectedOption = null;
    });
  }

  Future<void> _finishExam(List<QuizAnswer> answers) async {
    setState(() {
      _isFinishing = true;
    });

    final QuizResult result = QuizResult(
      examTitle: widget.exam.title,
      courseTitle: widget.course.title,
      courseId: widget.course.id,
      answers: answers,
    );

    await LocalStore.recordQuizCompletion(
      widget.user.id,
      widget.course.id,
      result.percentage,
    );
    await LocalStore.saveRecentCourse(widget.user.id, widget.course.id);

    if (!mounted) {
      return;
    }
    HapticFeedback.mediumImpact();
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return ExamResultScreen(
            result: result,
            exam: widget.exam,
            course: widget.course,
            user: widget.user,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: <Widget>[
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey<int>(_currentIndex),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: AppColors.emerald.withValues(alpha: 0.16),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.psychology_alt_outlined,
                              size: 12,
                              color: AppColors.emerald,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'AI GENERATED',
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AppColors.emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_question.points} ${_question.points == 1 ? 'point' : 'points'}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _question.questionText,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.38,
                      letterSpacing: -0.35,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final QuizOption option in _question.options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _OptionCard(
                        option: option,
                        isSelected: _selectedOption == option.letter,
                        isAnswered: _selectedOption != null,
                        isCorrect: option.letter == _question.correctOption,
                        onTap: () {
                          _selectOption(option.letter);
                        },
                      ),
                    ),
                  if (_selectedOption != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildFeedback(),
                    const SizedBox(height: 12),
                    AiExplanationCard(
                      key: ValueKey<String>(_question.id),
                      explanation: _question.explanation,
                      initiallyExpanded: true,
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.emeraldGradient,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -60,
            right: -50,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 8,
              20,
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () {
                          _confirmExit();
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        tooltip: 'Close exam',
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'POWERED BY MISTRAL',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.exam.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Text(
                      'Question ${_currentIndex + 1} of $_totalQuestions',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(_progress * 100).round()}% complete',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: _progress),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder:
                        (BuildContext context, double value, Widget? child) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 6,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.2,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          );
                        },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedback() {
    final bool isCorrect = _question.isCorrect(_selectedOption!);
    final Color accent = isCorrect ? AppColors.emerald : AppColors.danger;
    final Color soft = isCorrect ? AppColors.emeraldSoft : AppColors.dangerSoft;
    String title = 'Not quite';
    String message =
        'The correct answer is ${_question.correctOption}. Read the explanation below.';
    if (isCorrect) {
      title = 'Correct!';
      message = 'Nice work. The explanation below reinforces the concept.';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final bool hasSelection = _selectedOption != null;
    String helper = 'Select an answer to continue';
    if (hasSelection) {
      helper = _isLastQuestion
          ? 'Review the explanation, then finish your exam.'
          : 'Read the explanation, then continue to the next question.';
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  hasSelection
                      ? Icons.check_circle_rounded
                      : Icons.touch_app_outlined,
                  size: 13,
                  color: hasSelection ? AppColors.emerald : AppColors.textMuted,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    helper,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: _isLastQuestion ? 'Finish Exam' : 'Next Question',
              icon: _isLastQuestion
                  ? Icons.done_all_rounded
                  : Icons.arrow_forward_rounded,
              height: 50,
              isLoading: _isFinishing,
              onPressed: hasSelection
                  ? () {
                      _advance();
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.option,
    required this.isSelected,
    required this.isAnswered,
    required this.isCorrect,
    required this.onTap,
  });

  final QuizOption option;
  final bool isSelected;
  final bool isAnswered;
  final bool isCorrect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Color borderColor = AppColors.border;
    Color backgroundColor = AppColors.card;
    Color letterBackground = AppColors.background;
    Color letterColor = AppColors.textSecondary;
    IconData? trailingIcon;
    Color trailingColor = AppColors.textMuted;

    if (isAnswered) {
      if (isCorrect) {
        borderColor = AppColors.emerald;
        backgroundColor = AppColors.emeraldSoft;
        letterBackground = AppColors.emerald;
        letterColor = Colors.white;
        trailingIcon = Icons.check_circle_rounded;
        trailingColor = AppColors.emerald;
      } else if (isSelected) {
        borderColor = AppColors.danger;
        backgroundColor = AppColors.dangerSoft;
        letterBackground = AppColors.danger;
        letterColor = Colors.white;
        trailingIcon = Icons.cancel_rounded;
        trailingColor = AppColors.danger;
      }
    } else if (isSelected) {
      borderColor = AppColors.emerald;
      letterBackground = AppColors.emerald;
      letterColor = Colors.white;
    }

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppRadii.medium),
      child: InkWell(
        onTap: isAnswered ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            border: Border.all(
              color: borderColor,
              width: isSelected || (isAnswered && isCorrect) ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: letterBackground,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: letterBackground == AppColors.background
                        ? AppColors.border
                        : letterBackground,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  option.letter,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: letterColor,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  option.text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: 6),
                Icon(trailingIcon, size: 19, color: trailingColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
