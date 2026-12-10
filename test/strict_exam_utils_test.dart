import 'package:edupresence/utils/strict_exam_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('evaluateStrictExamAnswers', () {
    test('grades multiple_choice, multiple_select, and true_false accurately', () {
      final questions = [
        {
          'id': 'q1',
          'question_type': 'multiple_choice',
          'correct_answer': 'Jakarta',
          'score_weight': 20,
        },
        {
          'id': 'q2',
          'question_type': 'multiple_select',
          'correct_answer': 'Flutter||Dart',
          'score_weight': 40,
        },
        {
          'id': 'q3',
          'question_type': 'true_false',
          'correct_answer': 'Benar',
          'score_weight': 40,
        },
      ];

      final res = evaluateStrictExamAnswers(
        questions: questions,
        answersByQuestionId: {
          'q1': 'jakarta',
          'q2': 'Dart||Flutter', // Order independent
          'q3': 'Salah',
        },
      );

      expect(res.hasEssay, isFalse);
      expect(res.earnedPoints, 60);
      expect(res.totalPoints, 100);
      expect(res.autoScore, 60);
    });

    test('defers final score when essay is present', () {
      final questions = [
        {
          'id': 'q1',
          'question_type': 'true_false',
          'correct_answer': 'Benar',
          'score_weight': 10,
        },
        {
          'id': 'q2',
          'question_type': 'essay',
          'score_weight': 20,
        },
      ];

      final res = evaluateStrictExamAnswers(
        questions: questions,
        answersByQuestionId: {'q1': 'Benar', 'q2': 'Uraian peserta'},
      );

      expect(res.hasEssay, isTrue);
      expect(res.autoScore, isNull);
    });
  });

  group('computeRemainingSecondsFromServer', () {
    test('uses server UTC and monotonic elapsed time without relying on device clock', () {
      final serverNow = DateTime.utc(2026, 12, 10, 10, 0, 0);
      final expiresAt = DateTime.utc(2026, 12, 10, 10, 30, 0);

      expect(
        computeRemainingSecondsFromServer(
          serverNowUtc: serverNow,
          expiresAtUtc: expiresAt,
          elapsedSinceSyncSeconds: 120,
        ),
        1680,
      );

      expect(
        computeRemainingSecondsFromServer(
          serverNowUtc: serverNow,
          expiresAtUtc: expiresAt,
          elapsedSinceSyncSeconds: 5000,
        ),
        0,
      );
    });
  });

  group('computeModuleCompletionProgress', () {
    test('unlocks exam only after all prerequisite modules are completed', () {
      final modules = [
        {'id': 'm1', 'is_prerequisite': true},
        {'id': 'm2', 'is_prerequisite': true},
        {'id': 'm3', 'is_prerequisite': false},
      ];

      final partial = computeModuleCompletionProgress(
        modules: modules,
        completedModuleIds: {'m1', 'm3'},
      );
      expect(partial.allPrerequisitesCompleted, isFalse);
      expect(partial.completedModules, 2);

      final complete = computeModuleCompletionProgress(
        modules: modules,
        completedModuleIds: {'m1', 'm2'},
      );
      expect(complete.allPrerequisitesCompleted, isTrue);
    });
  });

  group('buildViolationAlertMessage', () {
    test('formats in_progress violation alert with violation label and count', () {
      final msg = buildViolationAlertMessage(
        studentName: 'Andi',
        violationType: 'app_switch',
        violationCount: 2,
        maxViolations: 3,
        attemptStatus: 'in_progress',
      );
      expect(msg, contains('Andi'));
      expect(msg, contains(formatViolationTypeLabel('app_switch')));
      expect(msg, contains('Pelanggaran 2/3'));
      expect(msg, isNot(contains('terkunci')));
      expect(msg, isNot(contains('dikumpulkan otomatis')));
    });

    test('appends locked status suffix when session is locked', () {
      final msg = buildViolationAlertMessage(
        studentName: 'Budi',
        violationType: 'tab_switch',
        violationCount: 3,
        maxViolations: 0,
        attemptStatus: 'locked',
      );
      expect(msg, contains('Budi'));
      expect(msg, contains('Pelanggaran 3/1'));
      expect(msg, endsWith(' (sesi terkunci)'));
    });

    test('appends auto-submitted suffix when session is submitted', () {
      final msg = buildViolationAlertMessage(
        studentName: 'Citra',
        violationType: 'exit_fullscreen',
        violationCount: 3,
        maxViolations: 3,
        attemptStatus: 'submitted',
      );
      expect(msg, contains('Citra'));
      expect(msg, contains(formatViolationTypeLabel('exit_fullscreen')));
      expect(msg, endsWith(' (dikumpulkan otomatis)'));
    });
  });
}
