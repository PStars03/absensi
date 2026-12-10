import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/exam_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/exam_violation_alert_listener.dart';
import '../../widgets/logout_button.dart';
import '../../widgets/stat_card.dart';
import '../student/student_exam_lockdown.dart';
import 'admin_exam_detail.dart';

/// Halaman Manajemen Paket Ujian & Modul Terproteksi (Eksklusif Super Admin).
class AdminExamsScreen extends StatefulWidget {
  const AdminExamsScreen({super.key});

  @override
  State<AdminExamsScreen> createState() => _AdminExamsScreenState();
}

class _AdminExamsScreenState extends State<AdminExamsScreen> {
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
      final exams = await ExamService.getAllExamsAdmin();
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

  Future<void> _openExamForm({Map<String, dynamic>? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 680),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminExamFormSheet(existing: existing),
    );
    if (saved == true && mounted) {
      _loadExams();
    }
  }

  Future<void> _confirmDeleteExam(Map<String, dynamic> exam) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Paket Ujian',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Yakin menghapus "${exam['title']}"? Seluruh modul, soal, dan riwayat peserta pada ujian ini akan ikut terhapus.',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ExamService.deleteExam(exam['id'] as String);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Paket ujian berhasil dihapus')),
        );
        _loadExams();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus: $e')),
        );
      }
    }
  }

  Future<void> _openPreview(Map<String, dynamic> exam) async {
    try {
      final session = await ExamService.startExamSession(
        examId: exam['id'] as String,
        isPreview: true,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudentExamLockdownScreen(
            exam: exam,
            initialSession: session,
            isPreview: true,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka preview: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalExams = _exams.length;
    final publishedCount =
        _exams.where((e) => e['is_published'] == true).length;
    final strictCount =
        _exams.where((e) => e['is_strict_mode'] == true).length;
    final draftCount = totalExams - publishedCount;

    return ExamViolationAlertListener(
      child: Scaffold(
        body: BlueWhiteBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final isDesktop = width >= 900;
              final isTablet = width >= 640;

              return RefreshIndicator(
                onRefresh: _loadExams,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 32 : 20,
                    vertical: 22,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeroHeader(isTablet),
                          const SizedBox(height: 20),
                          _buildStatsRow(
                            isTablet,
                            totalExams,
                            publishedCount,
                            strictCount,
                            draftCount,
                          ),
                          const SizedBox(height: 24),
                          if (_isLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 60),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (_errorMessage != null)
                            _buildErrorBanner()
                          else if (_exams.isEmpty)
                            _buildEmptyState()
                          else
                            _buildExamsGrid(isDesktop),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openExamForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Buat Ujian',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
      ),
        bottomNavigationBar: AppBottomNav(
          currentIndex: _currentNavIndex,
          role: 'admin',
          onTap: (i) => AppBottomNav.handleTap(
            context,
            role: 'admin',
            index: i,
            currentIndex: _currentNavIndex,
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(bool isTablet) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBlue.withValues(alpha: 0.24),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -35,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isTablet ? 24 : 18),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.shield_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'STRICT EXAM MODE • EKSKLUSIF SUPER ADMIN',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Manajemen Ujian & Modul',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: isTablet ? 22 : 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Kelola materi prasyarat, bank soal, token, lockdown & monitoring',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _loadExams,
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  if (LogoutButton.isWebOrDesktop) ...[
                    const SizedBox(width: 8),
                    const LogoutButton(onDarkBackground: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(
    bool isTablet,
    int total,
    int published,
    int strict,
    int draft,
  ) {
    final cards = [
      StatCard(
        icon: Icons.quiz_rounded,
        value: '$total',
        label: 'Total Paket',
        color: AppColors.primaryBlue,
      ),
      StatCard(
        icon: Icons.public_rounded,
        value: '$published',
        label: 'Dipublikasi',
        color: AppColors.success,
      ),
      StatCard(
        icon: Icons.lock_rounded,
        value: '$strict',
        label: 'Strict Mode',
        color: const Color(0xFF4F46E5),
      ),
      StatCard(
        icon: Icons.edit_note_rounded,
        value: '$draft',
        label: 'Draft',
        color: const Color(0xFFD97706),
      ),
    ];

    if (isTablet) {
      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 14),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 12),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    return ElegantCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const Icon(Icons.warning_amber_rounded, size: 42, color: AppColors.warning),
          const SizedBox(height: 10),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _loadExams,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba Muat Ulang'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return ElegantCard(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
      child: Center(
        child: Column(
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 56,
              color: AppColors.primaryBlue,
            ),
            const SizedBox(height: 14),
            const Text(
              'Belum Ada Paket Ujian',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Buat paket ujian pertama Anda, tambahkan modul prasyarat, soal, dan aktifkan Strict Lockdown Mode.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => _openExamForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Buat Paket Ujian Baru'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExamsGrid(bool isDesktop) {
    if (!isDesktop) {
      return Column(
        children: [
          for (final exam in _exams) ...[
            _buildExamCard(exam),
            const SizedBox(height: 14),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final tileWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: _exams.map((exam) {
            return SizedBox(width: tileWidth, child: _buildExamCard(exam));
          }).toList(),
        );
      },
    );
  }

  Widget _buildExamCard(Map<String, dynamic> exam) {
    final isPublished = exam['is_published'] == true;
    final isStrict = exam['is_strict_mode'] == true;
    final moduleCount = (exam['exam_modules'] as List<dynamic>? ?? []).length;
    final questionCount = (exam['exam_questions'] as List<dynamic>? ?? []).length;
    final attemptCount = (exam['exam_attempts'] as List<dynamic>? ?? []).length;
    final startAt = DateTime.parse(exam['start_at']).toLocal();
    final endAt = DateTime.parse(exam['end_at']).toLocal();
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');
    final token = exam['access_token'] as String?;

    return ElegantCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 22,
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminExamDetailScreen(examId: exam['id'] as String),
          ),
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
                  color: isPublished ? AppColors.successLight : AppColors.warningLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isPublished ? 'TERBIT' : 'DRAFT',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isPublished ? AppColors.success : const Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isStrict)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.iceBlue,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_rounded, size: 12, color: AppColors.primaryBlue),
                      const SizedBox(width: 4),
                      Text(
                        'Strict • Maks ${exam['max_violations'] ?? 3}x',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
              IconButton(
                onPressed: () => _openExamForm(existing: exam),
                icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primaryBlue),
                tooltip: 'Edit Pengaturan',
              ),
              IconButton(
                onPressed: () => _confirmDeleteExam(exam),
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error),
                tooltip: 'Hapus',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            exam['title'] ?? 'Ujian',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 17,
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
            'Jadwal: ${dateFmt.format(startAt)} – ${dateFmt.format(endAt)}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Durasi ${exam['duration_minutes']} mnt • KKM ${exam['passing_score']}'
            '${(token != null && token.isNotEmpty) ? ' • Token: $token' : ''}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _miniMetricChip(Icons.menu_book_rounded, '$moduleCount Modul'),
              _miniMetricChip(Icons.help_outline_rounded, '$questionCount Soal'),
              _miniMetricChip(Icons.people_outline_rounded, '$attemptCount Peserta'),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: questionCount > 0 ? () => _openPreview(exam) : null,
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Preview', style: TextStyle(fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AdminExamDetailScreen(examId: exam['id'] as String),
                      ),
                    );
                    if (mounted) _loadExams();
                  },
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text('Kelola & Monitor', style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniMetricChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryBlue),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet form Create / Edit konfigurasi ujian & keamanan.
class AdminExamFormSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;

  const AdminExamFormSheet({super.key, this.existing});

  @override
  State<AdminExamFormSheet> createState() => _AdminExamFormSheetState();
}

class _AdminExamFormSheetState extends State<AdminExamFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _passingCtrl;
  late final TextEditingController _tokenCtrl;

  late DateTime _startAt;
  late DateTime _endAt;
  late bool _isStrictMode;
  late int _maxViolations;
  late String _violationAction;
  late bool _shuffleQuestions;
  late bool _shuffleOptions;
  late bool _showScoreImmediately;
  late bool _isPublished;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _titleCtrl = TextEditingController(text: ex?['title'] ?? '');
    _subjectCtrl = TextEditingController(text: ex?['subject_name'] ?? '');
    _descCtrl = TextEditingController(text: ex?['description'] ?? '');
    _durationCtrl = TextEditingController(
      text: (ex?['duration_minutes'] ?? 60).toString(),
    );
    _passingCtrl = TextEditingController(
      text: (ex?['passing_score'] ?? 70).toString(),
    );
    _tokenCtrl = TextEditingController(text: ex?['access_token'] ?? '');

    final now = DateTime.now();
    _startAt = ex != null
        ? DateTime.parse(ex['start_at']).toLocal()
        : now;
    _endAt = ex != null
        ? DateTime.parse(ex['end_at']).toLocal()
        : now.add(const Duration(days: 7));

    _isStrictMode = ex?['is_strict_mode'] ?? true;
    _maxViolations = (ex?['max_violations'] as num?)?.toInt() ?? 3;
    _violationAction = ex?['violation_action'] as String? ?? 'lock';
    _shuffleQuestions = ex?['shuffle_questions'] ?? false;
    _shuffleOptions = ex?['shuffle_options'] ?? false;
    _showScoreImmediately = ex?['show_score_immediately'] ?? true;
    _isPublished = ex?['is_published'] ?? false;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _durationCtrl.dispose();
    _passingCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = isStart ? _startAt : _endAt;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return;
    setState(() {
      final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      if (isStart) {
        _startAt = combined;
      } else {
        _endAt = combined;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_endAt.isAfter(_startAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waktu selesai harus setelah waktu mulai')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ExamService.upsertExam(
        examId: widget.existing?['id'] as String?,
        title: _titleCtrl.text.trim(),
        subjectName: _subjectCtrl.text.trim().isEmpty ? null : _subjectCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        startAt: _startAt,
        endAt: _endAt,
        durationMinutes: int.tryParse(_durationCtrl.text.trim()) ?? 60,
        passingScore: int.tryParse(_passingCtrl.text.trim()) ?? 70,
        accessToken: _tokenCtrl.text.trim(),
        isStrictMode: _isStrictMode,
        maxViolations: _maxViolations,
        violationAction: _violationAction,
        shuffleQuestions: _shuffleQuestions,
        shuffleOptions: _shuffleOptions,
        showScoreImmediately: _showScoreImmediately,
        isPublished: _isPublished,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan ujian: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd MMM yyyy, HH:mm');
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.existing == null ? 'Buat Paket Ujian Baru' : 'Edit Pengaturan Ujian',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Judul Ujian',
                  prefixIcon: Icon(Icons.quiz_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Judul wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subjectCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mata Pelajaran / Topik (Opsional)',
                  prefixIcon: Icon(Icons.book_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi / Aturan Singkat',
                  prefixIcon: Icon(Icons.description_outlined),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDateTime(isStart: true),
                      icon: const Icon(Icons.play_circle_outline, size: 17),
                      label: Text('Mulai:\n${fmt.format(_startAt)}',
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDateTime(isStart: false),
                      icon: const Icon(Icons.stop_circle_outlined, size: 17),
                      label: Text('Selesai:\n${fmt.format(_endAt)}',
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Durasi (Menit)',
                        prefixIcon: Icon(Icons.timer_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _passingCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'KKM (0–100)',
                        prefixIcon: Icon(Icons.grade_outlined),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tokenCtrl,
                decoration: const InputDecoration(
                  labelText: 'Kode Token Akses (Opsional)',
                  hintText: 'Kosongkan jika tanpa token',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.iceBlue,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Strict Lockdown Mode',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Kunci layar penuh, blokir pindah aplikasi/tab, dan blokir modul materi selama ujian.',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      value: _isStrictMode,
                      onChanged: (v) => setState(() => _isStrictMode = v),
                    ),
                    if (_isStrictMode) ...[
                      const Divider(color: AppColors.cardBorder),
                      DropdownButtonFormField<int>(
                        initialValue: _maxViolations,
                        decoration: const InputDecoration(
                          labelText: 'Batas Maksimal Pelanggaran',
                        ),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('0 (Zero Tolerance — Langsung Tindak)')),
                          DropdownMenuItem(value: 1, child: Text('1 kali peringatan')),
                          DropdownMenuItem(value: 2, child: Text('2 kali peringatan')),
                          DropdownMenuItem(value: 3, child: Text('3 kali peringatan')),
                          DropdownMenuItem(value: 5, child: Text('5 kali peringatan')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _maxViolations = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _violationAction,
                        decoration: const InputDecoration(
                          labelText: 'Aksi Jika Melebihi Batas',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'lock',
                            child: Text('Kunci Sesi (Menunggu Unlock Super Admin)'),
                          ),
                          DropdownMenuItem(
                            value: 'auto_submit',
                            child: Text('Auto-Submit Jawaban Otomatis'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _violationAction = v);
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                title: const Text('Acak Urutan Soal', style: TextStyle(fontSize: 13.5)),
                value: _shuffleQuestions,
                onChanged: (v) => setState(() => _shuffleQuestions = v),
              ),
              SwitchListTile(
                title: const Text('Acak Pilihan Jawaban', style: TextStyle(fontSize: 13.5)),
                value: _shuffleOptions,
                onChanged: (v) => setState(() => _shuffleOptions = v),
              ),
              SwitchListTile(
                title: const Text('Tampilkan Nilai Langsung Setelah Submit', style: TextStyle(fontSize: 13.5)),
                value: _showScoreImmediately,
                onChanged: (v) => setState(() => _showScoreImmediately = v),
              ),
              SwitchListTile(
                title: const Text('Publikasikan Ujian ke Peserta', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                value: _isPublished,
                onChanged: (v) => setState(() => _isPublished = v),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Simpan Konfigurasi Ujian'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
