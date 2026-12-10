import '../core/json_utils.dart';

class QuizOption {
  const QuizOption({required this.letter, required this.text});

  final String letter;
  final String text;
}

class ExamQuestion {
  const ExamQuestion({
    required this.id,
    required this.questionText,
    required this.options,
    required this.correctOption,
    required this.explanation,
    this.points = 1,
    this.orderNumber = 1,
  });

  final String id;
  final String questionText;
  final List<QuizOption> options;
  final String correctOption;
  final String explanation;
  final int points;
  final int orderNumber;

  bool get hasCorrectOption {
    if (correctOption.trim().isEmpty) {
      return false;
    } else {
      return true;
    }
  }

  String optionText(String letter) {
    for (final QuizOption option in options) {
      if (option.letter == letter) {
        return option.text;
      }
    }
    return '';
  }

  bool isCorrect(String selectedLetter) {
    final String normalizedSelected = selectedLetter.toUpperCase().trim();
    final String normalizedCorrect = correctOption.toUpperCase().trim();
    if (normalizedSelected.isEmpty) {
      return false;
    }
    if (normalizedCorrect.isEmpty) {
      return false;
    }
    if (normalizedSelected == normalizedCorrect) {
      return true;
    } else {
      return false;
    }
  }

  factory ExamQuestion.fromJson(Map<String, dynamic> json) {
    String questionText = JsonUtils.readString(json['question_text']);
    if (questionText.trim().isEmpty) {
      questionText = JsonUtils.readString(json['question']);
    }
    if (questionText.trim().isEmpty) {
      questionText = JsonUtils.readString(json['text']);
    }

    String rawCorrect = JsonUtils.readString(json['correct_option']);
    if (rawCorrect.trim().isEmpty) {
      rawCorrect = JsonUtils.readString(json['correct_answer']);
    }
    if (rawCorrect.trim().isEmpty) {
      rawCorrect = JsonUtils.readString(json['answer']);
    }
    if (rawCorrect.trim().isEmpty) {
      rawCorrect = JsonUtils.readString(json['correct']);
    }

    String explanation = JsonUtils.readString(json['explanation']);
    if (explanation.trim().isEmpty) {
      explanation = JsonUtils.readString(json['ai_explanation']);
    }

    final List<QuizOption> parsedOptions = <QuizOption>[];
    final dynamic rawOptions = json['options'];
    if (rawOptions is List) {
      const List<String> letters = <String>['A', 'B', 'C', 'D'];
      int index = 0;
      for (final dynamic item in rawOptions) {
        if (index >= letters.length) {
          break;
        }
        String letter = letters[index];
        String text = '';
        if (item is String) {
          text = item;
        }
        if (item is Map) {
          final Map<String, dynamic> optionMap = JsonUtils.readMap(item);
          final String optionLetter = JsonUtils.readString(optionMap['letter']);
          if (optionLetter.trim().isNotEmpty) {
            letter = optionLetter.toUpperCase();
          }
          text = JsonUtils.readString(optionMap['text']);
          if (text.trim().isEmpty) {
            text = JsonUtils.readString(optionMap['value']);
          }
        }
        if (text.trim().isNotEmpty) {
          parsedOptions.add(QuizOption(letter: letter, text: text));
        }
        index = index + 1;
      }
    }

    if (parsedOptions.isEmpty) {
      final String optionA = JsonUtils.readString(json['option_a']);
      final String optionB = JsonUtils.readString(json['option_b']);
      final String optionC = JsonUtils.readString(json['option_c']);
      final String optionD = JsonUtils.readString(json['option_d']);
      if (optionA.isNotEmpty) {
        parsedOptions.add(QuizOption(letter: 'A', text: optionA));
      }
      if (optionB.isNotEmpty) {
        parsedOptions.add(QuizOption(letter: 'B', text: optionB));
      }
      if (optionC.isNotEmpty) {
        parsedOptions.add(QuizOption(letter: 'C', text: optionC));
      }
      if (optionD.isNotEmpty) {
        parsedOptions.add(QuizOption(letter: 'D', text: optionD));
      }
    }

    String questionId = JsonUtils.readString(json['id']);
    int orderNumber = JsonUtils.readInt(json['order_number']);
    if (orderNumber <= 0) {
      orderNumber = 1;
    }
    if (questionId.isEmpty) {
      questionId = 'question-$orderNumber';
    }

    int points = JsonUtils.readInt(json['points']);
    if (points <= 0) {
      points = 1;
    }

    return ExamQuestion(
      id: questionId,
      questionText: questionText,
      options: parsedOptions,
      correctOption: _normalizeOptionLetter(rawCorrect),
      explanation: explanation,
      points: points,
      orderNumber: orderNumber,
    );
  }

  static String _normalizeOptionLetter(String rawValue) {
    final String cleaned = rawValue.trim().toLowerCase();
    if (cleaned == 'a') {
      return 'A';
    }
    if (cleaned == 'b') {
      return 'B';
    }
    if (cleaned == 'c') {
      return 'C';
    }
    if (cleaned == 'd') {
      return 'D';
    }
    if (cleaned == 'option_a' || cleaned == 'option a') {
      return 'A';
    }
    if (cleaned == 'option_b' || cleaned == 'option b') {
      return 'B';
    }
    if (cleaned == 'option_c' || cleaned == 'option c') {
      return 'C';
    }
    if (cleaned == 'option_d' || cleaned == 'option d') {
      return 'D';
    }
    return rawValue.trim().toUpperCase();
  }
}

class GeneratedExam {
  const GeneratedExam({
    required this.examId,
    required this.courseId,
    required this.lectureId,
    required this.title,
    required this.difficulty,
    required this.questions,
    this.status = 'draft',
  });

  final String examId;
  final String courseId;
  final String lectureId;
  final String title;
  final String difficulty;
  final List<ExamQuestion> questions;
  final String status;

  factory GeneratedExam.fromJson(Map<String, dynamic> json) {
    final List<ExamQuestion> parsedQuestions = <ExamQuestion>[];
    final dynamic rawQuestions = json['questions'];
    if (rawQuestions is List) {
      for (final dynamic item in rawQuestions) {
        if (item is Map) {
          parsedQuestions.add(ExamQuestion.fromJson(JsonUtils.readMap(item)));
        }
      }
    }

    String examId = JsonUtils.readString(json['exam_id']);
    if (examId.isEmpty) {
      examId = JsonUtils.readString(json['id']);
    }
    String courseId = JsonUtils.readString(json['course_id']);
    String lectureId = JsonUtils.readString(json['lecture_id']);
    String title = JsonUtils.readString(json['title']);
    if (title.isEmpty) {
      title = 'AI Practice Exam';
    }
    String difficulty = JsonUtils.readString(json['difficulty']);
    if (difficulty.isEmpty) {
      difficulty = 'Medium';
    }
    String status = JsonUtils.readString(json['status']);
    if (status.isEmpty) {
      status = 'draft';
    }

    return GeneratedExam(
      examId: examId,
      courseId: courseId,
      lectureId: lectureId,
      title: title,
      difficulty: difficulty,
      questions: parsedQuestions,
      status: status,
    );
  }
}
