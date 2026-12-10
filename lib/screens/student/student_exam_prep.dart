import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/exam_lockdown_service.dart';
import '../../services/exam_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/strict_exam_utils.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';
import 'student_exam_lockdown.dart';

/// Halaman Persiapan Ujian Peserta:
/// - Menampilkan Modul Materi + progres baca (Prasyarat)
/// - Mengisolasi modul jika sesi berstatus IN_PROGRESS / LOCKED
/// - Memeriksa token akses, pre-flight check, & persetujuan aturan Strict Mode
class StudentExamPrepScreen extends StatefulWidget {
  final Map<String, dynamic> exam;

  const StudentExamPrepScreen({super.key, required this.exam});

  @override
  State<StudentExamPrepScreen> createState() => _StudentExamPrepScreenState();
}

class _StudentExamPrepScreenState extends State<StudentExamPrepScreen> {
  bool _isLoading = true;
  bool _isStarting = false;
  Map<String, dynamic>? _attempt;
  List<Map<String, dynamic>> _modules = [];
  Set<String> _completedModuleIds = {};
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _submittedAnswers = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final examId = widget.exam['id'] as String;
      final attempt = await ExamService.getMyExamAttempt(examId);
      final status = attempt?['status'] as String?;

      List<Map<String, dynamic>> modules = [];
      Set<String> completed = {};
      List<Map<String, dynamic>> questions = [];
      List<Map<String, dynamic>> answers = [];

      // Sesuai PRD 4.1: Jika IN_PROGRESS atau LOCKED, akses modul diblokir
      if (status != 'in_progress' && status != 'locked') {
        modules = await ExamService.getExamModulesForStudent(examId);
        completed = await ExamService.getMyCompletedModuleIds(
          modules.map((m) => m['id'] as String).toList(),
        );
      }

      if (status == 'submitted') {
        questions = await ExamService.getStudentExamQuestions(examId);
        answers = await ExamService.getExistingAttemptAnswers(
          attempt!['id'] as String,
        );
      }

      if (mounted) {
        setState(() {
          _attempt = attempt;
          _modules = modules;
          _completedModuleIds = completed;
          _questions = questions;
          _submittedAnswers = answers;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat detail ujian: $e')),
        );
      }
    }
  }

  Future<void> _openModuleViewer(Map<String, dynamic> module) async {
    final type = module['content_type'] as String? ?? 'text';
    final isDone = _completedModuleIds.contains(module['id']);

    if (type == 'text') {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 680),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  module['title'] ?? 'Materi',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      module['content_body'] ?? '(Tidak ada teks materi)',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        height: 1.6,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (!isDone)
                  ElevatedButton.icon(
                    onPressed: () async {
                      await ExamService.markModuleCompleted(module['id'] as String);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      _loadData();
                    },
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('Tandai Selesai Dibaca'),
                  )
                else
                  OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Tutup'),
                  ),
              ],
            ),
          ),
        ),
      );
      return;
    }

    // PDF or Video
    final url = module['file_url'] as String? ?? '';
    if (url.isNotEmpty) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
    if (!isDone && mounted) {
      await ExamService.markModuleCompleted(module['id'] as String);
      _loadData();
    }
  }

  Future<void> _startOrResumeExam() async {
    final requiresToken =
        (widget.exam['access_token'] as String? ?? '').trim().isNotEmpty &&
            _attempt == null;
    final tokenCtrl = TextEditingController();
    final isStrict = widget.exam['is_strict_mode'] == true;

    if (isStrict && !ExamLockdownService.isFullscreenSupported) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Browser Anda tidak mendukung Fullscreen API yang diwajibkan untuk Strict Exam Mode.',
          ),
        ),
      );
      return;
    }

    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Persetujuan Aturan Ujian',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isStrict
                  ? '• Ujian ini berjalan dalam Strict Lockdown Mode.\n'
                      '• Dilarang keluar aplikasi, pindah tab, keluar layar penuh, atau mengambil screenshot.\n'
                      '• Akses modul materi akan dikunci otomatis selama ujian.\n'
                      '• Maksimal pelanggaran: ${widget.exam['max_violations'] ?? 3} kali.'
                  : '• Timer berjalan menggunakan waktu server dan jawaban disimpan otomatis.',
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.5, height: 1.5),
            ),
            if (requiresToken) ...[
              const SizedBox(height: 14),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(
                  labelText: 'Masukkan Token Akses Ujian',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Setuju & Mulai'),
          ),
        ],
      ),
    );

    if (agreed != true || !mounted) return;

    setState(() => _isStarting = true);
    try {
      final session = await ExamService.startExamSession(
        examId: widget.exam['id'] as String,
        token: requiresToken ? tokenCtrl.text.trim() : null,
      );
      if (!mounted) return;
      setState(() => _isStarting = false);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudentExamLockdownScreen(
            exam: widget.exam,
            initialSession: session,
            isPreview: false,
          ),
        ),
      );
      if (mounted) _loadData();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStarting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.exam['title'] as String? ?? 'Persiapan Ujian';
    final status = _attempt?['status'] as String?;

    return Scaffold(
      appBar: BlueGradientAppBar(title: title),
      body: BlueWhiteBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: status == 'submitted'
                        ? _buildSubmittedResultView()
                        : _buildPrepAndModulesView(),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildPrepAndModulesView() {
    final status = _attempt?['status'] as String?;
    final summary = computeModuleCompletionProgress(
      modules: _modules,
      completedModuleIds: _completedModuleIds,
    );
    final startAt = DateTime.parse(widget.exam['start_at']).toLocal();
    final endAt = DateTime.parse(widget.exam['end_at']).toLocal();
    final now = DateTime.now();
    final inWindow = !now.isBefore(startAt) && !now.isAfter(endAt);
    final fmt = DateFormat('dd MMM yyyy, HH:mm');

    final canStart = (status == 'in_progress') ||
        (status == null && inWindow && summary.allPrerequisitesCompleted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElegantCard(
          padding: const EdgeInsets.all(20),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: AppColors.heroGradient,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.shield_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.exam['title'] ?? 'Ujian',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Durasi ${widget.exam['duration_minutes']} mnt • KKM ${widget.exam['passing_score']}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Jadwal: ${fmt.format(startAt)} – ${fmt.format(endAt)}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              if ((widget.exam['description'] as String? ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  widget.exam['description'],
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        if (status == 'locked')
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.errorLight,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.error),
            ),
            child: const Column(
              children: [
                Icon(Icons.lock_rounded, color: AppColors.error, size: 44),
                SizedBox(height: 10),
                Text(
                  'Sesi Ujian Terkunci',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Terdeteksi pelanggaran keamanan melebihi batas. Modul diblokir dan sesi menunggu pembukaan kunci oleh Super Admin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.error),
                ),
              ],
            ),
          )
        else if (status == 'in_progress')
          ElegantCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(Icons.lock_clock_rounded, size: 42, color: AppColors.primaryBlue),
                const SizedBox(height: 10),
                const Text(
                  'Sesi Ujian Sedang Berjalan',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Akses modul materi dikunci sementara selama ujian berlangsung.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                GradientButton(
                  text: 'Lanjutkan Ujian',
                  icon: Icons.play_arrow_rounded,
                  isLoading: _isStarting,
                  onPressed: _startOrResumeExam,
                ),
              ],
            ),
          )
        else ...[
          // Modul Pembelajaran
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Modul Pembelajaran',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (_modules.isNotEmpty)
                Text(
                  '${summary.completedModules}/${summary.totalModules} Selesai',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryBlue,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_modules.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: summary.progressFraction,
                minHeight: 7,
                backgroundColor: AppColors.iceBlue,
                valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
              ),
            ),
            const SizedBox(height: 14),
            for (final m in _modules) ...[
              _buildModuleTile(m),
              const SizedBox(height: 10),
            ],
          ] else
            const ElegantCard(
              padding: EdgeInsets.all(18),
              child: Text(
                'Tidak ada modul prasyarat pada ujian ini.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 22),

          if (!summary.allPrerequisitesCompleted)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Selesaikan semua modul berlabel PRASYARAT terlebih dahulu untuk membuka tombol Mulai Ujian.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB45309),
                ),
              ),
            )
          else if (!inWindow)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                now.isBefore(startAt)
                    ? 'Ujian belum dibuka (mulai ${fmt.format(startAt)}).'
                    : 'Jadwal ujian telah berakhir.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (canStart)
            GradientButton(
              text: 'Mulai Ujian Sekarang',
              icon: Icons.lock_rounded,
              isLoading: _isStarting,
              onPressed: _startOrResumeExam,
            )
          else
            ElevatedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.lock_outline_rounded),
              label: const Text('Mulai Ujian Terkunci'),
            ),
        ],
      ],
    );
  }

  Widget _buildModuleTile(Map<String, dynamic> module) {
    final isDone = _completedModuleIds.contains(module['id']);
    final isPrereq = module['is_prerequisite'] == true;
    final type = module['content_type'] as String? ?? 'text';

    IconData icon = Icons.article_rounded;
    if (type == 'pdf') icon = Icons.picture_as_pdf_rounded;
    if (type == 'video') icon = Icons.ondemand_video_rounded;

    return ElegantCard(
      onTap: () => _openModuleViewer(module),
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDone ? AppColors.successLight : AppColors.iceBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isDone ? Icons.check_circle_rounded : icon,
              color: isDone ? AppColors.success : AppColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module['title'] ?? 'Modul',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${type.toUpperCase()}${isPrereq ? ' • Wajib Dibaca' : ' • Opsional'}',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: isPrereq && !isDone
                        ? const Color(0xFFB45309)
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.primaryBlue),
        ],
      ),
    );
  }

  Widget _buildSubmittedResultView() {
    final score = _attempt?['final_score'] as int?;
    final showScore = widget.exam['show_score_immediately'] == true;
    final kkm = (widget.exam['passing_score'] as num?)?.toInt() ?? 70;
    final ansMap = {
      for (final a in _submittedAnswers) a['question_id'] as String: a,
    };

    return Column(
      children: [
        ElegantCard(
          padding: const EdgeInsets.all(26),
          borderRadius: 24,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: score != null ? AppColors.successLight : AppColors.iceBlue,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  score != null ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
                  size: 56,
                  color: score != null ? AppColors.success : AppColors.primaryBlue,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ujian Telah Dikumpulkan',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              if (!showScore)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.iceBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Nilai disembunyikan hingga pengumuman resmi Super Admin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.primaryBlue),
                  ),
                )
              else if (score != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'NILAI AKHIR',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      Text(
                        '$score / 100',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        score >= kkm ? 'LULUS (KKM $kkm)' : 'DI BAWAH KKM ($kkm)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Menunggu koreksi Super Admin untuk soal esai.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (showScore && _questions.isNotEmpty) ...[
          const SizedBox(height: 20),
          for (int i = 0; i < _questions.length; i++)
            Builder(builder: (_) {
              final q = _questions[i];
              final ans = ansMap[q['id']];
              final ansVal = (ans?['answer_value'] as String?) ?? '';
              final isCorrect = ans?['is_correct'] == true;
              final isEssay = q['question_type'] == 'essay';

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
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                          ),
                          if (!isEssay && ans?['is_correct'] != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: isCorrect ? AppColors.successLight : AppColors.errorLight,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isCorrect ? 'Benar' : 'Salah',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isCorrect ? AppColors.success : AppColors.error,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ansVal.isEmpty ? 'Jawaban: (Kosong)' : 'Jawaban Anda: $ansVal',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }
}
