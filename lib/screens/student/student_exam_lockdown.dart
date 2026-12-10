import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/exam_lockdown_service.dart';
import '../../services/exam_service.dart';
import '../../services/violation_alert_feedback.dart';
import '../../theme/app_theme.dart';
import '../../utils/quiz_utils.dart';
import '../../utils/strict_exam_utils.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';

/// Layar Pengerjaan Ujian Strict Lockdown Mode:
/// - Mengunci navigasi kembali, fullscreen (Web), lifecycle/FLAG_SECURE/LockTask (Android)
/// - Timer dihitung dari waktu UTC server + Stopwatch monotonik
/// - Auto-save lokal & sinkronisasi otomatis ke server setiap 15 detik
/// - Violation Engine mencatat pelanggaran < 1 detik & kunci/auto-submit saat melebihi batas
class StudentExamLockdownScreen extends StatefulWidget {
  final Map<String, dynamic> exam;
  final Map<String, dynamic> initialSession;
  final bool isPreview;

  const StudentExamLockdownScreen({
    super.key,
    required this.exam,
    required this.initialSession,
    this.isPreview = false,
  });

  @override
  State<StudentExamLockdownScreen> createState() =>
      _StudentExamLockdownScreenState();
}

class _StudentExamLockdownScreenState extends State<StudentExamLockdownScreen> {
  final _lockdown = ExamLockdownService();
  final _monotonicClock = Stopwatch();

  late Map<String, dynamic> _attempt;
  late DateTime _serverNowUtc;
  late DateTime _expiresAtUtc;

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isConnected = true;
  bool _isFullscreenOk = true;
  bool _isLockedOut = false;

  List<Map<String, dynamic>> _questions = [];
  final Map<String, String> _answers = {};
  final Set<String> _flaggedQuestionIds = {};
  final List<GlobalKey> _questionKeys = [];

  Timer? _tickTimer;
  Timer? _autoSyncTimer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _attempt = Map<String, dynamic>.from(widget.initialSession['attempt'] as Map);
    _serverNowUtc = DateTime.parse(widget.initialSession['server_now'] as String).toUtc();
    _expiresAtUtc = DateTime.parse(_attempt['expires_at'] as String).toUtc();
    _monotonicClock.start();
    _remainingSeconds = computeRemainingSecondsFromServer(
      serverNowUtc: _serverNowUtc,
      expiresAtUtc: _expiresAtUtc,
      elapsedSinceSyncSeconds: 0,
    );

    _initSession();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _autoSyncTimer?.cancel();
    _lockdown.exitLockdown();
    super.dispose();
  }

  Future<void> _initSession() async {
    try {
      final examId = widget.exam['id'] as String;
      final attemptId = _attempt['id'] as String;

      var questions = await ExamService.getStudentExamQuestions(examId);
      if (widget.exam['shuffle_questions'] == true) {
        questions = List<Map<String, dynamic>>.from(questions)..shuffle();
      }
      if (widget.exam['shuffle_options'] == true) {
        questions = questions.map((q) {
          final copy = Map<String, dynamic>.from(q);
          final opts = copy['options_json'] as List<dynamic>?;
          if (opts != null && q['question_type'] != 'true_false') {
            copy['options_json'] = List<dynamic>.from(opts)..shuffle();
          }
          return copy;
        }).toList();
      }

      // Gabungkan jawaban dari server & draft lokal (offline backup)
      final serverAnswers = await ExamService.getExistingAttemptAnswers(attemptId);
      for (final a in serverAnswers) {
        final qId = a['question_id'] as String;
        _answers[qId] = (a['answer_value'] as String?) ?? '';
        if (a['is_flagged'] == true) {
          _flaggedQuestionIds.add(qId);
        }
      }

      final localDraft = await ExamService.loadLocalDraft(attemptId);
      _answers.addAll(localDraft.answers);
      _flaggedQuestionIds.addAll(localDraft.flagged);

      if (!mounted) return;
      setState(() {
        _questions = questions;
        _questionKeys
          ..clear()
          ..addAll(List.generate(questions.length, (_) => GlobalKey()));
        _isLoading = false;
      });

      final strictMode = widget.exam['is_strict_mode'] == true && !widget.isPreview;
      await _lockdown.enterLockdown(
        strictMode: strictMode,
        onViolation: _handleViolation,
        onFullscreenChanged: (isFs) {
          if (mounted) setState(() => _isFullscreenOk = isFs);
        },
      );

      _startTimers();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memulai sesi ujian: $e')),
      );
    }
  }

  void _startTimers() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isSubmitting || _isLockedOut) return;
      final rem = computeRemainingSecondsFromServer(
        serverNowUtc: _serverNowUtc,
        expiresAtUtc: _expiresAtUtc,
        elapsedSinceSyncSeconds: _monotonicClock.elapsed.inSeconds,
      );
      setState(() => _remainingSeconds = rem);

      if (rem <= 0) {
        _tickTimer?.cancel();
        _finishExam(autoSubmitted: true);
      }
    });

    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (!mounted || _isSubmitting || _isLockedOut) return;
      final synced = await ExamService.syncAllDraftAnswers(
        attemptId: _attempt['id'] as String,
        allAnswers: _answers,
        allFlagged: _flaggedQuestionIds,
        isPreview: widget.isPreview,
      );
      if (mounted && synced != _isConnected) {
        setState(() => _isConnected = synced);
      }
    });
  }

  Future<void> _onAnswerChanged(String questionId, String value) async {
    setState(() => _answers[questionId] = value);
    final synced = await ExamService.saveExamAnswerWithBackup(
      attemptId: _attempt['id'] as String,
      questionId: questionId,
      answerValue: value,
      isFlagged: _flaggedQuestionIds.contains(questionId),
      allAnswers: _answers,
      allFlagged: _flaggedQuestionIds,
      isPreview: widget.isPreview,
    );
    if (mounted && synced != _isConnected) {
      setState(() => _isConnected = synced);
    }
  }

  Future<void> _toggleFlagged(String questionId) async {
    setState(() {
      if (_flaggedQuestionIds.contains(questionId)) {
        _flaggedQuestionIds.remove(questionId);
      } else {
        _flaggedQuestionIds.add(questionId);
      }
    });
    await ExamService.saveExamAnswerWithBackup(
      attemptId: _attempt['id'] as String,
      questionId: questionId,
      answerValue: _answers[questionId] ?? '',
      isFlagged: _flaggedQuestionIds.contains(questionId),
      allAnswers: _answers,
      allFlagged: _flaggedQuestionIds,
      isPreview: widget.isPreview,
    );
  }

  Future<void> _handleViolation(String violationType) async {
    if (!mounted || _isSubmitting || _isLockedOut || widget.isPreview) return;
    ViolationAlertFeedback.play();
    try {
      final updatedAttempt = await ExamService.recordViolation(
        attemptId: _attempt['id'] as String,
        violationType: violationType,
      );
      if (!mounted) return;
      setState(() => _attempt = updatedAttempt);

      final status = updatedAttempt['status'] as String?;
      final count = (updatedAttempt['violation_count'] as num?)?.toInt() ?? 1;
      final maxV = (widget.exam['max_violations'] as num?)?.toInt() ?? 3;

      if (status == 'locked') {
        _tickTimer?.cancel();
        _autoSyncTimer?.cancel();
        await _lockdown.exitLockdown();
        if (!mounted) return;
        setState(() => _isLockedOut = true);
        return;
      }

      if (status == 'submitted') {
        _tickTimer?.cancel();
        _autoSyncTimer?.cancel();
        await _lockdown.exitLockdown();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Batas pelanggaran tercapai. Ujian Anda otomatis dikumpulkan oleh sistem.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        Navigator.pop(context);
        return;
      }

      // Peringatan keras jika masih di bawah batas
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peringatan $count dari ${maxV > 0 ? maxV : 1}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Terdeteksi pelanggaran keamanan:\n"${formatViolationTypeLabel(violationType)}"\n\n'
            'Pengawas ujian telah menerima notifikasi pelanggaran ini secara real-time.\n\n'
            'Jika pelanggaran mencapai batas maksimal, sesi Anda akan dikunci atau otomatis dikirim.',
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
          ),
          actions: [
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _lockdown.requestFullscreenOnly();
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              child: const Text('Saya Mengerti & Lanjutkan'),
            ),
          ],
        ),
      );
    } catch (_) {}
  }

  Future<void> _confirmManualFinish() async {
    final answered = _answers.values.where((v) => v.trim().isNotEmpty).length;
    final remaining = _questions.length - answered;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Selesaikan & Kirim Ujian?',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: Text(
          remaining > 0
              ? 'Masih ada $remaining soal belum dijawab. Yakin ingin mengakhiri ujian?'
              : 'Semua soal sudah dijawab. Kirim jawaban akhir Anda sekarang?',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Periksa Lagi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Selesai & Kirim'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _finishExam(autoSubmitted: false);
    }
  }

  Future<void> _finishExam({required bool autoSubmitted}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    _tickTimer?.cancel();
    _autoSyncTimer?.cancel();

    try {
      await ExamService.syncAllDraftAnswers(
        attemptId: _attempt['id'] as String,
        allAnswers: _answers,
        allFlagged: _flaggedQuestionIds,
        isPreview: widget.isPreview,
      );

      if (!widget.isPreview) {
        await ExamService.submitExamAttempt(_attempt['id'] as String);
      }

      await _lockdown.exitLockdown();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isPreview
                ? 'Mode Preview selesai.'
                : (autoSubmitted
                    ? 'Waktu habis! Jawaban Anda otomatis dikirim.'
                    : 'Ujian selesai & jawaban berhasil dikirim.'),
          ),
          backgroundColor: autoSubmitted ? AppColors.warning : AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim jawaban (tersimpan lokal): $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strictActive =
        widget.exam['is_strict_mode'] == true && !widget.isPreview;

    if (_isLockedOut) {
      return Scaffold(
        body: BlueWhiteBackground(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ElegantCard(
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_rounded, size: 56, color: AppColors.error),
                      const SizedBox(height: 14),
                      const Text(
                        'Sesi Ujian Dikunci',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Batas maksimal pelanggaran keamanan telah tercapai. Hubungi Super Admin untuk membuka kunci sesi Anda.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Kembali'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !strictActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && strictActive) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Navigasi keluar diblokir selama Strict Exam Mode aktif.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      child: Scaffold(
        appBar: BlueGradientAppBar(
          automaticallyImplyLeading: widget.isPreview,
          title: widget.isPreview
              ? '[PREVIEW] ${widget.exam['title'] ?? 'Ujian'}'
              : (widget.exam['title'] ?? 'Ujian'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: _buildTimerPill()),
            ),
          ],
        ),
        body: Stack(
          children: [
            BlueWhiteBackground(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 880),
                        child: Column(
                          children: [
                            if (!_isConnected)
                              Container(
                                width: double.infinity,
                                color: AppColors.warningLight,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.wifi_off_rounded,
                                        size: 16, color: Color(0xFFB45309)),
                                    SizedBox(width: 8),
                                    Text(
                                      'Koneksi Terputus — Jawaban Disimpan Lokal',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _buildNavigatorBar(),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                child: Column(
                                  children: [
                                    for (int i = 0; i < _questions.length; i++) ...[
                                      _buildQuestionCard(i),
                                      const SizedBox(height: 14),
                                    ],
                                    const SizedBox(height: 8),
                                    GradientButton(
                                      text: widget.isPreview
                                          ? 'Akhiri Preview'
                                          : 'Selesai & Kirim Jawaban',
                                      icon: Icons.send_rounded,
                                      isLoading: _isSubmitting,
                                      onPressed: _confirmManualFinish,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            if (strictActive && !_isFullscreenOk)
              Positioned.fill(
                child: Container(
                  color: AppColors.primaryDark.withValues(alpha: 0.96),
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: ElegantCard(
                        padding: const EdgeInsets.all(26),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.fullscreen_rounded,
                                size: 54, color: AppColors.primaryBlue),
                            const SizedBox(height: 14),
                            const Text(
                              'Mode Layar Penuh Diwajibkan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Soal disembunyikan saat Anda keluar dari mode layar penuh. Masuk kembali ke layar penuh untuk melanjutkan ujian.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 13, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 18),
                            GradientButton(
                              text: 'Kembali ke Layar Penuh',
                              icon: Icons.fullscreen_rounded,
                              onPressed: () => _lockdown.requestFullscreenOnly(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerPill() {
    final isDanger = _remainingSeconds <= 60;
    final isWarning = !isDanger && _remainingSeconds <= 300;
    final bg = isDanger
        ? AppColors.error
        : (isWarning
            ? const Color(0xFFD97706)
            : Colors.white.withValues(alpha: 0.2));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_rounded, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            formatExamCountdown(_remainingSeconds),
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigatorBar() {
    final answered = _answers.values.where((v) => v.trim().isNotEmpty).length;
    final violations = (_attempt['violation_count'] as num?)?.toInt() ?? 0;
    final maxV = (widget.exam['max_violations'] as num?)?.toInt() ?? 3;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: AppColors.cardSurfaceGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Terjawab: $answered / ${_questions.length}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Icon(
                _isConnected ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                size: 15,
                color: _isConnected ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 4),
              Text(
                _isConnected ? 'Auto-Save Aktif' : 'Offline',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _isConnected ? AppColors.success : const Color(0xFFB45309),
                ),
              ),
              if (widget.exam['is_strict_mode'] == true && !widget.isPreview) ...[
                const SizedBox(width: 10),
                Text(
                  'Pelanggaran: $violations/${maxV > 0 ? maxV : 1}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: violations > 0 ? AppColors.error : AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < _questions.length; i++)
                  Builder(builder: (_) {
                    final qId = _questions[i]['id'] as String;
                    final isFlagged = _flaggedQuestionIds.contains(qId);
                    final isAnswered = (_answers[qId] ?? '').trim().isNotEmpty;
                    final bg = isFlagged
                        ? AppColors.warning
                        : (isAnswered ? AppColors.primaryBlue : Colors.white);
                    final fg = (isFlagged || isAnswered)
                        ? Colors.white
                        : AppColors.textSecondary;

                    return GestureDetector(
                      onTap: () {
                        final ctx = _questionKeys[i].currentContext;
                        if (ctx != null) {
                          Scrollable.ensureVisible(
                            ctx,
                            duration: const Duration(milliseconds: 280),
                          );
                        }
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        margin: const EdgeInsets.only(right: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: (isFlagged || isAnswered)
                                ? bg
                                : AppColors.cardBorder,
                          ),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(int index) {
    final q = _questions[index];
    final qId = q['id'] as String;
    final type = (q['question_type'] as String? ?? 'essay').toLowerCase();
    final opts = (q['options_json'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final isFlagged = _flaggedQuestionIds.contains(qId);

    return Container(
      key: _questionKeys[index],
      child: ElegantCard(
        padding: const EdgeInsets.all(18),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.iceBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${index + 1}. ${formatQuestionTypeLabel(type)}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _toggleFlagged(qId),
                  icon: Icon(
                    isFlagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
                    size: 16,
                    color: isFlagged ? const Color(0xFFD97706) : AppColors.textTertiary,
                  ),
                  label: Text(
                    isFlagged ? 'Ragu-ragu' : 'Tandai',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isFlagged ? const Color(0xFFD97706) : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              q['question_text'] ?? '',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            if (type == 'multiple_choice' || type == 'true_false')
              Column(
                children: opts.map((opt) {
                  final selected = _answers[qId] == opt;
                  return _buildSelectableOption(
                    label: opt,
                    selected: selected,
                    onTap: () => _onAnswerChanged(qId, opt),
                  );
                }).toList(),
              )
            else if (type == 'multiple_select')
              Column(
                children: opts.map((opt) {
                  final selectedSet = (_answers[qId] ?? '')
                      .split('||')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toSet();
                  final isChecked = selectedSet.contains(opt);
                  return _buildSelectableOption(
                    label: opt,
                    selected: isChecked,
                    isMulti: true,
                    onTap: () {
                      final next = Set<String>.from(selectedSet);
                      if (isChecked) {
                        next.remove(opt);
                      } else {
                        next.add(opt);
                      }
                      _onAnswerChanged(qId, next.join('||'));
                    },
                  );
                }).toList(),
              )
            else
              TextFormField(
                initialValue: _answers[qId] ?? '',
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Tulis jawaban esai Anda di sini...',
                ),
                onChanged: (v) => _onAnswerChanged(qId, v),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectableOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool isMulti = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.primaryGradient : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : AppColors.cardBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isMulti
                  ? (selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded)
                  : (selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
              size: 20,
              color: selected ? Colors.white : AppColors.primaryBlue,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
