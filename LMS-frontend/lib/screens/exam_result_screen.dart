import 'package:flutter/material.dart';

import '../models/course.dart';
import '../models/exam_question.dart';
import '../models/quiz_answer.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_explanation_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/score_ring.dart';
import 'ai_quiz_screen.dart';

class ExamResultScreen extends StatelessWidget {
  const ExamResultScreen({
    super.key,
    required this.result,
    required this.exam,
    required this.course,
    required this.user,
  });

  final QuizResult result;
  final GeneratedExam exam;
  final Course course;
  final UserProfile user;

  void _backToCourse(BuildContext context) {
    Navigator.of(context).pop();
  }

  void _retakeExam(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AiQuizScreen(exam: exam, course: course, user: user);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      body: SingleChildScrollView(
        child: Column(
          children: <Widget>[
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _StatCard(
                          icon: Icons.check_circle_rounded,
                          color: AppColors.emerald,
                          softColor: AppColors.emeraldSoft,
                          value: '${result.correctCount}',
                          label: 'Correct',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.cancel_rounded,
                          color: AppColors.danger,
                          softColor: AppColors.dangerSoft,
                          value: '${result.incorrectCount}',
                          label: 'Missed',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.bolt_rounded,
                          color: palette.textPrimary,
                          softColor: palette.subtleFill,
                          value: '${result.percentage}%',
                          label: 'Score',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Review missed questions',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: result.incorrectCount == 0
                              ? AppColors.emeraldSoft
                              : AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${result.incorrectCount} missed',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: result.incorrectCount == 0
                                ? AppColors.emerald
                                : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Every question includes a detailed AI explanation to help the concept stick.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (result.missedAnswers.isEmpty)
                    _buildPerfectCard()
                  else
                    for (
                      int index = 0;
                      index < result.missedAnswers.length;
                      index = index + 1
                    )
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: index == result.missedAnswers.length - 1
                              ? 0
                              : 12,
                        ),
                        child: _MissedQuestionCard(
                          answer: result.missedAnswers[index],
                          questionNumber: _questionNumberFor(
                            result.missedAnswers[index].question,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(context),
    );
  }

  int _questionNumberFor(ExamQuestion question) {
    for (int index = 0; index < result.answers.length; index = index + 1) {
      if (result.answers[index].question.id == question.id) {
        return index + 1;
      }
    }
    return 1;
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.navyGradient,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: AppColors.emeraldBright.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -70,
            left: -40,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 8,
              20,
              24,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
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
                            size: 12,
                            color: AppColors.emeraldBright,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'EXAM COMPLETE',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () {
                          _backToCourse(context);
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        tooltip: 'Back to course',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ScoreRing(
                  percentage: result.percentage,
                  size: 146,
                  trackColor: Colors.white.withValues(alpha: 0.14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${result.percentage}%',
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.4,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${result.correctCount} OF ${result.totalQuestions}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  result.performanceTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  result.performanceMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  result.examTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerfectCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.softLight,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.lightGray),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: AppColors.emeraldGradient),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Perfect score',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'You answered every question correctly. Try a harder difficulty or a different module to keep growing.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () {
                    _retakeExam(context);
                  },
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text('Retake', style: TextStyle(fontSize: 12.5)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: 'Back to Course',
                icon: Icons.arrow_back_rounded,
                height: 50,
                onPressed: () {
                  _backToCourse(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.softColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final Color softColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: softColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(height: 9),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: color,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MissedQuestionCard extends StatelessWidget {
  const _MissedQuestionCard({
    required this.answer,
    required this.questionNumber,
  });

  final QuizAnswer answer;
  final int questionNumber;

  @override
  Widget build(BuildContext context) {
    final ExamQuestion question = answer.question;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.large),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$questionNumber',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'QUESTION',
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.textMuted,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.psychology_alt_outlined,
                      size: 10,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 3),
                    Text(
                      'AI FEEDBACK',
                      style: TextStyle(
                        fontSize: 7,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppColors.emerald,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            question.questionText,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.42,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _AnswerRow(
            label: 'Your answer',
            letter: answer.selectedOption,
            text: answer.selectedOptionText,
            isCorrect: false,
          ),
          const SizedBox(height: 7),
          _AnswerRow(
            label: 'Correct answer',
            letter: question.correctOption,
            text: answer.correctOptionText,
            isCorrect: true,
          ),
          const SizedBox(height: 12),
          AiExplanationCard(
            explanation: question.explanation,
            initiallyExpanded: true,
          ),
        ],
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.label,
    required this.letter,
    required this.text,
    required this.isCorrect,
  });

  final String label;
  final String letter;
  final String text;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final Color accent = isCorrect ? AppColors.emerald : AppColors.danger;
    final Color soft = isCorrect ? AppColors.emeraldSoft : AppColors.dangerSoft;
    String safeText = text.trim();
    if (safeText.isEmpty) {
      safeText = 'No answer text available.';
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: accent.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            isCorrect ? Icons.check_rounded : Icons.close_rounded,
            size: 15,
            color: accent,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 7.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$letter. $safeText',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
