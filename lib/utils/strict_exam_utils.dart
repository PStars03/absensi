/// Pure utility functions for Strict Exam Mode:
/// server-synced timer, module prerequisite progress, multi-type grading, and violation labels.
class StrictExamGraderResult {
  final int earnedPoints;
  final int totalPoints;
  final bool hasEssay;
  final int? autoScore;

  const StrictExamGraderResult({
    required this.earnedPoints,
    required this.totalPoints,
    required this.hasEssay,
    required this.autoScore,
  });
}

/// Evaluates answers locally for preview or offline estimation.
/// Mirrors `public._compute_exam_attempt_score` in `09_strict_exam_mode.sql`.
StrictExamGraderResult evaluateStrictExamAnswers({
  required List<Map<String, dynamic>> questions,
  required Map<String, String> answersByQuestionId,
}) {
  int earned = 0;
  int total = 0;
  bool hasEssay = false;

  for (final q in questions) {
    final qId = q['id'] as String;
    final type = (q['question_type'] as String? ?? 'essay').toLowerCase();
    final weight = (q['score_weight'] as num?)?.toInt() ?? 10;
    total += weight;

    if (type == 'essay') {
      hasEssay = true;
      continue;
    }

    final rawAnswer = (answersByQuestionId[qId] ?? '').trim();
    final rawKey = (q['correct_answer'] as String? ?? '').trim();
    if (rawKey.isEmpty) continue;

    bool isCorrect = false;
    if (type == 'multiple_select') {
      final ansSet = rawAnswer
          .split('||')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
      final keySet = rawKey
          .split('||')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
      isCorrect = keySet.isNotEmpty &&
          ansSet.length == keySet.length &&
          ansSet.containsAll(keySet);
    } else {
      isCorrect = rawAnswer.toLowerCase() == rawKey.toLowerCase();
    }

    if (isCorrect) {
      earned += weight;
    }
  }

  final int? autoScore = hasEssay
      ? null
      : (total > 0 ? ((earned / total) * 100).round() : 0);

  return StrictExamGraderResult(
    earnedPoints: earned,
    totalPoints: total,
    hasEssay: hasEssay,
    autoScore: autoScore,
  );
}

/// Computes remaining seconds using server UTC timestamps + monotonic elapsed seconds,
/// preventing local system clock tampering from extending exam duration.
int computeRemainingSecondsFromServer({
  required DateTime serverNowUtc,
  required DateTime expiresAtUtc,
  required int elapsedSinceSyncSeconds,
}) {
  final serverRemaining = expiresAtUtc.difference(serverNowUtc).inSeconds;
  final remaining = serverRemaining - elapsedSinceSyncSeconds;
  return remaining < 0 ? 0 : remaining;
}

class ModuleCompletionSummary {
  final int totalModules;
  final int completedModules;
  final int totalPrerequisites;
  final int completedPrerequisites;

  const ModuleCompletionSummary({
    required this.totalModules,
    required this.completedModules,
    required this.totalPrerequisites,
    required this.completedPrerequisites,
  });

  bool get allPrerequisitesCompleted =>
      completedPrerequisites >= totalPrerequisites;

  double get progressFraction =>
      totalModules == 0 ? 1.0 : completedModules / totalModules;
}

ModuleCompletionSummary computeModuleCompletionProgress({
  required List<Map<String, dynamic>> modules,
  required Set<String> completedModuleIds,
}) {
  int completed = 0;
  int totalPrereq = 0;
  int completedPrereq = 0;

  for (final m in modules) {
    final id = m['id'] as String;
    final isDone = completedModuleIds.contains(id);
    if (isDone) completed++;

    final isPrereq = m['is_prerequisite'] == true;
    if (isPrereq) {
      totalPrereq++;
      if (isDone) completedPrereq++;
    }
  }

  return ModuleCompletionSummary(
    totalModules: modules.length,
    completedModules: completed,
    totalPrerequisites: totalPrereq,
    completedPrerequisites: completedPrereq,
  );
}

String formatViolationTypeLabel(String type) {
  switch (type) {
    case 'app_switch':
      return 'Keluar Aplikasi / Pindah Jendela';
    case 'tab_switch':
      return 'Berpindah Tab / Kehilangan Fokus Browser';
    case 'exit_fullscreen':
      return 'Keluar dari Mode Layar Penuh';
    case 'screenshot':
      return 'Upaya Tangkapan Layar / Print';
    case 'devtools':
      return 'Upaya Membuka DevTools / Klik Kanan';
    case 'split_screen':
      return 'Mode Layar Terpisah (Split Screen)';
    case 'multi_device':
      return 'Sesi Ganda di Perangkat Lain';
    default:
      return 'Pelanggaran Keamanan ($type)';
  }
}

String formatQuestionTypeLabel(String type) {
  switch (type) {
    case 'multiple_choice':
      return 'Pilihan Ganda';
    case 'multiple_select':
      return 'Pilihan Ganda Kompleks';
    case 'true_false':
      return 'Benar / Salah';
    case 'essay':
      return 'Esai';
    default:
      return type;
  }
}

/// Membentuk ringkasan pesan peringatan pengawas saat peserta melanggar.
String buildViolationAlertMessage({
  required String studentName,
  required String violationType,
  required int violationCount,
  required int maxViolations,
  required String attemptStatus,
}) {
  final safeName =
      studentName.trim().isEmpty ? 'Peserta' : studentName.trim();
  final safeMax = maxViolations < 1 ? 1 : maxViolations;
  final label = formatViolationTypeLabel(violationType);
  String suffix = '';
  if (attemptStatus == 'locked') {
    suffix = ' (sesi terkunci)';
  } else if (attemptStatus == 'submitted') {
    suffix = ' (dikumpulkan otomatis)';
  }
  return '$safeName terdeteksi $label — Pelanggaran $violationCount/$safeMax$suffix';
}
