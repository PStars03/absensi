import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../screens/admin/admin_exam_detail.dart';
import '../services/exam_violation_alert_service.dart';
import '../services/violation_alert_feedback.dart';
import '../theme/app_theme.dart';
import '../utils/strict_exam_utils.dart';

/// Listener real-time untuk pengawas (Super Admin):
/// menampilkan MaterialBanner merah dan membunyikan/menggetarkan perangkat pengawas
/// saat peserta mencoba keluar dari aplikasi atau berpindah tab.
class ExamViolationAlertListener extends StatefulWidget {
  final Widget child;
  final String? examId;
  final ValueChanged<ExamViolationAlert>? onAlert;

  const ExamViolationAlertListener({
    super.key,
    required this.child,
    this.examId,
    this.onAlert,
  });

  @override
  State<ExamViolationAlertListener> createState() =>
      _ExamViolationAlertListenerState();
}

class _ExamViolationAlertListenerState
    extends State<ExamViolationAlertListener> {
  StreamSubscription<ExamViolationAlert>? _subscription;
  Timer? _hideTimer;
  ExamViolationAlert? _activeAlert;

  @override
  void initState() {
    super.initState();
    ExamViolationAlertService.instance.acquire();
    _subscription =
        ExamViolationAlertService.instance.alerts.listen(_handleAlert);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _subscription?.cancel();
    ExamViolationAlertService.instance.release();
    super.dispose();
  }

  void _handleAlert(ExamViolationAlert alert) {
    if (!mounted) return;
    if (widget.examId != null && alert.examId != widget.examId) return;

    ViolationAlertFeedback.play();
    widget.onAlert?.call(alert);

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    _hideTimer?.cancel();
    _activeAlert = alert;
    messenger.hideCurrentMaterialBanner();

    final summary = buildViolationAlertMessage(
      studentName: alert.studentName,
      violationType: alert.violationType,
      violationCount: alert.violationCount,
      maxViolations: math.max(alert.maxViolations, 1),
      attemptStatus: alert.attemptStatus,
    );
    final timeStr = DateFormat('HH:mm:ss').format(alert.occurredAt);
    final statusSuffix = alert.attemptStatus == 'locked'
        ? ' • SESI TERKUNCI'
        : alert.attemptStatus == 'submitted'
            ? ' • AUTO-SUBMIT'
            : '';

    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: AppColors.errorLight,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.error,
          size: 30,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '⚠ ${alert.studentName} mencoba keluar dari ujian',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${alert.examTitle} • $summary$statusSuffix • $timeStr',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.examId == null)
            TextButton(
              onPressed: () {
                _hideTimer?.cancel();
                messenger.hideCurrentMaterialBanner();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AdminExamDetailScreen(examId: alert.examId),
                  ),
                );
              },
              child: const Text(
                'Pantau',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
            ),
          TextButton(
            onPressed: () {
              _hideTimer?.cancel();
              messenger.hideCurrentMaterialBanner();
            },
            child: const Text(
              'Tutup',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );

    _hideTimer = Timer(const Duration(seconds: 12), () {
      if (!mounted) return;
      if (identical(_activeAlert, alert)) {
        ScaffoldMessenger.maybeOf(context)?.hideCurrentMaterialBanner();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
