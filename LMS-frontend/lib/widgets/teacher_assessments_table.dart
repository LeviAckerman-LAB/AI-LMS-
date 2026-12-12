import 'package:flutter/material.dart';

import '../models/course.dart';
import '../models/exam_lifecycle.dart';
import '../theme/app_theme.dart';
import 'assessment_badges.dart';
import 'file_type_badge.dart';
import 'status_views.dart';

class TeacherAssessmentEntry {
  const TeacherAssessmentEntry({
    required this.course,
    required this.assessment,
  });

  final Course course;
  final ExamSummary assessment;
}

class TeacherAssessmentsTable extends StatefulWidget {
  const TeacherAssessmentsTable({
    super.key,
    required this.entries,
    required this.onViewResults,
    required this.onDownload,
    required this.onEditSchedule,
    required this.onTogglePublish,
    required this.onDelete,
  });

  final List<TeacherAssessmentEntry> entries;
  final ValueChanged<TeacherAssessmentEntry> onViewResults;
  final ValueChanged<TeacherAssessmentEntry> onDownload;
  final ValueChanged<TeacherAssessmentEntry> onEditSchedule;
  final ValueChanged<TeacherAssessmentEntry> onTogglePublish;
  final ValueChanged<TeacherAssessmentEntry> onDelete;

  @override
  State<TeacherAssessmentsTable> createState() =>
      _TeacherAssessmentsTableState();
}

class _TeacherAssessmentsTableState extends State<TeacherAssessmentsTable> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);

    final List<TeacherAssessmentEntry> filtered =
        <TeacherAssessmentEntry>[];
    for (final TeacherAssessmentEntry entry in widget.entries) {
      if (_filter == 'all' || entry.assessment.assessmentType == _filter) {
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
            title: 'No assessments here yet',
            message: 'Upload a file or generate one from a lecture.',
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
                  _header(palette, 'TITLE'),
                  _header(palette, 'TYPE'),
                  _header(palette, 'MODE'),
                  _header(palette, 'OPENS'),
                  _header(palette, 'DUE'),
                  _header(palette, 'TIME LIMIT'),
                  _header(palette, 'STATUS'),
                  _header(palette, 'ACTIONS'),
                ],
                rows: <DataRow>[
                  for (final TeacherAssessmentEntry entry in filtered)
                    _buildRow(context, palette, entry),
                ],
              ),
            ),
          ),
      ],
    );
  }

  DataColumn _header(MonochromePalette palette, String label) {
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
    TeacherAssessmentEntry entry,
  ) {
    final ExamSummary assessment = entry.assessment;
    final bool canDelete =
        assessment.isDraft || assessment.isManualUpload;
    final bool canToggle = !assessment.isClosed;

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
                    Icons.auto_awesome_rounded,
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
          Text(
            assessment.creationModeLabel,
            style: TextStyle(color: palette.textSecondary),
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
            label: assessment.statusLabel,
            emphasized: assessment.isOpenNow,
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                tooltip: 'Results / submissions',
                onPressed: () => widget.onViewResults(entry),
                icon: Icon(
                  Icons.fact_check_outlined,
                  size: 18,
                  color: palette.textPrimary,
                ),
              ),
              IconButton(
                tooltip: 'Download attachment',
                onPressed: assessment.hasAttachment
                    ? () => widget.onDownload(entry)
                    : null,
                icon: Icon(
                  Icons.download_rounded,
                  size: 18,
                  color: assessment.hasAttachment
                      ? palette.textPrimary
                      : palette.textMuted,
                ),
              ),
              IconButton(
                tooltip: 'Edit schedule',
                onPressed: () => widget.onEditSchedule(entry),
                icon: Icon(
                  Icons.event_repeat_rounded,
                  size: 18,
                  color: palette.textPrimary,
                ),
              ),
              IconButton(
                tooltip: assessment.isPublished ? 'Unpublish' : 'Publish',
                onPressed: canToggle
                    ? () => widget.onTogglePublish(entry)
                    : null,
                icon: Icon(
                  assessment.isPublished
                      ? Icons.visibility_off_outlined
                      : Icons.publish_rounded,
                  size: 18,
                  color: canToggle
                      ? palette.textPrimary
                      : palette.textMuted,
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: canDelete
                    ? () => widget.onDelete(entry)
                    : null,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: canDelete
                      ? palette.textPrimary
                      : palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
