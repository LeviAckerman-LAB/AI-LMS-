import '../core/json_utils.dart';
import 'exam_question.dart';

class ExamSummary {
  const ExamSummary({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.status,
    required this.durationMinutes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final String status;
  final int durationMinutes;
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

  bool get isOpenForStudents {
    return isPublished;
  }

  String get statusLabel {
    if (isDraft) {
      return 'Draft';
    }
    if (isPublished) {
      return 'Published';
    }
    if (isClosed) {
      return 'Closed';
    }
    return status;
  }

  factory ExamSummary.fromJson(Map<String, dynamic> json) {
    int duration = JsonUtils.readInt(json['duration_minutes']);
    if (duration <= 0) {
      duration = 60;
    }
    return ExamSummary(
      id: JsonUtils.readString(json['id']),
      courseId: JsonUtils.readString(json['course_id']),
      title: JsonUtils.readString(json['title']),
      description: JsonUtils.readString(json['description']),
      status: JsonUtils.readString(json['status']),
      durationMinutes: duration,
      createdAt: JsonUtils.readNullableString(json['created_at']),
      updatedAt: JsonUtils.readNullableString(json['updated_at']),
    );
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
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final int durationMinutes;
  final String? startedAt;
  final List<ExamQuestion> questions;
  final List<SavedExamAnswer> savedAnswers;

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

    return ExamAttemptStart(
      attemptId: JsonUtils.readString(json['attempt_id']),
      examId: JsonUtils.readString(json['exam_id']),
      examTitle: JsonUtils.readString(json['exam_title']),
      courseId: JsonUtils.readString(json['course_id']),
      durationMinutes: duration,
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
    this.score,
    this.totalPoints,
    this.startedAt,
    this.submittedAt,
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final String courseTitle;
  final String status;
  final int? score;
  final int? totalPoints;
  final String? startedAt;
  final String? submittedAt;
  final List<AttemptReviewAnswer> answers;

  int get percentage {
    if (totalPoints == null || totalPoints == 0 || score == null) {
      return 0;
    }
    return ((score! / totalPoints!) * 100).round();
  }

  bool get isGraded {
    return status == 'graded' || status == 'submitted';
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
      score: _readNullableInt(json['score']),
      totalPoints: _readNullableInt(json['total_points']),
      startedAt: JsonUtils.readNullableString(json['started_at']),
      submittedAt: JsonUtils.readNullableString(json['submitted_at']),
      answers: answers,
    );
  }

  static int? _readNullableInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return null;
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
    this.totalPoints,
    this.submittedAt,
  });

  final String attemptId;
  final String examId;
  final String examTitle;
  final String courseId;
  final String courseTitle;
  final String status;
  final int? score;
  final int? totalPoints;
  final String? submittedAt;

  String get scoreLabel {
    if (score == null || totalPoints == null) {
      return status == 'in_progress' ? 'In progress' : 'Not scored';
    }
    return '$score / $totalPoints';
  }

  factory MyExamResult.fromJson(Map<String, dynamic> json) {
    return MyExamResult(
      attemptId: JsonUtils.readString(json['attempt_id']),
      examId: JsonUtils.readString(json['exam_id']),
      examTitle: JsonUtils.readString(json['exam_title']),
      courseId: JsonUtils.readString(json['course_id']),
      courseTitle: JsonUtils.readString(json['course_title']),
      status: JsonUtils.readString(json['status']),
      score: AttemptResult._readNullableInt(json['score']),
      totalPoints: AttemptResult._readNullableInt(json['total_points']),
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
    this.totalPoints,
    this.submittedAt,
  });

  final String attemptId;
  final String studentId;
  final String fullName;
  final String? email;
  final String status;
  final int? score;
  final int? totalPoints;
  final String? submittedAt;

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    if (email != null && email!.trim().isNotEmpty) {
      return email!.trim();
    }
    return 'Student';
  }

  String get scoreLabel {
    if (score == null || totalPoints == null) {
      return status;
    }
    return '$score / $totalPoints';
  }

  factory TeacherExamResult.fromJson(Map<String, dynamic> json) {
    return TeacherExamResult(
      attemptId: JsonUtils.readString(json['attempt_id']),
      studentId: JsonUtils.readString(json['student_id']),
      fullName: JsonUtils.readString(json['full_name']),
      email: JsonUtils.readNullableString(json['email']),
      status: JsonUtils.readString(json['status']),
      score: AttemptResult._readNullableInt(json['score']),
      totalPoints: AttemptResult._readNullableInt(json['total_points']),
      submittedAt: JsonUtils.readNullableString(json['submitted_at']),
    );
  }
}
