import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass_container.dart';

class AssessmentScheduleDraft {
  const AssessmentScheduleDraft({
    required this.timeLimitMinutes,
    this.availableFrom,
    this.dueAt,
  });

  final int timeLimitMinutes;
  final String? availableFrom;
  final String? dueAt;
}

Future<AssessmentScheduleDraft?> showAssessmentScheduleDialog(
  BuildContext context, {
  required String title,
  String? availableFrom,
  String? dueAt,
  int timeLimitMinutes = 30,
}) {
  return showDialog<AssessmentScheduleDraft>(
    context: context,
    builder: (BuildContext context) {
      return _AssessmentScheduleDialog(
        title: title,
        availableFrom: availableFrom,
        dueAt: dueAt,
        timeLimitMinutes: timeLimitMinutes,
      );
    },
  );
}

class _AssessmentScheduleDialog extends StatefulWidget {
  const _AssessmentScheduleDialog({
    required this.title,
    required this.timeLimitMinutes,
    this.availableFrom,
    this.dueAt,
  });

  final String title;
  final String? availableFrom;
  final String? dueAt;
  final int timeLimitMinutes;

  @override
  State<_AssessmentScheduleDialog> createState() =>
      _AssessmentScheduleDialogState();
}

class _AssessmentScheduleDialogState extends State<_AssessmentScheduleDialog> {
  static const List<int> _timeLimitOptions = <int>[0, 15, 30, 45, 60, 90];

  late int _timeLimitMinutes;
  DateTime? _availableFrom;
  DateTime? _dueAt;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _timeLimitMinutes = widget.timeLimitMinutes;
    _availableFrom = _parseLocal(widget.availableFrom);
    _dueAt = _parseLocal(widget.dueAt);
  }

  DateTime? _parseLocal(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value)?.toLocal();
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
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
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

  void _save() {
    if (_availableFrom != null && _dueAt != null) {
      if (!_dueAt!.isAfter(_availableFrom!)) {
        setState(() {
          _errorMessage = 'The due date must be after the open date.';
        });
        return;
      }
    }

    Navigator.of(context).pop(
      AssessmentScheduleDraft(
        timeLimitMinutes: _timeLimitMinutes,
        availableFrom: _availableFrom?.toUtc().toIso8601String(),
        dueAt: _dueAt?.toUtc().toIso8601String(),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);

    return Dialog(
      backgroundColor: Colors.transparent,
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
                  Icon(Icons.event_repeat_rounded, color: palette.textPrimary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Edit schedule',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.title,
                style: TextStyle(color: palette.textMuted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
                    ChoiceChip(
                      label: Text(minutes == 0 ? 'None' : '$minutes min'),
                      selected: _timeLimitMinutes == minutes,
                      onSelected: (bool selected) {
                        setState(() {
                          _timeLimitMinutes = minutes;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _pickAvailableFrom,
                icon: const Icon(Icons.schedule_rounded),
                label: Text(
                  _availableFrom == null
                      ? 'Opens immediately'
                      : _timestampLabel('Opens', _availableFrom),
                ),
              ),
              if (_availableFrom != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _availableFrom = null;
                      });
                    },
                    child: const Text('Clear open date'),
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: _pickDueAt,
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  _dueAt == null
                      ? 'No due date'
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
                      onPressed: _save,
                      child: const Text('Save schedule'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
