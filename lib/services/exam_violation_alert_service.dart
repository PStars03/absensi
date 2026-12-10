import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Model peringatan real-time ketika peserta ujian melakukan pelanggaran.
class ExamViolationAlert {
  final String attemptId;
  final String examId;
  final String examTitle;
  final String studentName;
  final String identityNumber;
  final String violationType;
  final DateTime occurredAt;
  final String? deviceInfo;
  final int violationCount;
  final int maxViolations;
  final String attemptStatus;

  const ExamViolationAlert({
    required this.attemptId,
    required this.examId,
    required this.examTitle,
    required this.studentName,
    required this.identityNumber,
    required this.violationType,
    required this.occurredAt,
    required this.deviceInfo,
    required this.violationCount,
    required this.maxViolations,
    required this.attemptStatus,
  });
}

/// Layanan singleton ber-reference-count yang mendengarkan Supabase Realtime
/// pada `public.exam_violation_logs` (INSERT) untuk pengawas / Super Admin.
class ExamViolationAlertService {
  ExamViolationAlertService._();
  static final ExamViolationAlertService instance =
      ExamViolationAlertService._();

  final SupabaseClient _client = Supabase.instance.client;
  final StreamController<ExamViolationAlert> _controller =
      StreamController<ExamViolationAlert>.broadcast();

  RealtimeChannel? _channel;
  int _refCount = 0;

  Stream<ExamViolationAlert> get alerts => _controller.stream;

  void acquire() {
    _refCount++;
    if (_refCount == 1 && _channel == null) {
      _subscribe();
    }
  }

  void release() {
    if (_refCount > 0) {
      _refCount--;
    }
    if (_refCount == 0 && _channel != null) {
      final ch = _channel!;
      _channel = null;
      try {
        _client.removeChannel(ch);
      } catch (_) {
        try {
          ch.unsubscribe();
        } catch (_) {}
      }
    }
  }

  void _subscribe() {
    try {
      _channel = _client
          .channel('exam-violation-alerts')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'exam_violation_logs',
            callback: _onInsert,
          )
          .subscribe();
    } catch (e) {
      debugPrint('ExamViolationAlertService subscribe note: $e');
    }
  }

  Future<void> _onInsert(PostgresChangePayload payload) async {
    try {
      final rec = payload.newRecord;
      final attemptId = rec['attempt_id'] as String?;
      if (attemptId == null || attemptId.isEmpty) return;

      final violationType = rec['violation_type'] as String? ?? 'app_switch';
      final rawOccurredAt = rec['occurred_at'] as String?;
      final occurredAt = rawOccurredAt != null
          ? DateTime.parse(rawOccurredAt).toLocal()
          : DateTime.now();
      final deviceInfo = rec['device_info'] as String?;

      final attempt = await _client
          .from('exam_attempts')
          .select('''
            id,
            exam_id,
            status,
            violation_count,
            is_preview,
            profiles:user_id ( full_name, identity_number ),
            exams:exam_id ( title, max_violations )
          ''')
          .eq('id', attemptId)
          .maybeSingle();

      if (attempt == null || attempt['is_preview'] == true) return;

      final profile = attempt['profiles'] as Map<String, dynamic>?;
      final exam = attempt['exams'] as Map<String, dynamic>?;

      _controller.add(
        ExamViolationAlert(
          attemptId: attemptId,
          examId: attempt['exam_id'] as String? ?? '',
          examTitle: exam?['title'] as String? ?? 'Ujian',
          studentName: profile?['full_name'] as String? ?? 'Peserta',
          identityNumber: profile?['identity_number'] as String? ?? '-',
          violationType: violationType,
          occurredAt: occurredAt,
          deviceInfo: deviceInfo,
          violationCount: (attempt['violation_count'] as num?)?.toInt() ?? 1,
          maxViolations: (exam?['max_violations'] as num?)?.toInt() ?? 3,
          attemptStatus: attempt['status'] as String? ?? 'in_progress',
        ),
      );
    } catch (e) {
      debugPrint('ExamViolationAlertService onInsert note: $e');
    }
  }
}
