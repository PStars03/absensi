import 'package:edupresence/utils/quiz_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('evaluateQuizAnswers', () {
    test('auto-grades pure multiple choice quiz into 0..100 score', () {
      final questions = [
        {
          'id': 'q1',
          'question_type': 'multiple_choice',
          'correct_answer': 'Jakarta',
          'points': 10,
        },
        {
          'id': 'q2',
          'question_type': 'multiple_choice',
          'correct_answer': '42',
          'points': 30,
        },
      ];

      final result = evaluateQuizAnswers(
        questions: questions,
        studentAnswers: {
          'q1': ' jakarta ',
          'q2': '40',
        },
      );

      expect(result.hasManualQuestions, isFalse);
      expect(result.earnedAutoPoints, 10);
      expect(result.totalPoints, 40);
      expect(result.finalAutoScore, 25);
      expect(result.evaluatedAnswers[0]['is_correct'], isTrue);
      expect(result.evaluatedAnswers[0]['points_awarded'], 10);
      expect(result.evaluatedAnswers[1]['is_correct'], isFalse);
      expect(result.evaluatedAnswers[1]['points_awarded'], 0);
    });

    test('defers final score when quiz contains essay questions', () {
      final questions = [
        {
          'id': 'q1',
          'question_type': 'multiple_choice',
          'correct_answer': 'B',
          'points': 10,
        },
        {
          'id': 'q2',
          'question_type': 'essay',
          'points': 20,
        },
      ];

      final result = evaluateQuizAnswers(
        questions: questions,
        studentAnswers: {
          'q1': 'B',
          'q2': 'Penjelasan siswa',
        },
      );

      expect(result.hasManualQuestions, isTrue);
      expect(result.finalAutoScore, isNull);
      expect(result.earnedAutoPoints, 10);
      expect(result.totalPoints, 30);
      expect(result.evaluatedAnswers[0]['is_correct'], isTrue);
      expect(result.evaluatedAnswers[1]['is_correct'], isNull);
      expect(result.evaluatedAnswers[1]['points_awarded'], isNull);
    });

    test('handles unanswered questions safely on auto-submit', () {
      final questions = [
        {
          'id': 'q1',
          'question_type': 'multiple_choice',
          'correct_answer': 'A',
          'points': 10,
        },
      ];

      final result = evaluateQuizAnswers(
        questions: questions,
        studentAnswers: {},
      );

      expect(result.finalAutoScore, 0);
      expect(result.evaluatedAnswers[0]['answer_text'], '');
      expect(result.evaluatedAnswers[0]['is_correct'], isFalse);
    });
  });

  group('formatExamCountdown', () {
    test('formats seconds into MM:SS and HH:MM:SS', () {
      expect(formatExamCountdown(-5), '00:00');
      expect(formatExamCountdown(0), '00:00');
      expect(formatExamCountdown(65), '01:05');
      expect(formatExamCountdown(3661), '01:01:01');
    });
  });
}
