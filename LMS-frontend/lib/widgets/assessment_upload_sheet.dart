import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/file_type_utils.dart';
import '../models/course.dart';
import '../theme/app_theme.dart';
import '../widgets/file_type_badge.dart';
import '../widgets/liquid_glass_container.dart';

class AssessmentUploadDraft {
  const AssessmentUploadDraft({
    required this.courseId,
    required this.title,
    required this.assessmentType,
    required this.timeLimitMinutes,
    required this.instructions,
    required this.fileName,
    required this.bytes,
    required this.isPublished,
    this.availableFrom,
    this.dueAt,
  });

  final String courseId;
  final String title;
  final String assessmentType;
  final int timeLimitMinutes;
  final String instructions;
  final String fileName;
  final List<int> bytes;
  final bool isPublished;
  final String? availableFrom;
  final String? dueAt;
}

Future<AssessmentUploadDraft?> showAssessmentUploadSheet(
  BuildContext context, {
  required List<Course> courses,
}) {
  return showModalBottomSheet<AssessmentUploadDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) {
      return _AssessmentUploadSheet(courses: courses);
    },
  );
}

class _AssessmentUploadSheet extends StatefulWidget {
  const _AssessmentUploadSheet({required this.courses});

  final List<Course> courses;

  @override
  State<_AssessmentUploadSheet> createState() => _AssessmentUploadSheetState();
}

class _AssessmentUploadSheetState extends State<_AssessmentUploadSheet> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _instructionsController = TextEditingController();

  String? _courseId;
  String _assessmentType = 'exam';
  int _timeLimitMinutes = 30;
  bool _isPublished = true;
  String? _fileName;
  List<int>? _bytes;
  DateTime? _availableFrom;
  DateTime? _dueAt;
  String? _errorMessage;
  bool _isPickingFile = false;

  static const List<int> _timeLimitOptions = <int>[0, 15, 30, 45, 60, 90];

  @override
  void initState() {
    super.initState();
    if (widget.courses.length == 1) {
      _courseId = widget.courses.first.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    if (_isPickingFile) {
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
          _errorMessage = 'Files must be 10 MB or smaller.';
        });
        return;
      }

      final String title = _titleController.text.trim();
      setState(() {
        _fileName = picked.name;
        _bytes = bytes;
        _isPickingFile = false;
        if (title.isEmpty) {
          _titleController.text = picked.name;
        }
      });
    } catch (error) {
      setState(() {
        _isPickingFile = false;
        _errorMessage = 'The file picker could not open.';
      });
    }
  }

  Future<DateTime?> _pickDateTime({
    required DateTime initialDate,
    required TimeOfDay initialTime,
  }) async {
    final DateTime now = DateTime.now();
    final DateTime firstDate = DateTime(now.year, now.month, now.day);
    final DateTime lastDate = now.add(const Duration(days: 365));
    DateTime safeInitialDate = initialDate;
    if (safeInitialDate.isBefore(firstDate)) {
      safeInitialDate = firstDate;
    }
    if (safeInitialDate.isAfter(lastDate)) {
      safeInitialDate = lastDate;
    }

    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: safeInitialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (date == null) {
      return null;
    }
    if (!mounted) {
      return null;
    }
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (time == null) {
      return null;
    }
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickAvailableFrom() async {
    final DateTime? picked = await _pickDateTime(
      initialDate: _availableFrom ?? DateTime.now(),
      initialTime: _availableFrom == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(_availableFrom!),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _availableFrom = picked;
    });
  }

  Future<void> _pickDueAt() async {
    final DateTime? picked = await _pickDateTime(
      initialDate: _dueAt ?? DateTime.now().add(const Duration(days: 7)),
      initialTime: _dueAt == null
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay.fromDateTime(_dueAt!),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _dueAt = picked;
    });
  }

  void _submit() {
    final String title = _titleController.text.trim();
    if (_courseId == null || _courseId!.trim().isEmpty) {
      setState(() {
        _errorMessage = 'Choose a course for this assessment.';
      });
      return;
    }
    if (title.isEmpty) {
      setState(() {
        _errorMessage = 'Add a title for this assessment.';
      });
      return;
    }
    if (_fileName == null || _bytes == null) {
      setState(() {
        _errorMessage = 'Attach a file for this assessment.';
      });
      return;
    }

    if (_availableFrom != null && _dueAt != null) {
      if (!_dueAt!.isAfter(_availableFrom!)) {
        setState(() {
          _errorMessage = 'The due date must be after the open date.';
        });
        return;
      }
    }

    String? availableFromIso;
    if (_availableFrom != null) {
      availableFromIso = _availableFrom!.toUtc().toIso8601String();
    }

    String? dueAtIso;
    if (_dueAt != null) {
      dueAtIso = _dueAt!.toUtc().toIso8601String();
    }

    Navigator.of(context).pop(
      AssessmentUploadDraft(
        courseId: _courseId!,
        title: title,
        assessmentType: _assessmentType,
        timeLimitMinutes: _timeLimitMinutes,
        instructions: _instructionsController.text.trim(),
        fileName: _fileName!,
        bytes: _bytes!,
        isPublished: _isPublished,
        availableFrom: availableFromIso,
        dueAt: dueAtIso,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: LiquidGlassContainer(
          borderRadius: AppRadii.dialog,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.assignment_add, color: palette.textPrimary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Upload assessment',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: palette.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _courseId,
                  decoration: const InputDecoration(labelText: 'Course'),
                  items: <DropdownMenuItem<String>>[
                    for (final Course course in widget.courses)
                      DropdownMenuItem<String>(
                        value: course.id,
                        child: Text(course.title),
                      ),
                  ],
                  onChanged: (String? value) {
                    setState(() {
                      _courseId = value;
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Assessment title',
                  ),
                  maxLength: 200,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'TYPE',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: <Widget>[
                    _ChoiceChip(
                      label: 'Exam',
                      selected: _assessmentType == 'exam',
                      onTap: () {
                        setState(() {
                          _assessmentType = 'exam';
                        });
                      },
                    ),
                    _ChoiceChip(
                      label: 'Quiz',
                      selected: _assessmentType == 'quiz',
                      onTap: () {
                        setState(() {
                          _assessmentType = 'quiz';
                        });
                      },
                    ),
                    _ChoiceChip(
                      label: 'Activity',
                      selected: _assessmentType == 'activity',
                      onTap: () {
                        setState(() {
                          _assessmentType = 'activity';
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'TIME LIMIT',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final int minutes in _timeLimitOptions)
                      _ChoiceChip(
                        label: minutes == 0 ? 'None' : '$minutes min',
                        selected: _timeLimitMinutes == minutes,
                        onTap: () {
                          setState(() {
                            _timeLimitMinutes = minutes;
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickAvailableFrom,
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text(
                          _availableFrom == null
                              ? 'Opens immediately'
                              : _formatSchedule('Opens', _availableFrom!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (_availableFrom != null) ...<Widget>[
                      const SizedBox(width: AppSpacing.xs),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _availableFrom = null;
                          });
                        },
                        tooltip: 'Clear open date and time',
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: _pickDueAt,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    _dueAt == null
                        ? 'Add due date'
                        : _timestampLabel('Due', _dueAt),
                  ),
                ),
                if (_dueAt != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          _dueAt = null;
                        });
                      },
                      child: const Text('Clear due date'),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _instructionsController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Instructions (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Publish immediately',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Switch(
                      value: _isPublished,
                      onChanged: (bool value) {
                        setState(() {
                          _isPublished = value;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  onTap: _pickFile,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: palette.subtleFill,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        if (_fileName == null)
                          Icon(
                            Icons.upload_file_rounded,
                            color: palette.textPrimary,
                          )
                        else
                          FileTypeBadge(
                            fileType: FileTypeHelper.normalize(null, _fileName),
                            fileName: _fileName,
                            compact: true,
                          ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _isPickingFile
                                ? 'Opening file picker...'
                                : (_fileName ?? 'Choose a file to upload'),
                            style: TextStyle(
                              color: _fileName == null
                                  ? palette.textMuted
                                  : palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Icon(
                          Icons.folder_open_rounded,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_errorMessage != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submit,
                        child: const Text('Upload'),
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

  String _formatSchedule(String prefix, DateTime value) {
    final String hour = (value.hour % 12 == 0 ? 12 : value.hour % 12)
        .toString();
    final String minute = value.minute.toString().padLeft(2, '0');
    final String period = value.hour >= 12 ? 'PM' : 'AM';
    return '$prefix ${_monthName(value.month)} ${value.day}, ${value.year} '
        '· $hour:$minute $period';
  }

  String _monthName(int month) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (month < 1 || month > 12) {
      return '';
    }
    return months[month - 1];
  }

  String _timestampLabel(String prefix, DateTime? value) {
    if (value == null) {
      return prefix;
    }
    final String hour = value.hour.toString().padLeft(2, '0');
    final String minute = value.minute.toString().padLeft(2, '0');
    return '$prefix ${value.year}-${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')} $hour:$minute';
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.subtleFill,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: selected ? palette.accent : palette.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.onAccent : palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
