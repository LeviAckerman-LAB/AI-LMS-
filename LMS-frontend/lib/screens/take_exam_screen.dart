import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/file_type_utils.dart';
import '../models/exam_lifecycle.dart';
import '../models/exam_question.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/file_type_badge.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/primary_button.dart';
import 'attempt_result_screen.dart';

class TakeExamScreen extends StatefulWidget {
  const TakeExamScreen({super.key, required this.exam});

  final ExamSummary exam;

  @override
  State<TakeExamScreen> createState() => _TakeExamScreenState();
}

class _TakeExamScreenState extends State<TakeExamScreen> {
  ExamAttemptStart? _attempt;
  final Map<String, String> _answers = <String, String>{};
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;
  bool _timeExpired = false;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isPickingFile = false;
  String? _errorMessage;
  String? _saveError;
  String? _pickedFileName;
  List<int>? _pickedBytes;

  @override
  void initState() {
    super.initState();
    _startAttempt();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _startAttempt() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final ExamAttemptStart attempt =
          await ApiService.instance.startExamAttempt(widget.exam.id);
      for (final SavedExamAnswer saved in attempt.savedAnswers) {
        if (saved.selectedOption.trim().isNotEmpty) {
          _answers[saved.questionId] = saved.selectedOption;
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _attempt = attempt;
        _isLoading = false;
      });
      if (attempt.hasDeadline) {
        _startCountdown(attempt);
      }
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
        _errorMessage = 'We could not start this assessment.';
        _isLoading = false;
      });
    }
  }

  void _startCountdown(ExamAttemptStart attempt) {
    _countdownTimer?.cancel();
    DateTime startedAt = DateTime.now();
    final String? rawStartedAt = attempt.startedAt;
    if (rawStartedAt != null) {
      final DateTime? parsed = DateTime.tryParse(rawStartedAt);
      if (parsed != null) {
        startedAt = parsed.toLocal();
      }
    }

    DateTime deadline = startedAt.add(
      Duration(minutes: attempt.durationMinutes),
    );
    final String? rawExpiresAt = attempt.expiresAt;
    if (rawExpiresAt != null) {
      final DateTime? parsed = DateTime.tryParse(rawExpiresAt);
      if (parsed != null) {
        deadline = parsed.toLocal();
      } else if (attempt.remainingSeconds != null) {
        deadline = DateTime.now().add(
          Duration(seconds: attempt.remainingSeconds!),
        );
      }
    } else if (attempt.remainingSeconds != null) {
      deadline = DateTime.now().add(
        Duration(seconds: attempt.remainingSeconds!),
      );
    }

    void tick() {
      final Duration remaining = deadline.difference(DateTime.now());
      if (!mounted) {
        return;
      }
      if (remaining <= Duration.zero) {
        _countdownTimer?.cancel();
        setState(() {
          _remaining = Duration.zero;
          _timeExpired = true;
        });
        if (!_isSubmitting) {
          unawaited(_submitOnExpiry());
        }
        return;
      }
      setState(() {
        _remaining = remaining;
      });
    }

    tick();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      tick();
    });
  }

  Future<void> _submitOnExpiry() async {
    final ExamAttemptStart? attempt = _attempt;
    if (attempt == null) {
      return;
    }

    if (attempt.isManualUpload &&
        _pickedFileName != null &&
        _pickedBytes != null) {
      await _submitFile(skipConfirmation: true);
      return;
    }

    await _submit(skipConfirmation: true);
  }

  void _selectOption(String questionId, String letter) {
    if (_timeExpired) {
      return;
    }
    setState(() {
      _answers[questionId] = letter;
      _saveError = null;
    });
    unawaited(_autoSaveAnswer(questionId, letter));
  }

  Future<void> _autoSaveAnswer(String questionId, String letter) async {
    final ExamAttemptStart? attempt = _attempt;
    if (attempt == null) {
      return;
    }
    try {
      await ApiService.instance.saveExamAnswers(
        attempt.attemptId,
        <String, String>{questionId: letter},
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _saveError = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saveError = 'Answers are not syncing right now.';
        });
      }
    }
  }

  Future<void> _submit({bool skipConfirmation = false}) async {
    if (_isSubmitting) {
      return;
    }
    final ExamAttemptStart? attempt = _attempt;
    if (attempt == null) {
      return;
    }

    final int answeredCount = _answers.length;
    final int total = attempt.questions.length;
    if (!skipConfirmation) {
      final bool? shouldSubmit = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Submit assessment?'),
            content: Text(
              'You answered $answeredCount of $total questions. '
              'You cannot change answers after submitting.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
                child: const Text('Keep working'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                child: const Text('Submit'),
              ),
            ],
          );
        },
      );
      if (shouldSubmit != true) {
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      if (_answers.isNotEmpty) {
        await ApiService.instance.saveExamAnswers(
          attempt.attemptId,
          _answers,
        );
      }
      final AttemptResult result =
          await ApiService.instance.submitExamAttempt(attempt.attemptId);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return AttemptResultScreen(result: result);
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'We could not submit your assessment. Please try again.';
      });
    }
  }

  Future<void> _pickSubmissionFile() async {
    if (_isPickingFile || _timeExpired) {
      return;
    }
    setState(() {
      _isPickingFile = true;
      _errorMessage = null;
    });

    try {
      final PlatformFile? picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: FileTypeHelper.allowedExtensions,
      );
      if (picked == null) {
        setState(() {
          _isPickingFile = false;
        });
        return;
      }

      final List<int> bytes = await picked.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) {
        setState(() {
          _isPickingFile = false;
          _errorMessage = 'Submission files must be 10 MB or smaller.';
        });
        return;
      }
      setState(() {
        _pickedFileName = picked.name;
        _pickedBytes = bytes;
        _isPickingFile = false;
      });
    } catch (error) {
      setState(() {
        _isPickingFile = false;
        _errorMessage = 'The file picker could not open.';
      });
    }
  }

  Future<void> _openAssessmentAttachment() async {
    try {
      final String url = await ApiService.instance.getAssessmentAttachmentUrl(
        widget.exam.id,
      );
      await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.platformDefault,
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not open the assessment attachment.';
        });
      }
    }
  }

  Future<void> _submitFile({bool skipConfirmation = false}) async {
    if (_isSubmitting) {
      return;
    }
    final ExamAttemptStart? attempt = _attempt;
    if (attempt == null) {
      return;
    }
    final String? fileName = _pickedFileName;
    final List<int>? bytes = _pickedBytes;
    if (fileName == null || bytes == null) {
      setState(() {
        _errorMessage = 'Choose a response file before submitting.';
      });
      return;
    }

    if (!skipConfirmation) {
      final bool? shouldSubmit = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Submit file?'),
            content: Text(
              'You are submitting "$fileName". You cannot replace it after '
              'submitting.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                child: const Text('Submit'),
              ),
            ],
          );
        },
      );
      if (shouldSubmit != true) {
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final AttemptResult result = await ApiService.instance.submitAttemptFile(
        attemptId: attempt.attemptId,
        fileName: fileName,
        bytes: bytes,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return AttemptResultScreen(result: result);
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'We could not submit your file. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: Text(widget.exam.title),
      ),
      body: _buildBody(),
      bottomNavigationBar: _attempt == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: PrimaryButton(
                  label: _timeExpired
                      ? 'Assessment closed'
                      : (_attempt!.isManualUpload
                          ? 'Submit file'
                          : 'Submit assessment'),
                  icon: _timeExpired
                      ? Icons.lock_outline_rounded
                      : Icons.send_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _isSubmitting || _timeExpired
                      ? null
                      : (_attempt!.isManualUpload
                          ? () => _submitFile()
                          : () => _submit()),
                ),
              ),
            ),
    );
  }

  String _formatRemaining(Duration duration) {
    if (duration <= Duration.zero) {
      return '00:00';
    }
    final int hours = duration.inHours;
    final int minutes = duration.inMinutes % 60;
    final int seconds = duration.inSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_attempt == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InlineBanner(
                message: _errorMessage ?? 'Could not load this assessment.',
                onDismiss: () {
                  setState(() {
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _startAttempt,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final MonochromePalette palette = AppTheme.paletteOf(context);
    final ExamAttemptStart attempt = _attempt!;
    if (attempt.isManualUpload) {
      return _buildManualBody(palette, attempt);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.info_outline_rounded,
                color: palette.textPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${attempt.questions.length} questions · '
                  '${attempt.durationMinutes} minutes · '
                  '${_answers.length} answered',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (attempt.hasDeadline)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _timeExpired ? palette.accent : palette.subtleFill,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.timer_outlined,
                        size: 15,
                        color: _timeExpired
                            ? palette.onAccent
                            : palette.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _timeExpired
                            ? 'Time up'
                            : _formatRemaining(_remaining),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _timeExpired
                              ? palette.onAccent
                              : palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          InlineBanner(
            message: _errorMessage!,
            onDismiss: () {
              setState(() {
                _errorMessage = null;
              });
            },
          ),
        ],
        if (_saveError != null) ...<Widget>[
          const SizedBox(height: 12),
          InlineBanner(
            message: _saveError!,
            type: InlineBannerType.warning,
            onDismiss: () {
              setState(() {
                _saveError = null;
              });
            },
          ),
        ],
        const SizedBox(height: 16),
        for (int index = 0; index < attempt.questions.length; index++) ...<Widget>[
          IgnorePointer(
            ignoring: _timeExpired,
            child: _QuestionCard(
              number: index + 1,
              question: attempt.questions[index],
              selectedOption: _answers[attempt.questions[index].id],
              onSelect: (String letter) {
                _selectOption(attempt.questions[index].id, letter);
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _buildManualBody(
    MonochromePalette palette,
    ExamAttemptStart attempt,
  ) {
    final String attachmentName = attempt.attachmentName ?? 'Assessment file';
    final String instructions = attempt.instructions ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: <Widget>[
        LiquidGlassContainer(
          borderRadius: AppRadii.card,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              FileTypeBadge(
                fileType: attempt.attachmentType,
                fileName: attempt.attachmentName,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      attachmentName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      attempt.isTimed
                          ? '${attempt.timeLimitMinutes} minute limit · file submission'
                          : 'File submission · no time limit',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (attempt.hasDeadline)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _timeExpired ? palette.accent : palette.subtleFill,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    _timeExpired ? 'Time up' : _formatRemaining(_remaining),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _timeExpired
                          ? palette.onAccent
                          : palette.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (instructions.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          LiquidGlassContainer(
            borderRadius: AppRadii.card,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Instructions',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  instructions,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
        if (attempt.hasAttachment) ...<Widget>[
          const SizedBox(height: 12),
          LiquidGlassContainer(
            borderRadius: AppRadii.card,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.attach_file_rounded,
                  color: palette.textPrimary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'The assessment file is attached. Open it, complete the '
                    'work, then upload your response below.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _openAssessmentAttachment,
                  child: const Text('Open file'),
                ),
              ],
            ),
          ),
        ],
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          InlineBanner(
            message: _errorMessage!,
            onDismiss: () {
              setState(() {
                _errorMessage = null;
              });
            },
          ),
        ],
        const SizedBox(height: 16),
        LiquidGlassContainer(
          borderRadius: AppRadii.card,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Your submission',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Upload one file up to 10 MB. Accepted formats include '
                'documents, slides, sheets, text, code, archives, packet '
                'tracers, and images.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              if (_pickedFileName == null)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isPickingFile || _timeExpired
                        ? null
                        : _pickSubmissionFile,
                    icon: _isPickingFile
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_file_rounded, size: 18),
                    label: Text(
                      _isPickingFile
                          ? 'Opening picker...'
                          : (_timeExpired ? 'Closed' : 'Choose file'),
                    ),
                  ),
                )
              else
                Row(
                  children: <Widget>[
                    FileTypeBadge(
                      fileType: null,
                      fileName: _pickedFileName,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _pickedFileName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _isPickingFile || _timeExpired
                          ? null
                          : _pickSubmissionFile,
                      child: const Text('Replace'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
    required this.selectedOption,
    required this.onSelect,
  });

  final int number;
  final ExamQuestion question;
  final String? selectedOption;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.subtleFill,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${question.points} point${question.points == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            question.questionText,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          for (final QuizOption option in question.options) ...<Widget>[
            _OptionTile(
              option: option,
              isSelected: selectedOption == option.letter,
              onTap: () {
                onSelect(option.letter);
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final QuizOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Material(
      color: isSelected ? palette.subtleFill : palette.canvas,
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.button),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(
              color: isSelected ? palette.accent : palette.border,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? palette.accent : palette.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? palette.accent : palette.border,
                  ),
                ),
                child: Text(
                  option.letter,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? palette.onAccent : palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option.text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
