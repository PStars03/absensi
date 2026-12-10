import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/quiz_utils.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';

class StudentQuizAttemptScreen extends StatefulWidget {
  final Map<String, dynamic> quiz;

  const StudentQuizAttemptScreen({super.key, required this.quiz});

  @override
  State<StudentQuizAttemptScreen> createState() =>
      _StudentQuizAttemptScreenState();
}

class _StudentQuizAttemptScreenState extends State<StudentQuizAttemptScreen> {
  bool _isLoading = true;
  bool _hasStarted = false;
  bool _isSubmitting = false;

  List<Map<String, dynamic>> _questions = [];
  Map<String, dynamic>? _mySubmission;
  final Map<String, String> _answers = {};
  final List<GlobalKey> _questionKeys = [];

  Timer? _countdownTimer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _fetchQuizData();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchQuizData() async {
    setState(() => _isLoading = true);
    try {
      final quizId = widget.quiz['id'] as String;
      final results = await Future.wait([
        SupabaseService.getQuizQuestions(quizId),
        SupabaseService.getMyQuizSubmission(quizId),
      ]);

      final questions = results[0] as List<Map<String, dynamic>>;
      final submission = results[1] as Map<String, dynamic>?;

      if (mounted) {
        setState(() {
          _questions = questions;
          _questionKeys
            ..clear()
            ..addAll(List.generate(questions.length, (_) => GlobalKey()));
          _mySubmission = submission;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat ujian: $e')),
        );
      }
    }
  }

  void _startExam() {
    final durationMinutes =
        (widget.quiz['duration_minutes'] as num?)?.toInt() ?? 60;
    setState(() {
      _hasStarted = true;
      _remainingSeconds = durationMinutes * 60;
    });

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        if (!_isSubmitting && _mySubmission == null) {
          _submitAnswers(autoSubmitted: true);
        }
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _scrollToQuestion(int index) {
    final ctx = _questionKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _confirmManualSubmit() async {
    final answeredCount =
        _answers.values.where((v) => v.trim().isNotEmpty).length;
    final unanswered = _questions.length - answeredCount;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Kumpulkan Ujian?',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
        content: Text(
          unanswered > 0
              ? 'Masih ada $unanswered soal yang belum dijawab. Tetap kumpulkan sekarang?'
              : 'Semua soal sudah terjawab. Yakin ingin mengumpulkan ujian sekarang?',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Periksa Lagi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kumpulkan'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _submitAnswers(autoSubmitted: false);
    }
  }

  Future<void> _submitAnswers({required bool autoSubmitted}) async {
    if (_isSubmitting) return;
    _countdownTimer?.cancel();
    setState(() => _isSubmitting = true);

    try {
      final student = await SupabaseService.getStudentProfile();
      if (student == null) {
        throw Exception('Profil siswa tidak ditemukan.');
      }

      final answerList = _questions.map((q) {
        final qId = q['id'] as String;
        return {
          'question_id': qId,
          'answer_text': (_answers[qId] ?? '').trim(),
        };
      }).toList();

      await SupabaseService.submitQuizAnswers(
        quizId: widget.quiz['id'] as String,
        studentId: student['id'] as String,
        answers: answerList,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            autoSubmitted
                ? 'Waktu habis! Jawaban ujian Anda telah dikumpulkan otomatis.'
                : 'Ujian berhasil dikumpulkan!',
          ),
          backgroundColor: autoSubmitted ? AppColors.warning : AppColors.success,
        ),
      );

      await _fetchQuizData();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengumpulkan ujian: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.quiz['title'] as String? ?? 'Ujian';

    return Scaffold(
      appBar: BlueGradientAppBar(
        title: title,
        actions: [
          if (_hasStarted && _mySubmission == null && !_isLoading)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: _buildTimerBadge()),
            ),
        ],
      ),
      body: BlueWhiteBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: _mySubmission != null
                      ? _buildResultView()
                      : (!_hasStarted
                          ? _buildIntroView()
                          : _buildAttemptView()),
                ),
              ),
      ),
    );
  }

  Widget _buildTimerBadge() {
    final isDanger = _remainingSeconds <= 60;
    final isWarning = !isDanger && _remainingSeconds <= 300;
    final bgColor = isDanger
        ? AppColors.error
        : (isWarning
            ? const Color(0xFFD97706)
            : Colors.white.withValues(alpha: 0.2));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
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

  Widget _buildIntroView() {
    final duration = widget.quiz['duration_minutes'] ?? 60;
    final desc = widget.quiz['description'] as String?;
    final dueRaw = widget.quiz['due_date'] as String?;
    final dueDt = dueRaw != null ? DateTime.parse(dueRaw).toLocal() : null;
    final isExpired = dueDt != null && dueDt.isBefore(DateTime.now());
    final dueStr = dueDt != null
        ? DateFormat('dd MMM yyyy, HH:mm').format(dueDt)
        : '-';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ElegantCard(
        padding: const EdgeInsets.all(24),
        borderRadius: 24,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.assignment_turned_in_rounded,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              widget.quiz['title'] ?? 'Ujian',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (desc != null && desc.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                _buildInfoPill(Icons.help_outline_rounded, '${_questions.length} Soal'),
                const SizedBox(width: 10),
                _buildInfoPill(Icons.timer_outlined, '$duration Menit'),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.iceBlue,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_available_rounded,
                      color: AppColors.primaryBlue, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Batas akhir pengumpulan: $dueStr',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ketentuan Ujian:',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Timer langsung berjalan setelah Anda menekan tombol Mulai Ujian.\n'
                    '• Jawaban akan dikumpulkan otomatis ketika waktu habis.\n'
                    '• Soal Pilihan Ganda langsung dinilai otomatis setelah selesai.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            if (_questions.isEmpty)
              const Center(
                child: Text(
                  'Belum ada soal pada ujian ini.',
                  style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
                ),
              )
            else if (isExpired)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Batas waktu ujian telah berakhir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              )
            else
              GradientButton(
                text: 'Mulai Ujian',
                icon: Icons.play_arrow_rounded,
                onPressed: _startExam,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoPill(IconData icon, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptView() {
    final answeredCount =
        _answers.values.where((v) => v.trim().isNotEmpty).length;
    final progress =
        _questions.isEmpty ? 0.0 : answeredCount / _questions.length;

    return Column(
      children: [
        // Sticky Progress & Navigator
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: AppColors.cardSurfaceGradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryBlue.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Progres: $answeredCount / ${_questions.length} terjawab',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: AppColors.iceBlue,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.primaryBlue),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int i = 0; i < _questions.length; i++) ...[
                      Builder(builder: (_) {
                        final qId = _questions[i]['id'] as String;
                        final isAnswered =
                            (_answers[qId] ?? '').trim().isNotEmpty;
                        return GestureDetector(
                          onTap: () => _scrollToQuestion(i),
                          child: Container(
                            width: 32,
                            height: 32,
                            margin: const EdgeInsets.only(right: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isAnswered
                                  ? AppColors.primaryBlue
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: isAnswered
                                    ? AppColors.primaryBlue
                                    : AppColors.cardBorder,
                              ),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isAnswered
                                    ? Colors.white
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // Questions List
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                for (int index = 0; index < _questions.length; index++) ...[
                  _buildQuestionItem(index),
                  const SizedBox(height: 14),
                ],
                const SizedBox(height: 8),
                GradientButton(
                  text: 'Kumpulkan Ujian',
                  icon: Icons.send_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _confirmManualSubmit,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionItem(int index) {
    final q = _questions[index];
    final qId = q['id'] as String;
    final type = (q['question_type'] as String? ?? 'essay').toLowerCase();
    final options = (q['options'] as List<dynamic>?) ?? [];
    const letters = ['A', 'B', 'C', 'D', 'E', 'F'];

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
                    'Soal ${index + 1} • ${type == 'multiple_choice' ? 'Pilihan Ganda' : 'Esai'}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${q['points'] ?? 10} Poin',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
            if (type == 'multiple_choice')
              Column(
                children: [
                  for (int optIdx = 0; optIdx < options.length; optIdx++) ...[
                    Builder(builder: (_) {
                      final optText = options[optIdx].toString();
                      final isSelected = _answers[qId] == optText;
                      final letter = optIdx < letters.length
                          ? letters[optIdx]
                          : '${optIdx + 1}';

                      return GestureDetector(
                        onTap: () {
                          setState(() => _answers[qId] = optText);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected ? AppColors.primaryGradient : null,
                            color: isSelected ? null : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primaryBlue
                                  : AppColors.cardBorder,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.white.withValues(alpha: 0.22)
                                      : AppColors.iceBlue,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  letter,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  optText,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              )
            else
              TextFormField(
                initialValue: _answers[qId] ?? '',
                maxLines: type == 'essay' ? 4 : 1,
                decoration: const InputDecoration(
                  hintText: 'Tulis jawaban Anda di sini...',
                ),
                onChanged: (val) => _answers[qId] = val,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultView() {
    final score = _mySubmission!['score'];
    final submittedAnswers = List<Map<String, dynamic>>.from(
      _mySubmission!['quiz_answers'] as List<dynamic>? ?? [],
    );
    final answerMap = {
      for (final a in submittedAnswers) a['question_id'] as String: a,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ElegantCard(
            padding: const EdgeInsets.all(26),
            borderRadius: 24,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: score != null
                        ? AppColors.successLight
                        : AppColors.iceBlue,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    score != null
                        ? Icons.emoji_events_rounded
                        : Icons.check_circle_rounded,
                    size: 56,
                    color: score != null
                        ? AppColors.success
                        : AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Ujian Telah Dikumpulkan',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                if (score != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppColors.heroGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'NILAI AKHIR',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$score / 100',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warningLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Menunggu koreksi guru untuk soal esai.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_questions.isNotEmpty) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Ringkasan Jawaban Anda',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < _questions.length; i++) ...[
              Builder(builder: (_) {
                final q = _questions[i];
                final ans = answerMap[q['id']];
                final ansText = (ans?['answer_text'] as String?) ?? '';
                final isMc = q['question_type'] == 'multiple_choice';
                final isCorrect = ans?['is_correct'] == true;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ElegantCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${i + 1}. ${q['question_text']}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (isMc)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isCorrect
                                      ? AppColors.successLight
                                      : AppColors.errorLight,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isCorrect ? 'Benar' : 'Salah',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isCorrect
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ansText.isEmpty
                              ? 'Jawaban: (Kosong)'
                              : 'Jawaban Anda: $ansText',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (isMc && !isCorrect && q['correct_answer'] != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Kunci Jawaban: ${q['correct_answer']}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }
}
