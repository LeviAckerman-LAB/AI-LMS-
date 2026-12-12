import '../core/json_utils.dart';
import 'exam_question.dart';

class ExamSummary {
  const ExamSummary({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.status,
    this.computedStatus,
    required this.durationMinutes,
    this.assessmentType = 'exam',
    this.creationMode = 'ai',
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentType,
    this.timeLimitMinutes = 30,
    this.availableFrom,
    this.dueAt,
    this.instructions,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final String status;
  final String? computedStatus;
  final int durationMinutes;
  final String assessmentType;
  final String creationMode;
  final String? attachmentUrl;
  final String? attachmentName;
  final String? attachmentType;
  final int timeLimitMinutes;
  final String? availableFrom;
  final String? dueAt;
  final String? instructions;
  final String? createdAt;
  final String? updatedAt;

  bool get isDraft {
    return status == 'draft';
  }

  bool get isPublished {
    return status == 'published';
  }

  bool get isClosed {
    return status == 'closed';
  }

  String get effectiveStatus {
    final String computed = (computedStatus ?? '').trim().toLowerCase();
    if (computed.isNotEmpty) {
      return computed;
    }
    if (isDraft) {
      return 'draft';
    }
    if (isClosed) {
      return 'closed';
    }
    return 'open';
  }

  bool get isScheduled {
    return effectiveStatus == 'scheduled';
  }

  bool get isOpenNow {
    return effectiveStatus == 'open';
  }

  bool get isHardClosed {
    return effectiveStatus == 'closed';
  }

  bool get isOpenForStudents {
    return isOpenNow;
  }

  bool get isManualUpload {
    return creationMode == 'manual_upload';
  }

  bool get isTimed {
    return timeLimitMinutes > 0;
  }

  bool get hasAttachment {
    return attachmentUrl != null && attachmentUrl!.trim().isNotEmpty;
  }

  String get assessmentTypeLabel {
    if (assessmentType == 'quiz') {
      return 'Quiz';
    }
    if (assessmentType == 'activity') {
      return 'Activity';
    }
    return 'Exam';
  }

  String get creationModeLabel {
    if (isManualUpload) {
      return 'Manual upload';
    }
    return 'AI generated';
  }

  String get timeLimitLabel {
    if (timeLimitMinutes <= 0) {
      return 'No timer';
    }
    if (timeLimitMinutes == 1) {
      return '1 min';
    }
    return '$timeLimitMinutes min';
  }

  String get opensLabel {
    return _formatTimestamp(availableFrom, fallback: 'Immediately');
  }

  String get dueDateLabel {
    return _formatTimestamp(dueAt, fallback: 'No deadline');
  }

  String get statusLabel {
    final String effective = effectiveStatus;
    if (effective == 'draft') {
      return 'Draft';
    }
    if (effective == 'scheduled') {
      return 'Scheduled';
    }
    if (effective == 'closed') {
      return 'Closed';
    }
    if (effective == 'open') {
      return 'Open';
    }
    return status;
  }

  static String _formatTimestamp(String? value, {required String fallback}) {
    if (value == null || value.trim().isEmpty) {
      return fallback;
    }
    final DateTime? parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) {
      return fallback;
    }
    final String month = _monthName(parsed.month);
    final String hour = parsed.hour.toString().padLeft(2, '0');
    final String minute = parsed.minute.toString().padLeft(2, '0');
    return '$month ${parsed.day}, ${parsed.year} at $hour:$minute';
  }

  factory ExamSummary.fromJson(Map<String, dynamic> json) {
    int duration = JsonUtils.readInt(json['duration_minutes']);
    if (duration <= 0) {
      duration = 60;
    }

    int timeLimit = JsonUtils.readInt(
      json['time_limit_minutes'],
      fallback: duration,
    );

    String assessmentType = JsonUtils.readString(
      json['assessment_type'],
      fallback: 'exam',
    );
    if (assessmentType.trim().isEmpty) {
      assessmentType = 'exam';
    }

    String creationMode = JsonUtils.readString(
      json['creation_mode'],
      fallback: 'ai',
    );
    if (creationMode.trim().isEmpty) {
      creationMode = 'ai';
    }

    return ExamSummary(
      id: JsonUtils.readString(json['id']),
      courseId: JsonUtils.readString(json['course_id']),
      title: JsonUtils.readString(json['title']),
      description: JsonUtils.readString(json['description']),
      status: JsonUtils.readString(json['status']),
      computedStatus: JsonUtils.readNullableString(json['computed_status']),
      durationMinutes: duration,
      assessmentType: assessmentType,
      creationMode: creationMode,
      attachmentUrl: JsonUtils.readNullableString(json['attachment_url']),
      attachmentName: JsonUtils.readNullableString(json['attachment_name']),
      attachmentType: JsonUtils.readNullableString(json['attachment_type']),
      timeLimitMinutes: timeLimit,
      availableFrom: JsonUtils.readNullableString(json['available_from']),
      dueAt: JsonUtils.readNullableString(json['due_at']),
      instructions: JsonUtils.readNullableString(json['instructions']),
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
    );
  }

  static String _monthName(int month) {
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
}

class SavedExamAnswer {
  const SavedExamAnswer({
    required this.questionId,
    required this.selectedOption,
  });

  final String questionId;
  final String selectedOption;

  factory SavedExamAnswer.fromJson(Map<String, dynamic> json) {
    return SavedExamAnswer(
      questionId: JsonUtils.readString(json['question_id']),
      selectedOption: JsonUtils.readString(json['selected_option']),
    );
  }
}

class ExamAttemptStart {
  const ExamAttemptStart({
    required this.attemptId,
    required this.examId,
    required this.examTitle,
    required this.courseId,
    required this.durationMinutes,
    required this.questions,
    required this.savedAnswers,
    this.startedAt,
    this.timeLimitMinutes = 30,
    this.assessmentType = 'exam',
    this.creationMode = 'ai',
    this.instructions,
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentType,
    this.expiresAt,
    this.remainingSeconds,
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final int durationMinutes;
  final int timeLimitMinutes;
  final String assessmentType;
  final String creationMode;
  final String? instructions;
  final String? attachmentUrl;
  final String? attachmentName;
  final String? attachmentType;
  final String? expiresAt;
  final int? remainingSeconds;
  final String? startedAt;
  final List<ExamQuestion> questions;
  final List<SavedExamAnswer> savedAnswers;

  bool get isTimed {
    return timeLimitMinutes > 0;
  }

  bool get hasDeadline {
    if (remainingSeconds != null) {
      return true;
    }
    if (expiresAt != null && expiresAt!.trim().isNotEmpty) {
      return true;
    }
    return false;
  }

  bool get isManualUpload {
    return creationMode == 'manual_upload';
  }

  bool get hasAttachment {
    return attachmentUrl != null && attachmentUrl!.trim().isNotEmpty;
  }

  factory ExamAttemptStart.fromJson(Map<String, dynamic> json) {
    final List<ExamQuestion> questions = <ExamQuestion>[];
    final dynamic rawQuestions = json['questions'];
    if (rawQuestions is List) {
      for (final dynamic item in rawQuestions) {
        if (item is Map) {
          questions.add(ExamQuestion.fromJson(JsonUtils.readMap(item)));
        }
      }
    }

    final List<SavedExamAnswer> savedAnswers = <SavedExamAnswer>[];
    final dynamic rawAnswers = json['saved_answers'];
    if (rawAnswers is List) {
      for (final dynamic item in rawAnswers) {
        if (item is Map) {
          savedAnswers.add(
            SavedExamAnswer.fromJson(JsonUtils.readMap(item)),
          );
        }
      }
    }

    int duration = JsonUtils.readInt(json['duration_minutes']);
    if (duration <= 0) {
      duration = 60;
    }

    int timeLimit = JsonUtils.readInt(
      json['time_limit_minutes'],
      fallback: duration,
    );

    int? remainingSeconds;
    final dynamic rawRemaining = json['remaining_seconds'];
    if (rawRemaining is num) {
      remainingSeconds = rawRemaining.toInt();
    }

    return ExamAttemptStart(
      attemptId: JsonUtils.readString(json['attempt_id']),
      examId: JsonUtils.readString(json['exam_id']),
      examTitle: JsonUtils.readString(json['exam_title']),
      courseId: JsonUtils.readString(json['course_id']),
      durationMinutes: duration,
      timeLimitMinutes: timeLimit,
      assessmentType: JsonUtils.readString(
        json['assessment_type'],
        fallback: 'exam',
      ),
      creationMode: JsonUtils.readString(
        json['creation_mode'],
        fallback: 'ai',
      ),
      instructions: JsonUtils.readNullableString(json['instructions']),
      attachmentUrl: JsonUtils.readNullableString(json['attachment_url']),
      attachmentName: JsonUtils.readNullableString(json['attachment_name']),
      attachmentType: JsonUtils.readNullableString(json['attachment_type']),
      expiresAt: JsonUtils.readNullableString(json['expires_at']),
      remainingSeconds: remainingSeconds,
      startedAt: JsonUtils.readNullableString(json['started_at']),
      questions: questions,
      savedAnswers: savedAnswers,
    );
  }
}

class AttemptReviewAnswer {
  const AttemptReviewAnswer({
    required this.questionId,
    required this.questionText,
    required this.options,
    required this.correctOption,
    required this.explanation,
    required this.points,
    required this.orderNumber,
    this.selectedOption = '',
    this.isCorrect = false,
  });

  final String questionId;
  final String questionText;
  final List<QuizOption> options;
  final String? selectedOption;
  final String correctOption;
  final bool? isCorrect;
  final String explanation;
  final int points;
  final int orderNumber;

  String optionText(String letter) {
    for (final QuizOption option in options) {
      if (option.letter == letter) {
        return option.text;
      }
    }
    return '';
  }

  factory AttemptReviewAnswer.fromJson(Map<String, dynamic> json) {
    final List<QuizOption> options = <QuizOption>[
      QuizOption(letter: 'A', text: JsonUtils.readString(json['option_a'])),
      QuizOption(letter: 'B', text: JsonUtils.readString(json['option_b'])),
      QuizOption(letter: 'C', text: JsonUtils.readString(json['option_c'])),
      QuizOption(letter: 'D', text: JsonUtils.readString(json['option_d'])),
    ];

    bool? correct;
    final dynamic rawCorrect = json['is_correct'];
    if (rawCorrect is bool) {
      correct = rawCorrect;
    }

    return AttemptReviewAnswer(
      questionId: JsonUtils.readString(json['question_id']),
      questionText: JsonUtils.readString(json['question_text']),
      options: options,
      selectedOption: JsonUtils.readNullableString(json['selected_option']),
      correctOption: JsonUtils.readString(json['correct_option']),
      isCorrect: correct,
      explanation: JsonUtils.readString(json['explanation']),
      points: JsonUtils.readInt(json['points']),
      orderNumber: JsonUtils.readInt(json['order_number']),
    );
  }
}

class AttemptResult {
  const AttemptResult({
    required this.attemptId,
    required this.examId,
    required this.examTitle,
    required this.courseId,
    required this.courseTitle,
    required this.status,
    required this.answers,
    this.assessmentType = 'exam',
    this.score,
    this.maxScore,
    this.totalPoints,
    this.teacherFeedback,
    this.gradedAt,
    this.hasSubmissionFile = false,
    this.startedAt,
    this.submittedAt,
    this.submissionFileUrl,
    this.submissionFileName,
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final String courseTitle;
  final String status;
  final String assessmentType;
  final double? score;
  final double? maxScore;
  final double? totalPoints;
  final String? teacherFeedback;
  final String? gradedAt;
  final bool hasSubmissionFile;
  final String? startedAt;
  final String? submittedAt;
  final String? submissionFileUrl;
  final String? submissionFileName;
  final List<AttemptReviewAnswer> answers;

  double? get maximumScore {
    if (maxScore != null) {
      return maxScore;
    }
    return totalPoints;
  }

  int get percentage {
    final double? maximum = maximumScore;
    if (score == null || maximum == null || maximum <= 0) {
      return 0;
    }
    return ((score! / maximum) * 100).round();
  }

  bool get isPendingGrade {
    return status.toLowerCase() == 'submitted' && score == null;
  }

  bool get isGraded {
    return status == 'graded' || status == 'submitted';
  }

  String get scoreLabel {
    if (isPendingGrade) {
      return 'Pending grade';
    }
    final double? maximum = maximumScore;
    if (score == null || maximum == null) {
      return 'Not graded';
    }
    return '${formatScore(score)}/${formatScore(maximum)} ($percentage%)';
  }

  static String formatScore(double? value) {
    if (value == null) {
      return '0';
    }
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  static double? readNullableDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value.trim());
    }
    return null;
  }

  static int? readNullableInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }

  factory AttemptResult.fromJson(Map<String, dynamic> json) {
    final List<AttemptReviewAnswer> answers = <AttemptReviewAnswer>[];
    final dynamic rawAnswers = json['answers'];
    if (rawAnswers is List) {
      for (final dynamic item in rawAnswers) {
        if (item is Map) {
          answers.add(
            AttemptReviewAnswer.fromJson(JsonUtils.readMap(item)),
          );
        }
      }
    }

    return AttemptResult(
      attemptId: JsonUtils.readString(json['attempt_id']),
      examId: JsonUtils.readString(json['exam_id']),
      examTitle: JsonUtils.readString(json['exam_title']),
      courseId: JsonUtils.readString(json['course_id']),
      courseTitle: JsonUtils.readString(json['course_title']),
      status: JsonUtils.readString(json['status']),
      assessmentType: JsonUtils.readString(
        json['assessment_type'],
        fallback: 'exam',
      ),
      score: readNullableDouble(json['score']),
      maxScore: readNullableDouble(json['max_score']),
      totalPoints: readNullableDouble(json['total_points']),
      teacherFeedback: JsonUtils.readNullableString(json['teacher_feedback']),
      gradedAt: JsonUtils.readNullableString(json['graded_at']),
      hasSubmissionFile: _readHasSubmissionFile(json),
      startedAt: JsonUtils.readNullableString(json['started_at']),
      submittedAt: JsonUtils.readNullableString(json['submitted_at']),
      submissionFileUrl: JsonUtils.readNullableString(
        json['submission_file_url'],
      ),
      submissionFileName: JsonUtils.readNullableString(
        json['submission_file_name'],
      ),
      answers: answers,
    );
  }

  static bool _readHasSubmissionFile(Map<String, dynamic> json) {
    final dynamic rawFlag = json['has_submission_file'];
    if (rawFlag is bool) {
      return rawFlag;
    }
    final String fileName = JsonUtils.readString(json['submission_file_name']);
    final String fileUrl = JsonUtils.readString(json['submission_file_url']);
    return fileName.trim().isNotEmpty || fileUrl.trim().isNotEmpty;
  }
}

class MyExamResult {
  const MyExamResult({
    required this.attemptId,
    required this.examId,
    required this.examTitle,
    required this.courseId,
    required this.courseTitle,
    required this.status,
    this.score,
    this.maxScore,
    this.totalPoints,
    this.teacherFeedback,
    this.gradedAt,
    this.hasSubmissionFile = false,
    this.submittedAt,
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final String courseTitle;
  final String status;
  final double? score;
  final double? maxScore;
  final int? totalPoints;
  final String? teacherFeedback;
  final String? gradedAt;
  final bool hasSubmissionFile;
  final String? submittedAt;

  double? get maximumScore {
    if (maxScore != null) {
      return maxScore;
    }
    if (totalPoints != null) {
      return totalPoints!.toDouble();
    }
    return null;
  }

  int get percentage {
    final double? maximum = maximumScore;
    if (score == null || maximum == null || maximum <= 0) {
      return 0;
    }
    return ((score! / maximum) * 100).round();
  }

  bool get isPendingGrade {
    return status.toLowerCase() == 'submitted' && score == null;
  }

  String get scoreLabel {
    if (isPendingGrade) {
      return 'Pending grade';
    }
    final double? maximum = maximumScore;
    if (score == null || maximum == null) {
      return status == 'in_progress' ? 'In progress' : 'Not scored';
    }
    return '${AttemptResult.formatScore(score)}/'
        '${AttemptResult.formatScore(maximum)} ($percentage%)';
  }

  factory MyExamResult.fromJson(Map<String, dynamic> json) {
    return MyExamResult(
      attemptId: JsonUtils.readString(json['attempt_id']),
      examId: JsonUtils.readString(json['exam_id']),
      examTitle: JsonUtils.readString(json['exam_title']),
      courseId: JsonUtils.readString(json['course_id']),
      courseTitle: JsonUtils.readString(json['course_title']),
      status: JsonUtils.readString(json['status']),
      score: AttemptResult.readNullableDouble(json['score']),
      maxScore: AttemptResult.readNullableDouble(json['max_score']),
      totalPoints: AttemptResult.readNullableInt(json['total_points']),
      teacherFeedback: JsonUtils.readNullableString(json['teacher_feedback']),
      gradedAt: JsonUtils.readNullableString(json['graded_at']),
      hasSubmissionFile: AttemptResult._readHasSubmissionFile(json),
      submittedAt: JsonUtils.readNullableString(json['submitted_at']),
    );
  }
}

class TeacherExamResult {
  const TeacherExamResult({
    required this.attemptId,
    required this.studentId,
    required this.fullName,
    required this.status,
    this.email,
    this.score,
    this.maxScore,
    this.totalPoints,
    this.teacherFeedback,
    this.gradedAt,
    this.hasSubmissionFile = false,
    this.submittedAt,
    this.submissionFileUrl,
    this.submissionFileName,
  });

  final String attemptId;
  final String studentId;
  final String fullName;
  final String? email;
  final String status;
  final double? score;
  final double? maxScore;
  final int? totalPoints;
  final String? teacherFeedback;
  final String? gradedAt;
  final bool hasSubmissionFile;
  final String? submittedAt;
  final String? submissionFileUrl;
  final String? submissionFileName;

  double? get maximumScore {
    if (maxScore != null) {
      return maxScore;
    }
    if (totalPoints != null) {
      return totalPoints!.toDouble();
    }
    return null;
  }

  int get percentage {
    final double? maximum = maximumScore;
    if (score == null || maximum == null || maximum <= 0) {
      return 0;
    }
    return ((score! / maximum) * 100).round();
  }

  bool get isPendingGrade {
    return status.toLowerCase() == 'submitted' && score == null;
  }

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    if (email != null && email!.trim().isNotEmpty) {
      return email!.trim();
    }
    return 'Student';
  }

  String get statusLabel {
    if (isPendingGrade) {
      return 'Pending Grade';
    }
    final double? maximum = maximumScore;
    if (status == 'graded' && score != null && maximum != null) {
      return 'Graded · ${AttemptResult.formatScore(score)}/'
          '${AttemptResult.formatScore(maximum)}';
    }
    if (status == 'auto_closed') {
      return 'Closed';
    }
    if (status == 'in_progress') {
      return 'In progress';
    }
    if (status == 'submitted') {
      return 'Submitted';
    }
    if (status == 'graded') {
      return 'Graded';
    }
    return status;
  }

  String get scoreLabel {
    if (isPendingGrade) {
      return 'Pending grade';
    }
    final double? maximum = maximumScore;
    if (score == null || maximum == null) {
      return status;
    }
    return '${AttemptResult.formatScore(score)}/'
        '${AttemptResult.formatScore(maximum)} ($percentage%)';
  }

  factory TeacherExamResult.fromJson(Map<String, dynamic> json) {
    return TeacherExamResult(
      attemptId: JsonUtils.readString(json['attempt_id']),
      studentId: JsonUtils.readString(json['student_id']),
      fullName: JsonUtils.readString(json['full_name']),
      email: JsonUtils.readNullableString(json['email']),
      status: JsonUtils.readString(json['status']),
      score: AttemptResult.readNullableDouble(json['score']),
      maxScore: AttemptResult.readNullableDouble(json['max_score']),
      totalPoints: AttemptResult.readNullableInt(json['total_points']),
      teacherFeedback: JsonUtils.readNullableString(json['teacher_feedback']),
      gradedAt: JsonUtils.readNullableString(json['graded_at']),
      hasSubmissionFile: AttemptResult._readHasSubmissionFile(json),
      submittedAt: JsonUtils.readNullableString(json['submitted_at']),
      submissionFileUrl: JsonUtils.readNullableString(
        json['submission_file_url'],
      ),
      submissionFileName: JsonUtils.readNullableString(
        json['submission_file_name'],
      ),
    );
  }
}
