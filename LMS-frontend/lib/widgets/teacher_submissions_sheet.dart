import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/exam_lifecycle.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'liquid_glass_container.dart';

Future<void> showTeacherSubmissionsSheet(
  BuildContext context, {
  required ExamSummary exam,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) {
      return _TeacherSubmissionsSheet(exam: exam);
    },
  );
}

class _TeacherSubmissionsSheet extends StatefulWidget {
  const _TeacherSubmissionsSheet({required this.exam});

  final ExamSummary exam;

  @override
  State<_TeacherSubmissionsSheet> createState() =>
      _TeacherSubmissionsSheetState();
}

class _TeacherSubmissionsSheetState extends State<_TeacherSubmissionsSheet> {
  List<TeacherExamResult> _results = <TeacherExamResult>[];
  bool _isLoading = true;
  String? _errorMessage;
  final Set<String> _downloadingIds = <String>{};
  final Set<String> _gradingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  Future<void> _loadResults() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final List<TeacherExamResult> results = await ApiService.instance
          .getExamResults(widget.exam.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) {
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
        _errorMessage = 'Could not load submissions for this assessment.';
      });
    }
  }

  Future<void> _downloadSubmission(TeacherExamResult result) async {
    if (_downloadingIds.contains(result.attemptId)) {
      return;
    }
    setState(() {
      _downloadingIds.add(result.attemptId);
      _errorMessage = null;
    });
    try {
      final String url = await ApiService.instance.getAttemptSubmissionUrl(
        result.attemptId,
      );
      await launchUrl(Uri.parse(url), mode: LaunchMode.platformDefault);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not open this submission.');
    } finally {
      if (mounted) {
        setState(() {
          _downloadingIds.remove(result.attemptId);
        });
      }
    }
  }

  Future<void> _gradeResult(TeacherExamResult result) async {
    final _GradeDraft? draft = await showDialog<_GradeDraft>(
      context: context,
      builder: (BuildContext context) {
        return _GradeAttemptDialog(result: result);
      },
    );
    if (draft == null) {
      return;
    }
    if (!mounted) {
      return;
    }

    setState(() {
      _gradingIds.add(result.attemptId);
      _errorMessage = null;
    });
    try {
      await ApiService.instance.gradeAttempt(
        attemptId: result.attemptId,
        score: draft.score,
        maxScore: draft.maxScore,
        feedback: draft.feedback,
      );
      if (!mounted) {
        return;
      }
      _showMessage('Grade saved.');
      await _loadResults();
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not save the grade.');
    } finally {
      if (mounted) {
        setState(() {
          _gradingIds.remove(result.attemptId);
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LiquidGlassContainer(
          borderRadius: AppRadii.dialog,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.82,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.exam.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  _isLoading
                      ? 'Loading submissions...'
                      : '${_results.length} submissions',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_errorMessage != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No student has submitted this assessment yet.',
                      style: TextStyle(color: palette.textMuted),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _results.length,
                      separatorBuilder: (BuildContext context, int index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (BuildContext context, int index) {
                        return _buildResultCard(palette, _results[index]);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(
    MonochromePalette palette,
    TeacherExamResult result,
  ) {
    final bool isDownloading = _downloadingIds.contains(result.attemptId);
    final bool isGrading = _gradingIds.contains(result.attemptId);
    final String gradeLabel = result.status == 'graded'
        ? 'Edit Grade'
        : 'Grade';
    return Container(
      padding: const EdgeInsets.all(14),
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
              CircleAvatar(
                backgroundColor: palette.subtleFill,
                child: Text(
                  result.displayName.isEmpty
                      ? 'S'
                      : result.displayName.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      result.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (result.email != null && result.email!.trim().isNotEmpty)
                      Text(
                        result.email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _SubmissionStatusBadge(result: result),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (result.hasSubmissionFile)
                OutlinedButton.icon(
                  onPressed: isDownloading
                      ? null
                      : () {
                          _downloadSubmission(result);
                        },
                  icon: isDownloading
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Download Submission'),
                )
              else
                Text(
                  'No file attached',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
              FilledButton.icon(
                onPressed: isGrading
                    ? null
                    : () {
                        _gradeResult(result);
                      },
                icon: isGrading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.grade_outlined, size: 17),
                label: Text(gradeLabel),
              ),
            ],
          ),
          if (result.teacherFeedback != null &&
              result.teacherFeedback!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Feedback: ${result.teacherFeedback!.trim()}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _SubmissionStatusBadge extends StatelessWidget {
  const _SubmissionStatusBadge({required this.result});

  final TeacherExamResult result;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool pending = result.isPendingGrade;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: pending ? palette.accent : palette.subtleFill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        result.statusLabel,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: pending ? palette.onAccent : palette.textPrimary,
        ),
      ),
    );
  }
}

class _GradeDraft {
  const _GradeDraft({
    required this.score,
    required this.maxScore,
    this.feedback,
  });

  final double score;
  final double maxScore;
  final String? feedback;
}

class _GradeAttemptDialog extends StatefulWidget {
  const _GradeAttemptDialog({required this.result});

  final TeacherExamResult result;

  @override
  State<_GradeAttemptDialog> createState() => _GradeAttemptDialogState();
}

class _GradeAttemptDialogState extends State<_GradeAttemptDialog> {
  late final TextEditingController _scoreController;
  late final TextEditingController _maxScoreController;
  late final TextEditingController _feedbackController;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scoreController = TextEditingController(
      text: widget.result.score == null
          ? ''
          : AttemptResult.formatScore(widget.result.score),
    );
    _maxScoreController = TextEditingController(
      text: widget.result.maximumScore == null
          ? '100'
          : AttemptResult.formatScore(widget.result.maximumScore),
    );
    _feedbackController = TextEditingController(
      text: widget.result.teacherFeedback ?? '',
    );
  }

  @override
  void dispose() {
    _scoreController.dispose();
    _maxScoreController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  void _submit() {
    final double? score = double.tryParse(_scoreController.text.trim());
    final double? maxScore = double.tryParse(_maxScoreController.text.trim());

    if (maxScore == null || maxScore <= 0) {
      setState(() {
        _errorMessage = 'Enter a maximum score greater than 0.';
      });
      return;
    }
    if (score == null) {
      setState(() {
        _errorMessage = 'Enter a valid score.';
      });
      return;
    }
    if (score < 0 || score > maxScore) {
      setState(() {
        _errorMessage = 'Score must be between 0 and the maximum score.';
      });
      return;
    }

    final String feedback = _feedbackController.text.trim();
    Navigator.of(context).pop(
      _GradeDraft(
        score: score,
        maxScore: maxScore,
        feedback: feedback.isEmpty ? null : feedback,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: LiquidGlassContainer(
          borderRadius: AppRadii.dialog,
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.grade_rounded,
                      color: palette.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Grade submission',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.result.displayName,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _scoreController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Score'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _maxScoreController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Max Score'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _feedbackController,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Feedback (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_errorMessage != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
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
                        onPressed: _submit,
                        child: const Text('Save grade'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
