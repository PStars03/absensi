import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Layanan Tugas Harian / PR untuk Guru, Admin, dan Siswa.
class HomeworkService {
  static final SupabaseClient _client = Supabase.instance.client;
  static const String _bucket = 'homework-files';

  static Never _rethrowFriendly(Object e) {
    if (e is PostgrestException) {
      final msg = e.message;
      if (e.code == '42P01' ||
          e.code == 'PGRST205' ||
          msg.contains('does not exist')) {
        throw Exception(
          'Tabel Tugas Harian/PR belum tersedia. Jalankan migrasi supabase/migrations/12_homework_tasks.sql terlebih dahulu.',
        );
      }
      throw Exception(msg);
    }
    throw e;
  }

  /// Upload file lampiran PR atau file jawaban siswa (kompatibel Web & Mobile via bytes).
  static Future<String> uploadAttachment({
    required String folder,
    required String fileName,
    required List<int> bytes,
  }) async {
    try {
      const maxBytes = 15 * 1024 * 1024;
      if (bytes.length > maxBytes) {
        throw Exception('Ukuran file maksimal 15 MB');
      }
      final uid = _client.auth.currentUser?.id ?? 'anon';
      final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final path =
          '$folder/${uid}_${DateTime.now().millisecondsSinceEpoch}_$safeName';
      await _client.storage.from(_bucket).uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: const FileOptions(upsert: true),
          );
      return _client.storage.from(_bucket).getPublicUrl(path);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  /// Mengambil daftar Tugas Harian / PR untuk Guru & Admin beserta jumlah pengumpulan.
  static Future<List<Map<String, dynamic>>> getHomeworksForStaff() async {
    try {
      final res = await _client
          .from('homework_tasks')
          .select('''
            *,
            creator:created_by ( id, full_name, role ),
            target_class:target_class_id ( id, name, level ),
            target_student:target_student_id ( id, full_name, identity_number, class_name ),
            homework_submissions ( id, score )
          ''')
          .order('due_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  /// Mengambil daftar Tugas Harian / PR untuk Siswa beserta status pengumpulan miliknya.
  static Future<List<Map<String, dynamic>>> getHomeworksForStudent() async {
    try {
      final uid = _client.auth.currentUser?.id;
      final res = await _client
          .from('homework_tasks')
          .select('''
            *,
            creator:created_by ( id, full_name, role ),
            target_class:target_class_id ( id, name, level ),
            target_student:target_student_id ( id, full_name )
          ''')
          .order('due_at', ascending: false);
      final homeworks = List<Map<String, dynamic>>.from(res);
      if (uid == null || homeworks.isEmpty) return homeworks;

      final subsRes = await _client
          .from('homework_submissions')
          .select()
          .eq('student_id', uid);
      final subByHomeworkId = <String, Map<String, dynamic>>{};
      for (final s in List<Map<String, dynamic>>.from(subsRes)) {
        final hwId = s['homework_id'] as String?;
        if (hwId != null) subByHomeworkId[hwId] = s;
      }

      return homeworks.map((hw) {
        final copy = Map<String, dynamic>.from(hw);
        copy['my_submission'] = subByHomeworkId[hw['id']];
        return copy;
      }).toList();
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>> upsertHomework({
    String? homeworkId,
    required String title,
    String? description,
    String? subjectId,
    String? subjectName,
    required String targetType, // 'all' | 'level' | 'class' | 'student'
    String? targetLevel,
    String? targetClassId,
    String? targetStudentId,
    String? attachmentUrl,
    String? attachmentName,
    required DateTime dueAt,
  }) async {
    try {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) throw Exception('Sesi login tidak ditemukan');

      final payload = <String, dynamic>{
        'title': title.trim(),
        'description':
            (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
        'subject_id': subjectId,
        'subject_name':
            (subjectName == null || subjectName.trim().isEmpty)
                ? null
                : subjectName.trim(),
        'target_type': targetType,
        'target_level': targetType == 'level' ? targetLevel : null,
        'target_class_id': targetType == 'class' ? targetClassId : null,
        'target_student_id': targetType == 'student' ? targetStudentId : null,
        'attachment_url': attachmentUrl,
        'attachment_name': attachmentName,
        'due_at': dueAt.toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (homeworkId == null) {
        payload['created_by'] = uid;
        final res = await _client
            .from('homework_tasks')
            .insert(payload)
            .select()
            .single();
        return Map<String, dynamic>.from(res);
      } else {
        final res = await _client
            .from('homework_tasks')
            .update(payload)
            .eq('id', homeworkId)
            .select()
            .single();
        return Map<String, dynamic>.from(res);
      }
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<void> deleteHomework(String homeworkId) async {
    try {
      await _client.from('homework_tasks').delete().eq('id', homeworkId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  /// Daftar seluruh pengumpulan siswa untuk 1 PR (Guru & Admin).
  static Future<List<Map<String, dynamic>>> getSubmissionsForHomework(
    String homeworkId,
  ) async {
    try {
      final res = await _client
          .from('homework_submissions')
          .select('''
            *,
            student:student_id (
              id,
              full_name,
              identity_number,
              class_id,
              class_name,
              classes:class_id ( id, name, level )
            ),
            grader:graded_by ( full_name )
          ''')
          .eq('homework_id', homeworkId)
          .order('submitted_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static Future<Map<String, dynamic>?> getMySubmission(
    String homeworkId,
  ) async {
    try {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) return null;
      final res = await _client
          .from('homework_submissions')
          .select('*, grader:graded_by ( full_name )')
          .eq('homework_id', homeworkId)
          .eq('student_id', uid)
          .maybeSingle();
      return res == null ? null : Map<String, dynamic>.from(res);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  /// Siswa mengumpulkan atau memperbarui jawaban + lampiran file PR.
  static Future<void> submitHomework({
    required String homeworkId,
    String? answerText,
    String? fileUrl,
    String? fileName,
  }) async {
    try {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) throw Exception('Sesi login tidak ditemukan');

      await _client.from('homework_submissions').upsert(
        {
          'homework_id': homeworkId,
          'student_id': uid,
          'answer_text':
              (answerText == null || answerText.trim().isEmpty)
                  ? null
                  : answerText.trim(),
          'file_url': fileUrl,
          'file_name': fileName,
          'submitted_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'homework_id,student_id',
      );
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  /// Guru / Admin memberi nilai (0-100) + catatan/feedback.
  static Future<void> gradeSubmission({
    required String submissionId,
    required int score,
    String? feedback,
  }) async {
    try {
      final uid = _client.auth.currentUser?.id;
      final clamped = score.clamp(0, 100);
      await _client.from('homework_submissions').update({
        'score': clamped,
        'feedback':
            (feedback == null || feedback.trim().isEmpty)
                ? null
                : feedback.trim(),
        'graded_by': uid,
        'graded_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', submissionId);
    } catch (e) {
      _rethrowFriendly(e);
    }
  }

  static String describeTarget(Map<String, dynamic> hw) {
    final targetType = hw['target_type'] as String? ?? 'all';
    switch (targetType) {
      case 'level':
        final lvl = hw['target_level'] ?? '-';
        return 'Angkatan / Tingkat $lvl';
      case 'class':
        final cls = hw['target_class'];
        final name = cls is Map ? cls['name'] : null;
        return 'Kelas ${name ?? '-'}';
      case 'student':
        final st = hw['target_student'];
        final name = st is Map ? st['full_name'] : null;
        return 'Murid: ${name ?? '-'}';
      default:
        return 'Semua Siswa';
    }
  }
}
