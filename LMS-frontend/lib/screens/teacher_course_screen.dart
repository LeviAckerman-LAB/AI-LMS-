import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/file_type_utils.dart';
import '../models/course.dart';
import '../models/enrollment.dart';
import '../models/exam_lifecycle.dart';
import '../models/lecture.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/file_type_badge.dart';
import '../widgets/inline_banner.dart';
import 'attempt_result_screen.dart';

class TeacherCourseScreen extends StatefulWidget {
  const TeacherCourseScreen({super.key, required this.course});

  final Course course;

  @override
  State<TeacherCourseScreen> createState() => _TeacherCourseScreenState();
}

class _TeacherCourseScreenState extends State<TeacherCourseScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late Course _course;

  EnrollmentCodeStatus? _codeStatus;
  List<EnrolledStudent> _students = <EnrolledStudent>[];
  List<Lecture> _lectures = <Lecture>[];
  List<ExamSummary> _exams = <ExamSummary>[];
  String? _plainCode;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _course = widget.course;
    _tabController = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    await Future.wait(<Future<void>>[
      _loadEnrollmentCode(),
      _loadStudents(),
      _loadLectures(),
      _loadExams(),
    ]);
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadEnrollmentCode() async {
    try {
      final EnrollmentCodeStatus status =
          await ApiService.instance.getEnrollmentCodeStatus(
        widget.course.id,
      );
      if (mounted) {
        setState(() {
          _codeStatus = status;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not load the enrollment code.';
        });
      }
    }
  }

  Future<void> _loadStudents() async {
    try {
      final List<EnrolledStudent> students =
          await ApiService.instance.getEnrolledStudents(widget.course.id);
      if (mounted) {
        setState(() {
          _students = students;
        });
      }
    } catch (error) {
      return;
    }
  }

  Future<void> _loadLectures() async {
    try {
      final List<Lecture> lectures =
          await ApiService.instance.getLectures(widget.course.id);
      if (mounted) {
        setState(() {
          _lectures = lectures;
        });
      }
    } catch (error) {
      return;
    }
  }

  Future<void> _loadExams() async {
    try {
      final List<ExamSummary> exams =
          await ApiService.instance.getCourseExams(widget.course.id);
      if (mounted) {
        setState(() {
          _exams = exams;
        });
      }
    } catch (error) {
      return;
    }
  }

  Future<void> _generateEnrollmentCode() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      final EnrollmentCode code =
          await ApiService.instance.createEnrollmentCode(
        widget.course.id,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _plainCode = code.code;
        _codeStatus = EnrollmentCodeStatus(
          courseId: code.courseId,
          hasCode: true,
          codeHint: code.codeHint,
          isOpen: code.isOpen,
          expiresAt: code.expiresAt,
          maxStudents: code.maxStudents,
          enrolledCount: code.enrolledCount,
          createdAt: code.createdAt,
          updatedAt: code.updatedAt,
        );
      });
      await _showCodeDialog(code.code);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not create the enrollment code.';
      });
    }
  }

  Future<void> _showCodeDialog(String code) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Enrollment code ready'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Share this code with your students. It is only shown in full now.',
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                ),
                child: Text(
                  code,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w800,
                    color: AppColors.emerald,
                  ),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Done'),
            ),
            FilledButton.icon(
              onPressed: () {
                _copyToClipboard(code);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _copyToClipboard(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code copied to clipboard')),
    );
  }

  Future<void> _toggleEnrollment(bool isOpen) async {
    final EnrollmentCodeStatus? status = _codeStatus;
    if (status == null) {
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      final EnrollmentCodeStatus updated =
          await ApiService.instance.updateEnrollmentCodeSettings(
        widget.course.id,
        isOpen: isOpen,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _codeStatus = updated;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not update enrollment settings.';
      });
    }
  }

  Future<void> _uploadLecture() async {
    final PlatformFile? picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: FileTypeHelper.allowedExtensions,
    );
    if (picked == null) {
      return;
    }

    final List<int> bytes = await picked.readAsBytes();
    if (bytes.length > 10 * 1024 * 1024) {
      setState(() {
        _errorMessage = 'Lecture files must be 10 MB or smaller.';
      });
      return;
    }

    String title = picked.name;
    final int dotIndex = title.lastIndexOf('.');
    if (dotIndex > 0) {
      title = title.substring(0, dotIndex);
    }
    title = title.replaceAll('_', ' ').trim();
    if (title.isEmpty) {
      title = 'Lecture';
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.createLecture(
        courseId: widget.course.id,
        title: title,
        description: '',
        fileName: picked.name,
        bytes: bytes,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      await _loadLectures();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lecture uploaded')),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not upload the lecture.';
      });
    }
  }

  Future<void> _generateExam(Lecture lecture) async {
    final _GenerationSettings? settings =
        await showDialog<_GenerationSettings>(
      context: context,
      builder: (BuildContext context) {
        return const _ExamGenerationDialog();
      },
    );
    if (settings == null) {
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.generateExam(
        lectureId: lecture.id,
        numberOfQuestions: settings.numberOfQuestions,
        difficulty: settings.difficulty,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      await _loadExams();
      if (!mounted) {
        return;
      }
      _tabController.animateTo(3);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft assessment generated')),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not generate the assessment.';
      });
    }
  }

  Future<void> _changeExamStatus(ExamSummary exam, String status) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.updateExamStatus(exam.id, status);
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      await _loadExams();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not update the assessment.';
      });
    }
  }

  Future<void> _deleteExam(ExamSummary exam) async {
    final bool? shouldDelete = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete draft?'),
          content: Text('Delete "${exam.title}" and its related data?'),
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
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (shouldDelete != true) {
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ApiService.instance.deleteExam(exam.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      await _loadExams();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not delete the assessment.';
      });
    }
  }

  Future<void> _showResults(ExamSummary exam) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      final List<TeacherExamResult> results =
          await ApiService.instance.getExamResults(exam.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (BuildContext context) {
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.72,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      exam.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${results.length} attempts',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    if (results.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('No student has attempted this assessment yet.'),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: results.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (BuildContext context, int index) {
                            final TeacherExamResult result = results[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              onTap: () {
                                Navigator.of(context).pop();
                                _openAttemptResult(result.attemptId);
                              },
                              leading: CircleAvatar(
                                backgroundColor: AppColors.emeraldSoft,
                                child: Text(
                                  result.displayName.isEmpty
                                      ? 'S'
                                      : result.displayName
                                          .substring(0, 1)
                                          .toUpperCase(),
                                  style: const TextStyle(
                                    color: AppColors.emerald,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(result.displayName),
                              subtitle: Text(result.status),
                              trailing: Text(
                                result.scoreLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
        _errorMessage = 'Could not load assessment results.';
      });
    }
  }

  Future<void> _openAttemptResult(String attemptId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return AttemptResultScreen(attemptId: attemptId);
        },
      ),
    );
  }

  Future<void> _openPdf(Lecture lecture) async {    try {
      final String url =
          await ApiService.instance.getLectureDownloadUrl(lecture.id);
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
          _errorMessage = 'Could not open the lecture file.';
        });
      }
    }
  }

  Future<void> _editCourse() async {
    String title = _course.title;
    String description = _course.description;

    final bool? shouldSave = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit course'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                initialValue: title,
                autofocus: true,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Course title'),
                onChanged: (String value) {
                  title = value;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: description,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Description',
                ),
                onChanged: (String value) {
                  description = value;
                },
              ),
            ],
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    title = title.trim();
    description = description.trim();

    if (shouldSave != true) {
      return;
    }
    if (title.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a course title.';
      });
      return;
    }

    try {
      final Course updated = await ApiService.instance.updateCourse(
        _course.id,
        title: title,
        description: description,
      );
      if (mounted) {
        setState(() {
          _course = updated;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not update the course.';
        });
      }
    }
  }

  Future<void> _deleteCourse() async {    final bool? shouldDelete = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete course?'),
          content: const Text(
            'This only works when no students are enrolled. '
                  'Lectures, assessments, and codes will be removed.',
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
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (shouldDelete != true) {
      return;
    }

    try {
      await ApiService.instance.deleteCourse(widget.course.id);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not delete the course.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: Text(_course.title),
        bottom: TabBar(
          controller: _tabController,
          labelColor: palette.textPrimary,
          unselectedLabelColor: palette.textMuted,
          indicatorColor: palette.accent,
          tabs: const <Widget>[
            Tab(text: 'Enrollment'),
            Tab(text: 'Students'),
            Tab(text: 'Lectures'),
            Tab(text: 'Assessments'),
          ],
        ),
        actions: <Widget>[
          PopupMenuButton<String>(
            onSelected: (String value) {
              if (value == 'edit') {
                _editCourse();
              }
              if (value == 'delete') {
                _deleteCourse();
              }
            },
            itemBuilder: (BuildContext context) {
              return const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'edit',
                  child: Text('Edit course'),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text('Delete course'),
                ),
              ];
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: <Widget>[
                _buildEnrollmentTab(),
                _buildStudentsTab(),
                _buildLecturesTab(),
                _buildExamsTab(),
              ],
            ),
    );
  }

  Widget _buildEnrollmentTab() {
    final EnrollmentCodeStatus? status = _codeStatus;
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          if (_errorMessage != null) ...<Widget>[
            InlineBanner(
              message: _errorMessage!,
              onDismiss: () {
                setState(() {
                  _errorMessage = null;
                });
              },
            ),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(AppRadii.extraLarge),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.vpn_key_rounded,
                        color: AppColors.emerald,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Enrollment code',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'Share one code instead of a course ID',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (status == null)
                  const Text('Could not load the enrollment code.')
                else if (!status.hasCode)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'No code yet. Generate one to let students join this course.',
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _isBusy ? null : _generateEnrollmentCode,
                        icon: const Icon(Icons.autorenew_rounded),
                        label: const Text('Generate code'),
                      ),
                    ],
                  )
                else ...<Widget>[
                  if (_plainCode != null) ...<Widget>[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: SelectableText(
                              _plainCode!,
                              style: const TextStyle(
                                fontSize: 22,
                                letterSpacing: 2.4,
                                fontWeight: FontWeight.w800,
                                color: AppColors.emerald,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              _copyToClipboard(_plainCode!);
                            },
                            icon: const Icon(
                              Icons.copy_rounded,
                              color: AppColors.emerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else ...<Widget>[
                    Text(
                      'Active code ends with ${status.codeHint ?? '----'}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'The full code is hidden after you leave this screen. '
                      'Regenerate it if you need to share it again.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          status.maxStudents == null
                              ? '${status.enrolledCount} students enrolled'
                              : '${status.enrolledCount} of '
                                  '${status.maxStudents} seats used',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Switch(
                        value: status.isOpen,
                        onChanged: _isBusy
                            ? null
                            : (bool value) {
                                _toggleEnrollment(value);
                              },
                      ),
                    ],
                  ),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _isBusy ? null : _generateEnrollmentCode,
                          icon: const Icon(Icons.autorenew_rounded, size: 18),
                          label: const Text('Regenerate'),
                        ),
                      ),
                      if (_plainCode != null) ...<Widget>[
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              _copyToClipboard(_plainCode!);
                            },
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Copy'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    status.isOpen
                        ? 'Students can join with this code.'
                        : 'Enrollment is currently closed.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: status.isOpen
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentsTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Text(
            'Enrolled students',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (_students.isEmpty)
            const _EmptyTab(
              icon: Icons.people_outline_rounded,
              title: 'No students yet',
              message:
                  'Share the enrollment code and students will appear here.',
            )
          else
            for (final EnrolledStudent student in _students) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      backgroundColor: AppColors.emeraldSoft,
                      child: Text(
                        student.displayName.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.emerald,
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
                            student.displayName,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          if (student.email != null)
                            Text(
                              student.email!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildLecturesTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Lectures',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.icon(
                onPressed: _isBusy ? null : _uploadLecture,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Upload file'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_lectures.isEmpty)
            const _EmptyTab(
              icon: Icons.folder_open_rounded,
              title: 'No lectures yet',
              message:
                  'Upload a lecture file, then generate an AI assessment from it.',
            )
          else
            for (final Lecture lecture in _lectures) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        FileTypeBadge(
                          fileType: lecture.normalizedFileType,
                          fileName: lecture.fileName,
                          compact: true,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            lecture.title,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    if (lecture.description.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        lecture.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () {
                            _openPdf(lecture);
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: const Text('Open'),
                        ),
                        FilledButton.icon(
                          onPressed: _isBusy
                              ? null
                              : () {
                                  _generateExam(lecture);
                                },
                          icon: const Icon(Icons.auto_awesome_rounded,
                              size: 17),
                          label: const Text('Generate exam'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildExamsTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Text(
            'Assessments',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (_exams.isEmpty)
            const _EmptyTab(
              icon: Icons.assignment_outlined,
              title: 'No assessments yet',
              message:
                  'Generate an assessment from a lecture, then publish it for students.',
            )
          else
            for (final ExamSummary exam in _exams) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            exam.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        _ExamStatusChip(exam: exam),
                      ],
                    ),
                    if (exam.description.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        exam.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        if (exam.isDraft)
                          FilledButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () {
                                    _changeExamStatus(exam, 'published');
                                  },
                            icon: const Icon(Icons.publish_rounded,
                                size: 17),
                            label: const Text('Publish'),
                          ),
                        if (exam.isPublished)
                          OutlinedButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () {
                                    _changeExamStatus(exam, 'closed');
                                  },
                            icon: const Icon(Icons.lock_rounded, size: 17),
                            label: const Text('Close'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _isBusy
                              ? null
                              : () {
                                  _showResults(exam);
                                },
                          icon: const Icon(Icons.insights_rounded, size: 17),
                          label: const Text('Results'),
                        ),
                        if (exam.isDraft)
                          TextButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () {
                                    _deleteExam(exam);
                                  },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                              color: AppColors.danger,
                            ),
                            label: const Text(
                              'Delete',
                              style: TextStyle(color: AppColors.danger),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _ExamStatusChip extends StatelessWidget {
  const _ExamStatusChip({required this.exam});

  final ExamSummary exam;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    Color background = palette.subtleFill;
    Color foreground = palette.textSecondary;
    if (exam.isOpenNow) {
      background = palette.accent;
      foreground = palette.onAccent;
    }
    if (exam.isHardClosed || exam.isScheduled) {
      background = palette.subtleFill;
      foreground = palette.textMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        exam.statusLabel,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.large),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 34, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _GenerationSettings {
  const _GenerationSettings({
    required this.numberOfQuestions,
    required this.difficulty,
  });

  final int numberOfQuestions;
  final String difficulty;
}

class _ExamGenerationDialog extends StatefulWidget {
  const _ExamGenerationDialog();

  @override
  State<_ExamGenerationDialog> createState() => _ExamGenerationDialogState();
}

class _ExamGenerationDialogState extends State<_ExamGenerationDialog> {
  int _numberOfQuestions = 5;
  String _difficulty = 'Medium';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Generate exam'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DropdownButtonFormField<int>(
            initialValue: _numberOfQuestions,
            decoration: const InputDecoration(labelText: 'Questions'),
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 5, child: Text('5 questions')),
              DropdownMenuItem<int>(value: 10, child: Text('10 questions')),
              DropdownMenuItem<int>(value: 20, child: Text('20 questions')),
              DropdownMenuItem<int>(value: 30, child: Text('30 questions')),
            ],
            onChanged: (int? value) {
              if (value != null) {
                setState(() {
                  _numberOfQuestions = value;
                });
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _difficulty,
            decoration: const InputDecoration(labelText: 'Difficulty'),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: 'Easy', child: Text('Easy')),
              DropdownMenuItem<String>(value: 'Medium', child: Text('Medium')),
              DropdownMenuItem<String>(value: 'Hard', child: Text('Hard')),
            ],
            onChanged: (String? value) {
              if (value != null) {
                setState(() {
                  _difficulty = value;
                });
              }
            },
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop(
              _GenerationSettings(
                numberOfQuestions: _numberOfQuestions,
                difficulty: _difficulty,
              ),
            );
          },
          child: const Text('Generate'),
        ),
      ],
    );
  }
}
