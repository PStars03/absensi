import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/exam_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/logout_button.dart';
import 'student_exam_prep.dart';

/// Halaman Daftar Ujian Peserta (Terletak tepat di samping Dashboard).
class StudentExamsScreen extends StatefulWidget {
  const StudentExamsScreen({super.key});

  @override
  State<StudentExamsScreen> createState() => _StudentExamsScreenState();
}

class _StudentExamsScreenState extends State<StudentExamsScreen> {
  static const int _currentNavIndex = 1;
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _exams = [];

  @override
  void initState() {
    super.initState();
    _loadExams();
  }

  Future<void> _loadExams() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final exams = await ExamService.getPublishedExamsForStudent();
      if (mounted) {
        setState(() {
          _exams = exams;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BlueGradientAppBar(
        title: 'Ujian & Modul Belajar',
        automaticallyImplyLeading: false,
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LogoutButton(onDarkBackground: true)),
          ),
        ],
      ),
      body: BlueWhiteBackground(
        child: RefreshIndicator(
          onRefresh: _loadExams,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 860;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 32 : 20,
                  vertical: 22,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1020),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildBanner(),
                        const SizedBox(height: 20),
                        if (_isLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 50),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_errorMessage != null)
                          ElegantCard(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              children: [
                                const Icon(Icons.info_outline_rounded, size: 40, color: AppColors.warning),
                                const SizedBox(height: 10),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _loadExams,
                                  child: const Text('Muat Ulang'),
                                ),
                              ],
                            ),
                          )
                        else if (_exams.isEmpty)
                          const ElegantCard(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.quiz_outlined, size: 48, color: AppColors.textTertiary),
                                  SizedBox(height: 10),
                                  Text(
                                    'Belum ada ujian yang dipublikasikan saat ini.',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (isDesktop)
                          LayoutBuilder(
                            builder: (ctx, c) {
                              const spacing = 16.0;
                              final tileW = (c.maxWidth - spacing) / 2;
                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: _exams
                                    .map((e) => SizedBox(width: tileW, child: _buildExamCard(e)))
                                    .toList(),
                              );
                            },
                          )
                        else
                          Column(
                            children: [
                              for (final e in _exams) ...[
                                _buildExamCard(e),
                                const SizedBox(height: 14),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _currentNavIndex,
        role: 'student',
        onTap: (i) => AppBottomNav.handleTap(
          context,
          role: 'student',
          index: i,
          currentIndex: _currentNavIndex,
        ),
      ),
    );
  }

  Widget _buildBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.shield_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Portal Ujian Terproteksi',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Pelajari modul prasyarat terlebih dahulu sebelum memulai sesi ujian.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExamCard(Map<String, dynamic> exam) {
    final attempt = exam['my_attempt'] as Map<String, dynamic>?;
    final attemptStatus = attempt?['status'] as String?;
    final score = attempt?['final_score'];
    final startAt = DateTime.parse(exam['start_at']).toLocal();
    final endAt = DateTime.parse(exam['end_at']).toLocal();
    final now = DateTime.now();
    final fmt = DateFormat('dd MMM yyyy, HH:mm');

    String statusLabel;
    Color statusColor;
    Color statusBg;

    if (attemptStatus == 'submitted') {
      statusLabel = score != null ? 'SELESAI • NILAI $score' : 'SELESAI (MENUNGGU NILAI)';
      statusColor = AppColors.success;
      statusBg = AppColors.successLight;
    } else if (attemptStatus == 'locked') {
      statusLabel = 'TERKUNCI';
      statusColor = AppColors.error;
      statusBg = AppColors.errorLight;
    } else if (attemptStatus == 'in_progress') {
      statusLabel = 'SEDANG BERLANGSUNG';
      statusColor = const Color(0xFFB45309);
      statusBg = AppColors.warningLight;
    } else if (now.isBefore(startAt)) {
      statusLabel = 'BELUM DIBUKA';
      statusColor = AppColors.textSecondary;
      statusBg = Colors.grey.shade200;
    } else if (now.isAfter(endAt)) {
      statusLabel = 'BERAKHIR';
      statusColor = AppColors.error;
      statusBg = AppColors.errorLight;
    } else {
      statusLabel = 'TERSEDIA';
      statusColor = AppColors.primaryBlue;
      statusBg = AppColors.iceBlue;
    }

    return ElegantCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => StudentExamPrepScreen(exam: exam)),
        );
        if (mounted) _loadExams();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
              const Spacer(),
              if (exam['is_strict_mode'] == true)
                const Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.primaryBlue),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            exam['title'] ?? 'Ujian',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if ((exam['subject_name'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              exam['subject_name'],
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryBlue,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Jadwal: ${fmt.format(startAt)} – ${fmt.format(endAt)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Durasi: ${exam['duration_minutes']} Menit • KKM: ${exam['passing_score']}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => StudentExamPrepScreen(exam: exam)),
                );
                if (mounted) _loadExams();
              },
              icon: Icon(
                attemptStatus == 'submitted'
                    ? Icons.assessment_outlined
                    : (attemptStatus == 'in_progress'
                        ? Icons.play_arrow_rounded
                        : Icons.menu_book_rounded),
                size: 18,
              ),
              label: Text(
                attemptStatus == 'submitted'
                    ? 'Lihat Hasil Ujian'
                    : (attemptStatus == 'in_progress'
                        ? 'Lanjutkan Ujian'
                        : 'Buka Modul & Ujian'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
