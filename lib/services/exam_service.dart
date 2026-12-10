import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Layanan Strict Exam Mode & Manajemen Modul (terproteksi RLS & RPC Postgres).
class ExamService {
  static final SupabaseClient _client = Supabase.instance.client;
  static const String _deviceIdKey = 'strict_exam_device_id';
  static const String _draftPrefix = 'strict_exam_draft_';

  static Never _rethrowFriendly(Object e) {
    if (e is PostgrestException) {
      final msg = e.message;
      if (e.code == '42P01' ||
          e.code == 'PGRST202' ||
          msg.contains('does not exist') ||
          msg.contains('Could not find the function')) {
        throw Exception(
          'Tabel / RPC Strict Exam Mode belum terpasang di Supabase. Jalankan migrasi supabase/migrations/09_strict_exam_mode.sql di SQL Editor Supabase terlebih dahulu.',
        );
      }
      throw Exception(msg);
    }
    throw e;
  }

  /// Menghasilkan / mengambil device_id persisten untuk validasi Single Active Session.
  static Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceIdKey);
    if (id == null || id.isEmpty) {
      final rand = Random.secure();
      final bytes = List.generate(12, (_) => rand.nextInt(256));
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
      id = '$platform-$hex';
      await prefs.setString(_deviceIdKey, id);
    }
    return id;
  }

  static String getDeviceInfoLabel() {
    if (kIsWeb) return 'Web Browser';
    return defaultTargetPlatform.name;
  }

  // ============================================================
  // Super Admin: Manajemen Paket Ujian
  // ============================================================

  static Future<List<Map<String, dynamic>>> getAllExamsAdmin() async {
    try {
      final res = await _client
          .from('exams')
          .select('''
            *,
            exam_modules(id),
            exam_questions(id),
            exam_attempts(id, status)
          ''')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>> getExamByIdAdmin(String examId) async {
    try {
      final res = await _client
          .from('exams')
          .select()
          .eq('id', examId)
          .single();
      return Map<String, dynamic>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>> upsertExam({
    String? examId,
    required String title,
    String? description,
    String? subjectName,
    required DateTime startAt,
    required DateTime endAt,
    required int durationMinutes,
    required int passingScore,
    String? accessToken,
    required bool isStrictMode,
    required int maxViolations,
    required String violationAction,
    required bool shuffleQuestions,
    required bool shuffleOptions,
    required bool showScoreImmediately,
    required bool isPublished,
  }) async {
    try {
      final payload = <String, dynamic>{
        'title': title,
        'description': description,
        'subject_name': subjectName,
        'start_at': startAt.toUtc().toIso8601String(),
        'end_at': endAt.toUtc().toIso8601String(),
        'duration_minutes': durationMinutes,
        'passing_score': passingScore,
        'access_token':
            (accessToken == null || accessToken.trim().isEmpty)
                ? null
                : accessToken.trim(),
        'is_strict_mode': isStrictMode,
        'max_violations': maxViolations,
        'violation_action': violationAction,
        'shuffle_questions': shuffleQuestions,
        'shuffle_options': shuffleOptions,
        'show_score_immediately': showScoreImmediately,
        'is_published': isPublished,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (examId == null) {
        payload['created_by'] = _client.auth.currentUser?.id;
        final res = await _client.from('exams').insert(payload).select().single();
        return Map<String, dynamic>.from(res);
      } else {
        final res = await _client
            .from('exams')
            .update(payload)
            .eq('id', examId)
            .select()
            .single();
        return Map<String, dynamic>.from(res);
      }
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> toggleExamPublish(String examId, bool published) async {
    try {
      await _client.from('exams').update({
        'is_published': published,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', examId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> deleteExam(String examId) async {
    try {
      await _client.from('exams').delete().eq('id', examId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  // ============================================================
  // Super Admin: Manajemen Modul Materi
  // ============================================================

  static Future<List<Map<String, dynamic>>> getExamModulesAdmin(
    String examId,
  ) async {
    try {
      final res = await _client
          .from('exam_modules')
          .select()
          .eq('exam_id', examId)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<String> uploadModuleFile({
    required String examId,
    required String fileName,
    required List<int> fileBytes,
  }) async {
    try {
      const maxBytes = 10 * 1024 * 1024;
      if (fileBytes.length > maxBytes) {
        throw Exception('Ukuran file maksimal 10 MB');
      }
      final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final path =
          '$examId/${DateTime.now().millisecondsSinceEpoch}_$safeName';
      await _client.storage.from('exam-modules').uploadBinary(
            path,
            Uint8List.fromList(fileBytes),
            fileOptions: const FileOptions(upsert: true),
          );
      return _client.storage.from('exam-modules').getPublicUrl(path);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> upsertExamModule({
    String? moduleId,
    required String examId,
    required String title,
    required String contentType, // 'text', 'pdf', 'video'
    String? contentBody,
    String? fileUrl,
    required int sortOrder,
    required bool isPrerequisite,
    required bool isPublished,
    int minReadSeconds = 0,
  }) async {
    try {
      final payload = <String, dynamic>{
        'exam_id': examId,
        'title': title,
        'content_type': contentType,
        'content_body': contentBody,
        'file_url': fileUrl,
        'sort_order': sortOrder,
        'is_prerequisite': isPrerequisite,
        'is_published': isPublished,
        'min_read_seconds': minReadSeconds,
      };
      if (moduleId == null) {
        await _client.from('exam_modules').insert(payload);
      } else {
        await _client.from('exam_modules').update(payload).eq('id', moduleId);
      }
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> deleteExamModule(String moduleId) async {
    try {
      await _client.from('exam_modules').delete().eq('id', moduleId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  // ============================================================
  // Super Admin: Bank Soal
  // ============================================================

  static Future<List<Map<String, dynamic>>> getExamQuestionsAdmin(
    String examId,
  ) async {
    try {
      final res = await _client
          .from('exam_questions')
          .select()
          .eq('exam_id', examId)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> upsertExamQuestion({
    String? questionId,
    required String examId,
    required String questionType,
    required String questionText,
    List<String>? options,
    String? correctAnswer,
    required int scoreWeight,
    required int sortOrder,
  }) async {
    try {
      final payload = <String, dynamic>{
        'exam_id': examId,
        'question_type': questionType,
        'question_text': questionText,
        'options_json': options,
        'correct_answer': correctAnswer,
        'score_weight': scoreWeight,
        'sort_order': sortOrder,
      };
      if (questionId == null) {
        await _client.from('exam_questions').insert(payload);
      } else {
        await _client
            .from('exam_questions')
            .update(payload)
            .eq('id', questionId);
      }
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> deleteExamQuestion(String questionId) async {
    try {
      await _client.from('exam_questions').delete().eq('id', questionId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  // ============================================================
  // Super Admin: Monitoring Sesi, Pelanggaran & Intervensi
  // ============================================================

  static Future<List<Map<String, dynamic>>> getExamAttemptsMonitoring(
    String examId,
  ) async {
    try {
      final res = await _client
          .from('exam_attempts')
          .select('''
            *,
            profiles:user_id ( full_name, identity_number, class_name )
          ''')
          .eq('exam_id', examId)
          .eq('is_preview', false)
          .order('started_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getAttemptViolationLogs(
    String attemptId,
  ) async {
    try {
      final res = await _client
          .from('exam_violation_logs')
          .select()
          .eq('attempt_id', attemptId)
          .order('occurred_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getAttemptAnswersAdmin(
    String attemptId,
  ) async {
    try {
      final res = await _client
          .from('exam_answers')
          .select()
          .eq('attempt_id', attemptId);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> unlockExamAttempt({
    required String attemptId,
    required String note,
    int extraMinutes = 5,
  }) async {
    try {
      await _client.rpc('admin_unlock_exam_attempt', params: {
        'p_attempt_id': attemptId,
        'p_note': note,
        'p_extra_minutes': extraMinutes,
      });
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> extendExamAttemptTime({
    required String attemptId,
    required int extraMinutes,
  }) async {
    try {
      await _client.rpc('admin_extend_exam_time', params: {
        'p_attempt_id': attemptId,
        'p_extra_minutes': extraMinutes,
      });
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> forceSubmitExamAttempt(String attemptId) async {
    try {
      await _client.rpc('admin_force_submit_attempt', params: {
        'p_attempt_id': attemptId,
      });
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> gradeExamAttempt({
    required String attemptId,
    required int finalScore,
  }) async {
    try {
      await _client.rpc('admin_grade_exam_attempt', params: {
        'p_attempt_id': attemptId,
        'p_final_score': finalScore,
      });
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getExamAuditLogs(
    String examId,
  ) async {
    try {
      final res = await _client
          .from('exam_audit_logs')
          .select('*, profiles:actor_id ( full_name )')
          .eq('exam_id', examId)
          .order('created_at', ascending: false)
          .limit(30);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  // ============================================================
  // Peserta Ujian: Daftar Ujian, Modul, Sesi & Lockdown
  // ============================================================

  static Future<List<Map<String, dynamic>>> getPublishedExamsForStudent() async {
    try {
      final uid = _client.auth.currentUser?.id;
      final exams = await _client
          .from('exams')
          .select()
          .eq('is_published', true)
          .order('start_at', ascending: true);
      final examList = List<Map<String, dynamic>>.from(exams);

      if (uid == null || examList.isEmpty) return examList;

      final examIds = examList.map((e) => e['id'] as String).toList();
      final attempts = await _client
          .from('exam_attempts')
          .select()
          .eq('user_id', uid)
          .inFilter('exam_id', examIds);
      final attemptMap = {
        for (final a in List<Map<String, dynamic>>.from(attempts))
          a['exam_id'] as String: a,
      };

      for (final exam in examList) {
        exam['my_attempt'] = attemptMap[exam['id']];
      }
      return examList;
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getExamModulesForStudent(
    String examId,
  ) async {
    try {
      final res = await _client
          .from('exam_modules')
          .select()
          .eq('exam_id', examId)
          .eq('is_published', true)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Set<String>> getMyCompletedModuleIds(
    List<String> moduleIds,
  ) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || moduleIds.isEmpty) return {};
    try {
      final res = await _client
          .from('module_progress')
          .select('module_id')
          .eq('user_id', uid)
          .eq('status', 'completed')
          .inFilter('module_id', moduleIds);
      return List<Map<String, dynamic>>.from(res)
          .map((r) => r['module_id'] as String)
          .toSet();
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> markModuleCompleted(String moduleId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('Belum login');
    try {
      await _client.from('module_progress').upsert(
        {
          'module_id': moduleId,
          'user_id': uid,
          'status': 'completed',
          'completed_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'module_id,user_id',
      );
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>?> getMyExamAttempt(String examId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final res = await _client
          .from('exam_attempts')
          .select()
          .eq('exam_id', examId)
          .eq('user_id', uid)
          .maybeSingle();
      return res == null ? null : Map<String, dynamic>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>> startExamSession({
    required String examId,
    String? token,
    bool isPreview = false,
  }) async {
    try {
      final deviceId = await getOrCreateDeviceId();
      final res = await _client.rpc('start_exam_session', params: {
        'p_exam_id': examId,
        'p_device_id': deviceId,
        'p_token': token,
        'p_is_preview': isPreview,
      });
      return Map<String, dynamic>.from(res as Map);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getStudentExamQuestions(
    String examId,
  ) async {
    try {
      final res = await _client.rpc('get_student_exam_questions', params: {
        'p_exam_id': examId,
      });
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getExistingAttemptAnswers(
    String attemptId,
  ) async {
    try {
      final res = await _client
          .from('exam_answers')
          .select()
          .eq('attempt_id', attemptId);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> _saveLocalDraft(
    String attemptId,
    Map<String, String> answers,
    Set<String> flagged,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_draftPrefix$attemptId',
      jsonEncode({
        'answers': answers,
        'flagged': flagged.toList(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  static Future<({Map<String, String> answers, Set<String> flagged})>
      loadLocalDraft(String attemptId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_draftPrefix$attemptId');
    if (raw == null || raw.isEmpty) {
      return (answers: <String, String>{}, flagged: <String>{});
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final ansMap = (decoded['answers'] as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(k, v.toString()));
      final flaggedSet = (decoded['flagged'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toSet();
      return (answers: ansMap, flagged: flaggedSet);
    } catch (_) {
      return (answers: <String, String>{}, flagged: <String>{});
    }
  }

  static Future<void> clearLocalDraft(String attemptId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_draftPrefix$attemptId');
  }

  /// Auto-save ke penyimpanan lokal dahulu, lalu sinkronkan ke server.
  /// Mengembalikan `true` jika tersinkron ke server, `false` jika offline/terputus.
  static Future<bool> saveExamAnswerWithBackup({
    required String attemptId,
    required String questionId,
    required String answerValue,
    required bool isFlagged,
    required Map<String, String> allAnswers,
    required Set<String> allFlagged,
    bool isPreview = false,
  }) async {
    await _saveLocalDraft(attemptId, allAnswers, allFlagged);
    if (isPreview) return true;
    try {
      await _client.rpc('save_exam_answer', params: {
        'p_attempt_id': attemptId,
        'p_question_id': questionId,
        'p_answer_value': answerValue,
        'p_is_flagged': isFlagged,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> syncAllDraftAnswers({
    required String attemptId,
    required Map<String, String> allAnswers,
    required Set<String> allFlagged,
    bool isPreview = false,
  }) async {
    await _saveLocalDraft(attemptId, allAnswers, allFlagged);
    if (isPreview) return true;
    try {
      for (final entry in allAnswers.entries) {
        await _client.rpc('save_exam_answer', params: {
          'p_attempt_id': attemptId,
          'p_question_id': entry.key,
          'p_answer_value': entry.value,
          'p_is_flagged': allFlagged.contains(entry.key),
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> recordViolation({
    required String attemptId,
    required String violationType,
  }) async {
    try {
      final res = await _client.rpc('record_exam_violation', params: {
        'p_attempt_id': attemptId,
        'p_violation_type': violationType,
        'p_device_info': getDeviceInfoLabel(),
      });
      return Map<String, dynamic>.from(res as Map);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>> submitExamAttempt(String attemptId) async {
    try {
      final res = await _client.rpc('submit_exam_attempt', params: {
        'p_attempt_id': attemptId,
      });
      await clearLocalDraft(attemptId);
      return Map<String, dynamic>.from(res as Map);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }
}
