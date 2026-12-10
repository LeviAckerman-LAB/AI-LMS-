import 'exam_question.dart';

class QuizAnswer {
  const QuizAnswer({required this.question, required this.selectedOption});

  final ExamQuestion question;
  final String selectedOption;

  bool get isCorrect {
    return question.isCorrect(selectedOption);
  }

  String get selectedOptionText {
    return question.optionText(selectedOption);
  }

  String get correctOptionText {
    return question.optionText(question.correctOption);
  }
}

class QuizResult {
  QuizResult({
    required this.examTitle,
    required this.courseTitle,
    required this.courseId,
    required this.answers,
  });

  final String examTitle;
  final String courseTitle;
  final String courseId;
  final List<QuizAnswer> answers;

  int get totalQuestions {
    return answers.length;
  }

  int get correctCount {
    int count = 0;
    for (final QuizAnswer answer in answers) {
      if (answer.isCorrect) {
        count = count + 1;
      }
    }
    return count;
  }

  int get incorrectCount {
    return totalQuestions - correctCount;
  }

  int get percentage {
    if (totalQuestions == 0) {
      return 0;
    }
    final double raw = correctCount / totalQuestions;
    return (raw * 100).round();
  }

  bool get isPerfect {
    if (totalQuestions == 0) {
      return false;
    }
    return correctCount == totalQuestions;
  }

  List<QuizAnswer> get missedAnswers {
    final List<QuizAnswer> missed = <QuizAnswer>[];
    for (final QuizAnswer answer in answers) {
      if (!answer.isCorrect) {
        missed.add(answer);
      }
    }
    return missed;
  }

  String get performanceTitle {
    if (percentage >= 90) {
      return 'Outstanding work';
    }
    if (percentage >= 75) {
      return 'Great job';
    }
    if (percentage >= 50) {
      return 'Keep going';
    }
    return 'Room to grow';
  }

  String get performanceMessage {
    if (isPerfect) {
      return 'A perfect score. You have mastered this module.';
    }
    if (percentage >= 75) {
      return 'You have a strong grasp of this module. Review the missed concepts to stay sharp.';
    }
    if (percentage >= 50) {
      return 'Solid effort. Revisit the AI explanations below and try the module again.';
    }
    return 'Review each explanation carefully, then return to the lecture and try again.';
  }
}
