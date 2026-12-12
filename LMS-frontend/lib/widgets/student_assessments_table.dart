import 'package:flutter/material.dart';

import '../models/course.dart';
import '../models/exam_lifecycle.dart';
import '../theme/app_theme.dart';
import 'assessment_badges.dart';
import 'file_type_badge.dart';
import 'status_views.dart';

class StudentAssessmentEntry {
  const StudentAssessmentEntry({
    required this.course,
    required this.assessment,
    this.result,
  });

  final Course course;
  final ExamSummary assessment;
  final MyExamResult? result;
}

class StudentAssessmentsTable extends StatefulWidget {
  const StudentAssessmentsTable({
    super.key,
    required this.entries,
    required this.onOpen,
    required this.onViewResult,
  });

  final List<StudentAssessmentEntry> entries;
  final ValueChanged<StudentAssessmentEntry> onOpen;
  final ValueChanged<StudentAssessmentEntry> onViewResult;

  @override
  State<StudentAssessmentsTable> createState() =>
      _StudentAssessmentsTableState();
}

class _StudentAssessmentsTableState extends State<StudentAssessmentsTable> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);

    final List<StudentAssessmentEntry> filtered = <StudentAssessmentEntry>[];
    for (final StudentAssessmentEntry entry in widget.entries) {
      if (_filter == 'all' ||
          entry.assessment.assessmentType == _filter) {
        filtered.add(entry);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            AssessmentFilterChip(
              label: 'All',
              selected: _filter == 'all',
              onTap: () {
                setState(() {
                  _filter = 'all';
                });
              },
            ),
            AssessmentFilterChip(
              label: 'Exam',
              selected: _filter == 'exam',
              onTap: () {
                setState(() {
                  _filter = 'exam';
                });
              },
            ),
            AssessmentFilterChip(
              label: 'Quiz',
              selected: _filter == 'quiz',
              onTap: () {
                setState(() {
                  _filter = 'quiz';
                });
              },
            ),
            AssessmentFilterChip(
              label: 'Activity',
              selected: _filter == 'activity',
              onTap: () {
                setState(() {
                  _filter = 'activity';
                });
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (filtered.isEmpty)
          const EmptyState(
            icon: Icons.assignment_outlined,
            title: 'No assessments available',
            message:
                'Published assessments from your courses will appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: palette.border),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll<Color>(
                  palette.subtleFill,
                ),
                horizontalMargin: AppSpacing.md,
                columnSpacing: AppSpacing.lg,
                columns: <DataColumn>[
                  _heading(palette, 'TITLE'),
                  _heading(palette, 'TYPE'),
                  _heading(palette, 'OPENS'),
                  _heading(palette, 'CLOSES AT'),
                  _heading(palette, 'TIME LIMIT'),
                  _heading(palette, 'STATUS'),
                  _heading(palette, 'ACTION'),
                ],
                rows: <DataRow>[
                  for (final StudentAssessmentEntry entry in filtered)
                    _buildRow(context, palette, entry),
                ],
              ),
            ),
          ),
      ],
    );
  }

  DataColumn _heading(MonochromePalette palette, String label) {
    return DataColumn(
      label: Text(
        label,
        style: TextStyle(
          color: palette.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }

  DataRow _buildRow(
    BuildContext context,
    MonochromePalette palette,
    StudentAssessmentEntry entry,
  ) {
    final ExamSummary assessment = entry.assessment;
    final MyExamResult? result = entry.result;
    final bool isInProgress = result != null && result.status == 'in_progress';
    final bool hasFinalResult =
        result != null && result.status != 'in_progress';
    final bool canOpen = assessment.isOpenNow && !hasFinalResult;

    String actionLabel = 'Start';
    if (hasFinalResult) {
      if (result.isPendingGrade) {
        actionLabel = 'View submission';
      } else {
        actionLabel = 'View result';
      }
    } else if (isInProgress && assessment.isHardClosed) {
      actionLabel = 'Closed';
    } else if (isInProgress) {
      actionLabel = 'Resume';
    } else if (assessment.isScheduled) {
      actionLabel = 'Upcoming';
    } else if (assessment.isHardClosed) {
      actionLabel = 'Closed';
    }

    String statusLabel = assessment.statusLabel;
    if (isInProgress && assessment.isHardClosed) {
      statusLabel = 'Closed';
    } else if (isInProgress) {
      statusLabel = 'In progress';
    } else if (hasFinalResult) {
      if (result.isPendingGrade) {
        statusLabel = 'Pending Grade';
      } else if (result.status == 'auto_closed') {
        statusLabel = 'Closed';
      } else if (result.status == 'graded' || result.score != null) {
        statusLabel = 'Graded (${result.percentage}%)';
      } else {
        statusLabel = 'Submitted';
      }
    } else if (assessment.isScheduled) {
      statusLabel = 'Upcoming';
    }

    return DataRow(
      cells: <DataCell>[
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (assessment.isManualUpload)
                FileTypeBadge(
                  fileType: null,
                  fileName: assessment.attachmentName,
                  compact: true,
                )
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: palette.subtleFill,
                    borderRadius: BorderRadius.circular(AppRadii.small),
                  ),
                  child: Icon(
                    _typeIcon(assessment.assessmentType),
                    size: 17,
                    color: palette.textPrimary,
                  ),
                ),
              const SizedBox(width: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 230),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      assessment.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.course.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        DataCell(
          Text(
            assessment.assessmentTypeLabel,
            style: TextStyle(
              color: palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 175),
            child: Text(
              assessment.opensLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
        ),
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 175),
            child: Text(
              assessment.dueDateLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
        ),
        DataCell(
          Text(
            assessment.timeLimitLabel,
            style: TextStyle(color: palette.textSecondary),
          ),
        ),
        DataCell(
          AssessmentStatusBadge(
            label: statusLabel,
            emphasized: assessment.isOpenNow && !hasFinalResult,
          ),
        ),
        DataCell(
          hasFinalResult
              ? TextButton(
                  onPressed: () => widget.onViewResult(entry),
                  child: const Text('View result'),
                )
              : TextButton(
                  onPressed: canOpen
                      ? () => widget.onOpen(entry)
                      : null,
                  child: Text(actionLabel),
                ),
        ),
      ],
    );
  }

  IconData _typeIcon(String assessmentType) {
    if (assessmentType == 'quiz') {
      return Icons.quiz_rounded;
    }
    if (assessmentType == 'activity') {
      return Icons.task_alt_rounded;
    }
    return Icons.assignment_rounded;
  }
}
