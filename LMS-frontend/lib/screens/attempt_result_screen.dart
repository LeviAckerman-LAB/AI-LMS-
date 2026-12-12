import 'package:flutter/material.dart';

import '../models/exam_lifecycle.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';

class AttemptResultScreen extends StatefulWidget {
  const AttemptResultScreen({super.key, this.result, this.attemptId});

  final AttemptResult? result;
  final String? attemptId;

  @override
  State<AttemptResultScreen> createState() => _AttemptResultScreenState();
}

class _AttemptResultScreenState extends State<AttemptResultScreen> {
  AttemptResult? _result;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _result = widget.result;
    if (_result == null) {
      _loadResult();
    }
  }

  Future<void> _loadResult() async {
    final String? attemptId = widget.attemptId;
    if (attemptId == null || attemptId.trim().isEmpty) {
      setState(() {
        _errorMessage = 'This result could not be found.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final AttemptResult result =
          await ApiService.instance.getAttemptResult(attemptId);
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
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
        _errorMessage = 'We could not load this result.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: const Text('Assessment result'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final AttemptResult? result = _result;
    if (result == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InlineBanner(
                message: _errorMessage ?? 'This result could not be loaded.',
                onDismiss: () {
                  setState(() {
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadResult,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: <Widget>[
        _buildScoreCard(result),
        if (!result.isPendingGrade &&
            result.teacherFeedback != null &&
            result.teacherFeedback!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          _FeedbackCard(feedback: result.teacherFeedback!.trim()),
        ],
        if (!result.isPendingGrade && !result.hasSubmissionFile) ...<Widget>[
          const SizedBox(height: 18),
          Text(
            'Review',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (result.answers.isEmpty)
            const _EmptyReview()
          else
            for (final AttemptReviewAnswer answer in result.answers) ...<Widget>[
              _AnswerCard(answer: answer),
              const SizedBox(height: 10),
            ],
        ],
      ],
    );
  }

  Widget _buildScoreCard(AttemptResult result) {
    if (result.isPendingGrade) {
      return _PendingGradeCard(result: result);
    }

    final bool passed = result.percentage >= 50;
    final String scoreText = '${AttemptResult.formatScore(result.score)} / '
        '${AttemptResult.formatScore(result.maximumScore)} points';
    String summaryMessage;
    if (result.hasSubmissionFile) {
      summaryMessage = 'Your submission was reviewed by your instructor.';
    } else if (passed) {
      summaryMessage = 'Nice work. Review any missed questions below.';
    } else {
      summaryMessage = 'Review the explanations below before trying again.';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: passed
              ? AppColors.navyGradient
              : const <Color>[AppColors.charcoal, AppColors.darkGray],
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            result.examTitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          Text(
            result.courseTitle,
            style: const TextStyle(
              color: AppColors.lightGray,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${result.percentage}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -2,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Text(
                  scoreText,
                  style: const TextStyle(
                    color: AppColors.lightGray,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summaryMessage,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingGradeCard extends StatelessWidget {
  const _PendingGradeCard({required this.result});

  final AttemptResult result;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            result.examTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            result.courseTitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 15,
                  color: palette.textPrimary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Pending Grade',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Submitted — Awaiting Instructor Review',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
            'Your submission has been received. Your grade and feedback '
            'will appear here once your instructor finishes checking your '
            'work.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.feedback});

  final String feedback;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
                Icons.rate_review_outlined,
                size: 18,
                color: palette.textPrimary,
              ),
              const SizedBox(width: 8),
              Text(
                'Instructor feedback',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            feedback,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer});

  final AttemptReviewAnswer answer;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool isCorrect = answer.isCorrect == true;
    final String selected = answer.selectedOption ?? '';
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          isCorrect ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
          color: palette.textPrimary,
        ),
        title: Text(
          'Question ${answer.orderNumber}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        subtitle: Text(
          isCorrect ? 'Correct' : 'Incorrect',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isCorrect ? palette.textPrimary : palette.textMuted,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            answer.questionText,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          _AnswerLine(
            label: 'Your answer',
            value: selected.isEmpty
                ? 'Not answered'
                : '${answer.optionText(selected)} ($selected)',
            color: palette.textPrimary,
          ),
          const SizedBox(height: 6),
          _AnswerLine(
            label: 'Correct answer',
            value: '${answer.optionText(answer.correctOption)} '
                '(${answer.correctOption})',
            color: palette.textSecondary,
          ),
          if (answer.explanation.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.subtleFill,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                answer.explanation,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _EmptyReview extends StatelessWidget {
  const _EmptyReview();

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        'A detailed review is not available for this attempt.',
        style: TextStyle(color: palette.textSecondary),
      ),
    );
  }
}
