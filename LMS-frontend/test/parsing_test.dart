import 'package:flutter_test/flutter_test.dart';

import 'package:ai_lms/models/exam_question.dart';

void main() {
  test('GeneratedExam parses the FastAPI exam draft response', () {
    final Map<String, dynamic> payload = <String, dynamic>{
      'exam_id': 'exam-123',
      'course_id': 'course-456',
      'lecture_id': 'lecture-789',
      'title': 'Neural Networks - AI Practice',
      'status': 'draft',
      'difficulty': 'medium',
      'number_of_questions': 1,
      'questions': <dynamic>[
        <String, dynamic>{
          'id': 'question-1',
          'question_text': 'Which layer learns feature hierarchies?',
          'option_a': 'The input layer',
          'option_b': 'Hidden layers',
          'option_c': 'The output layer',
          'option_d': 'The loss function',
          'correct_option': 'B',
          'explanation':
              'Hidden layers compose simpler features into richer ones.',
          'points': 2,
          'order_number': 1,
        },
      ],
    };

    final GeneratedExam exam = GeneratedExam.fromJson(payload);

    expect(exam.examId, 'exam-123');
    expect(exam.courseId, 'course-456');
    expect(exam.lectureId, 'lecture-789');
    expect(exam.difficulty, 'medium');
    expect(exam.questions.length, 1);

    final ExamQuestion question = exam.questions.first;
    expect(question.questionText, 'Which layer learns feature hierarchies?');
    expect(question.options.length, 4);
    expect(question.options[1].letter, 'B');
    expect(question.options[1].text, 'Hidden layers');
    expect(question.correctOption, 'B');
    expect(question.points, 2);
    expect(question.isCorrect('B'), isTrue);
    expect(question.isCorrect('A'), isFalse);
    expect(
      question.explanation,
      'Hidden layers compose simpler features into richer ones.',
    );
  });
}
