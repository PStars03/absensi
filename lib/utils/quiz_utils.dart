/// Utility functions for quiz/exam auto-grading and timer formatting.
class QuizGraderResult {
  final List<Map<String, dynamic>> evaluatedAnswers;
  final int earnedAutoPoints;
  final int totalPoints;
  final bool hasManualQuestions;
  final int? finalAutoScore;

  const QuizGraderResult({
    required this.evaluatedAnswers,
    required this.earnedAutoPoints,
    required this.totalPoints,
    required this.hasManualQuestions,
    required this.finalAutoScore,
  });
}

/// Evaluates student answers against quiz questions.
///
/// Multiple-choice questions are auto-graded case-insensitively.
/// If all questions are multiple-choice, [finalAutoScore] is normalized to 0..100.
/// If any question is essay or short_answer, [finalAutoScore] is `null` so a
/// teacher can complete grading manually.
QuizGraderResult evaluateQuizAnswers({
  required List<Map<String, dynamic>> questions,
  required Map<String, String> studentAnswers,
}) {
  final evaluated = <Map<String, dynamic>>[];
  int earnedAutoPoints = 0;
  int totalPoints = 0;
  bool hasManual = false;

  for (final q in questions) {
    final qId = q['id'] as String;
    final type = (q['question_type'] as String? ?? 'essay').toLowerCase();
    final points = (q['points'] as num?)?.toInt() ?? 10;
    final rawAnswer = (studentAnswers[qId] ?? '').trim();
    totalPoints += points;

    if (type == 'multiple_choice') {
      final correct = (q['correct_answer'] as String? ?? '').trim();
      final isCorrect =
          correct.isNotEmpty && rawAnswer.toLowerCase() == correct.toLowerCase();
      final awarded = isCorrect ? points : 0;
      earnedAutoPoints += awarded;

      evaluated.add({
        'question_id': qId,
        'answer_text': rawAnswer,
        'is_correct': isCorrect,
        'points_awarded': awarded,
      });
    } else {
      hasManual = true;
      evaluated.add({
        'question_id': qId,
        'answer_text': rawAnswer,
        'is_correct': null,
        'points_awarded': null,
      });
    }
  }

  int? finalAutoScore;
  if (!hasManual) {
    finalAutoScore =
        totalPoints > 0 ? ((earnedAutoPoints / totalPoints) * 100).round() : 0;
  }

  return QuizGraderResult(
    evaluatedAnswers: evaluated,
    earnedAutoPoints: earnedAutoPoints,
    totalPoints: totalPoints,
    hasManualQuestions: hasManual,
    finalAutoScore: finalAutoScore,
  );
}

/// Formats remaining seconds into `MM:SS` or `HH:MM:SS`.
String formatExamCountdown(int remainingSeconds) {
  final clamped = remainingSeconds < 0 ? 0 : remainingSeconds;
  final hours = clamped ~/ 3600;
  final minutes = (clamped % 3600) ~/ 60;
  final seconds = clamped % 60;

  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final hh = hours.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
  return '$mm:$ss';
}
