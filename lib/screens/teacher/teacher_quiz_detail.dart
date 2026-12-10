import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/stat_card.dart';

class TeacherQuizDetailScreen extends StatefulWidget {
  final Map<String, dynamic> quiz;

  const TeacherQuizDetailScreen({super.key, required this.quiz});

  @override
  State<TeacherQuizDetailScreen> createState() => _TeacherQuizDetailScreenState();
}

class _TeacherQuizDetailScreenState extends State<TeacherQuizDetailScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _submissions = [];
  List<Map<String, dynamic>> _questions = [];

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        SupabaseService.getQuizSubmissions(widget.quiz['id']),
        SupabaseService.getQuizQuestions(widget.quiz['id']),
      ]);
      if (mounted) {
        setState(() {
          _submissions = results[0];
          _questions = results[1];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data ujian: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.quiz['title'] as String? ?? 'Detail Ujian';
    final duration = widget.quiz['duration_minutes'] ?? 60;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: BlueGradientAppBar(
          title: title,
          subtitle: 'Durasi $duration Menit • ${_questions.length} Soal',
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            tabs: [
              Tab(text: 'Hasil Siswa'),
              Tab(text: 'Daftar Soal'),
            ],
          ),
        ),
        body: BlueWhiteBackground(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: TabBarView(
                      children: [
                        _buildSubmissionsTab(),
                        _buildQuestionsTab(),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSubmissionsTab() {
    final gradedCount = _submissions.where((s) => s['score'] != null).length;
    final avgScore = gradedCount == 0
        ? '-'
        : (_submissions
                    .where((s) => s['score'] != null)
                    .fold<int>(0, (sum, s) => sum + ((s['score'] as num).toInt())) /
                gradedCount)
            .toStringAsFixed(1);

    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.people_rounded,
                  value: '${_submissions.length}',
                  label: 'Mengumpulkan',
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  icon: Icons.check_circle_rounded,
                  value: '$gradedCount',
                  label: 'Sudah Dinilai',
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  icon: Icons.analytics_rounded,
                  value: avgScore,
                  label: 'Rata-rata',
                  color: const Color(0xFF4F46E5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_submissions.isEmpty)
            const ElegantCard(
              padding: EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              child: Center(
                child: Text(
                  'Belum ada siswa yang mengumpulkan ujian ini.',
                  style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ..._submissions.map((sub) {
              final studentName =
                  sub['students']?['profiles']?['full_name'] ?? 'Siswa';
              final isGraded = sub['score'] != null;
              final submittedAt = sub['submitted_at'] != null
                  ? DateFormat('dd MMM yyyy, HH:mm')
                      .format(DateTime.parse(sub['submitted_at']).toLocal())
                  : '-';

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ElegantCard(
                  onTap: () => _showGradingSheet(sub),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.iceBlue,
                        child: Text(
                          studentName.isNotEmpty ? studentName[0].toUpperCase() : 'S',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              studentName,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Dikumpulkan: $submittedAt',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isGraded ? AppColors.successLight : AppColors.warningLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isGraded ? 'Nilai: ${sub['score']}' : 'Perlu Koreksi',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isGraded
                                ? AppColors.success
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildQuestionsTab() {
    if (_questions.isEmpty) {
      return const Center(
        child: Text('Belum ada soal pada ujian ini.', style: TextStyle(fontFamily: 'Poppins')),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _questions.length,
      itemBuilder: (context, index) {
        final q = _questions[index];
        final isMc = q['question_type'] == 'multiple_choice';
        final options = (q['options'] as List<dynamic>?) ?? [];
        final correct = q['correct_answer'] as String?;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: ElegantCard(
            padding: const EdgeInsets.all(18),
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
                        '${index + 1}. ${isMc ? 'Pilihan Ganda' : 'Esai'}',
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
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  q['question_text'] ?? '',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (isMc && options.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...options.map((opt) {
                    final optStr = opt.toString();
                    final isRight = optStr == correct;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isRight ? AppColors.successLight : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isRight ? AppColors.success : AppColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isRight ? Icons.check_circle_rounded : Icons.circle_outlined,
                            size: 16,
                            color: isRight ? AppColors.success : AppColors.textTertiary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              optStr,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: isRight ? FontWeight.w600 : FontWeight.w400,
                                color: isRight ? AppColors.success : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showGradingSheet(Map<String, dynamic> submission) {
    final answers = List<Map<String, dynamic>>.from(
      submission['quiz_answers'] as List<dynamic>? ?? [],
    );
    final answerByQuestionId = {
      for (final a in answers) a['question_id'] as String: a,
    };

    int mcEarned = 0;
    int mcTotal = 0;
    int totalPossible = 0;
    for (final q in _questions) {
      final pts = (q['points'] as num?)?.toInt() ?? 10;
      totalPossible += pts;
      if (q['question_type'] == 'multiple_choice') {
        mcTotal += pts;
        final ans = answerByQuestionId[q['id']];
        if (ans != null && ans['is_correct'] == true) {
          mcEarned += (ans['points_awarded'] as num?)?.toInt() ?? pts;
        }
      }
    }

    final initialScore = submission['score']?.toString() ??
        (totalPossible > 0 && mcTotal > 0
            ? ((mcEarned / totalPossible) * 100).round().toString()
            : '');
    final scoreCtrl = TextEditingController(text: initialScore);
    bool isSaving = false;
    final studentName =
        submission['students']?['profiles']?['full_name'] ?? 'Siswa';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 680),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateModal) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Koreksi Ujian: $studentName',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (mcTotal > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.iceBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Skor Pilihan Ganda Otomatis: $mcEarned / $mcTotal poin (Total bobot ujian: $totalPossible poin)',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  for (int i = 0; i < _questions.length; i++) ...[
                    Builder(builder: (_) {
                      final q = _questions[i];
                      final ans = answerByQuestionId[q['id']];
                      final ansText = (ans?['answer_text'] as String?) ?? '';
                      final isMc = q['question_type'] == 'multiple_choice';
                      final isCorrect = ans?['is_correct'] == true;

                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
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
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                if (isMc)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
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
                            const SizedBox(height: 6),
                            Text(
                              ansText.isEmpty ? '(Tidak dijawab)' : 'Jawaban: $ansText',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                color: ansText.isEmpty
                                    ? AppColors.textTertiary
                                    : AppColors.textPrimary,
                              ),
                            ),
                            if (isMc && !isCorrect) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Kunci: ${q['correct_answer'] ?? '-'}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: scoreCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nilai Akhir (0–100)',
                      prefixIcon: Icon(Icons.grade_outlined),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final parsed = int.tryParse(scoreCtrl.text.trim());
                              if (parsed == null || parsed < 0 || parsed > 100) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Masukkan nilai antara 0 sampai 100'),
                                  ),
                                );
                                return;
                              }
                              setStateModal(() => isSaving = true);
                              try {
                                await SupabaseService.gradeQuizSubmission(
                                  submissionId: submission['id'],
                                  score: parsed,
                                );
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Nilai berhasil disimpan'),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                                _fetchData();
                              } catch (e) {
                                setStateModal(() => isSaving = false);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Gagal menyimpan nilai: $e')),
                                );
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Simpan Nilai Akhir'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
