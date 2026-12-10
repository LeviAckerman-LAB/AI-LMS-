import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/exam_question.dart';
import '../services/api_exception.dart';
import '../theme/app_theme.dart';
import 'inline_banner.dart';
import 'primary_button.dart';

Future<GeneratedExam?> showAiGenerationDialog(
  BuildContext context, {
  required Future<GeneratedExam> Function() generate,
}) {
  return showDialog<GeneratedExam>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return AiGenerationDialog(generate: generate);
    },
  );
}

class AiGenerationDialog extends StatefulWidget {
  const AiGenerationDialog({super.key, required this.generate});

  final Future<GeneratedExam> Function() generate;

  @override
  State<AiGenerationDialog> createState() => _AiGenerationDialogState();
}

class _AiGenerationDialogState extends State<AiGenerationDialog> {
  static const List<String> _stepLabels = <String>[
    'Reading lecture PDF...',
    'Analyzing concepts with Mistral AI...',
    'Validating exam questions...',
    'Preparing your quiz...',
  ];

  Timer? _stepTimer;
  int _activeStep = 0;
  bool _isFinished = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startGeneration();
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    super.dispose();
  }

  Future<void> _startGeneration() async {
    _stepTimer?.cancel();
    setState(() {
      _activeStep = 0;
      _isFinished = false;
      _errorMessage = null;
    });

    _stepTimer = Timer.periodic(const Duration(milliseconds: 1600), (
      Timer timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_activeStep < 2) {
        setState(() {
          _activeStep = _activeStep + 1;
        });
      }
    });

    try {
      final GeneratedExam exam = await widget.generate();
      if (!mounted) {
        return;
      }
      _stepTimer?.cancel();
      setState(() {
        _activeStep = 3;
        _isFinished = true;
      });
      HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 850));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(exam);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      _stepTimer?.cancel();
      setState(() {
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _stepTimer?.cancel();
      setState(() {
        _errorMessage =
            'Something unexpected happened while generating the exam. Please try again.';
      });
    }
  }

  void _closeDialog() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool hasError = _errorMessage != null;
    final double progressValue = _isFinished ? 1 : (_activeStep + 1) / 4;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(AppRadii.dialog),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: hasError ? palette.subtleFill : palette.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.border),
                ),
                child: Icon(
                  hasError
                      ? Icons.error_outline_rounded
                      : _isFinished
                      ? Icons.check_circle_outline_rounded
                      : Icons.auto_awesome_rounded,
                  color: hasError ? palette.textPrimary : palette.onAccent,
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                hasError
                    ? 'Generation interrupted'
                    : _isFinished
                    ? 'Your exam is ready'
                    : 'Crafting your exam',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                hasError
                    ? 'The AI pipeline stopped before the quiz was ready.'
                    : 'Mistral AI is turning this lecture into a practice exam.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              if (hasError) ...<Widget>[
                InlineBanner(
                  message: _errorMessage!,
                  type: InlineBannerType.error,
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Try again',
                  icon: Icons.refresh_rounded,
                  onPressed: _startGeneration,
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _closeDialog, child: const Text('Close')),
              ] else ...<Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progressValue),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    builder:
                        (BuildContext context, double value, Widget? child) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            backgroundColor: AppColors.border,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.emerald,
                            ),
                          );
                        },
                  ),
                ),
                const SizedBox(height: 18),
                for (
                  int index = 0;
                  index < _stepLabels.length;
                  index = index + 1
                )
                  _StepRow(
                    label: _stepLabels[index],
                    isComplete: _isFinished || index < _activeStep,
                    isActive: !_isFinished && index == _activeStep,
                  ),
                const SizedBox(height: 16),
                Text(
                  _isFinished
                      ? 'Opening your quiz now...'
                      : 'This usually takes a few seconds. Keep this screen open.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.isComplete,
    required this.isActive,
  });

  final String label;
  final bool isComplete;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          SizedBox(width: 26, height: 26, child: _buildIndicator()),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isComplete || isActive
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: isComplete
                    ? AppColors.textPrimary
                    : isActive
                    ? AppColors.emerald
                    : AppColors.textMuted,
              ),
            ),
          ),
          if (isComplete)
            const Icon(
              Icons.check_circle_rounded,
              size: 17,
              color: AppColors.emerald,
            ),
        ],
      ),
    );
  }

  Widget _buildIndicator() {
    if (isComplete) {
      return Container(
        decoration: const BoxDecoration(
          color: AppColors.emeraldSoft,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 16,
          color: AppColors.emerald,
        ),
      );
    }
    if (isActive) {
      return const Center(
        child: SizedBox(
          width: 17,
          height: 17,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.emerald,
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 1.5),
      ),
      child: const Center(
        child: CircleAvatar(radius: 3, backgroundColor: AppColors.border),
      ),
    );
  }
}
