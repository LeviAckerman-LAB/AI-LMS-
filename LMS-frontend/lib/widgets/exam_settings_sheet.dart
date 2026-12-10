import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'primary_button.dart';

class ExamSettings {
  const ExamSettings({required this.difficulty, required this.questionCount});

  final String difficulty;
  final int questionCount;
}

Future<ExamSettings?> showExamSettingsSheet(
  BuildContext context, {
  required String lectureTitle,
}) {
  return showModalBottomSheet<ExamSettings>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) {
      return ExamSettingsSheet(lectureTitle: lectureTitle);
    },
  );
}

class ExamSettingsSheet extends StatefulWidget {
  const ExamSettingsSheet({super.key, required this.lectureTitle});

  final String lectureTitle;

  @override
  State<ExamSettingsSheet> createState() => _ExamSettingsSheetState();
}

class _ExamSettingsSheetState extends State<ExamSettingsSheet> {
  String _difficulty = 'Medium';
  int _questionCount = 5;

  static const List<String> _difficulties = <String>['Easy', 'Medium', 'Hard'];
  static const List<int> _questionCounts = <int>[5, 10, 20, 30];

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.dialog),
          ),
          border: Border.all(color: palette.border),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: palette.onAccent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Generate AI Exam',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.lectureTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'DIFFICULTY',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (final String difficulty in _difficulties) ...<Widget>[
                    Expanded(
                      child: _DifficultyChoice(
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
              const SizedBox(height: 22),
              Text(
                'NUMBER OF QUESTIONS',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (final int count in _questionCounts) ...<Widget>[
                    Expanded(
                      child: _CountChoice(
                        count: count,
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
                    Icon(
                      Icons.bolt_rounded,
                      size: 18,
                      color: palette.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mistral AI will read the lecture PDF and write fresh questions with explanations. This usually takes a few seconds.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Generate with AI',
                icon: Icons.auto_awesome_rounded,
                onPressed: () {
                  Navigator.of(context).pop(
                    ExamSettings(
                      difficulty: _difficulty,
                      questionCount: _questionCount,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DifficultyChoice extends StatelessWidget {
  const _DifficultyChoice({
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
    return Material(
      color: isSelected ? palette.accent : palette.surface,
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(
              color: isSelected ? palette.accent : palette.border,
            ),
          ),
          alignment: Alignment.center,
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

class _CountChoice extends StatelessWidget {
  const _CountChoice({
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Material(
      color: isSelected ? palette.accent : palette.surface,
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(
              color: isSelected ? palette.accent : palette.border,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? palette.onAccent : palette.textPrimary,
                ),
              ),
              Text(
                'items',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? palette.onAccent.withValues(alpha: 0.78)
                      : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
