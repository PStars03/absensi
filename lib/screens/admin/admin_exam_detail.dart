import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/exam_service.dart';
import '../../services/exam_violation_alert_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/strict_exam_utils.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/exam_violation_alert_listener.dart';
import '../../widgets/stat_card.dart';
import '../student/student_exam_lockdown.dart';
import 'admin_exams.dart';

/// Detail & Kontrol Super Admin untuk satu paket ujian:
/// Tab Modul Materi, Tab Bank Soal, Tab Monitoring Sesi & Pelanggaran.
class AdminExamDetailScreen extends StatefulWidget {
  final String examId;

  const AdminExamDetailScreen({super.key, required this.examId});

  @override
  State<AdminExamDetailScreen> createState() => _AdminExamDetailScreenState();
}

class _AdminExamDetailScreenState extends State<AdminExamDetailScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _exam;
  List<Map<String, dynamic>> _modules = [];
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _attempts = [];
  List<Map<String, dynamic>> _auditLogs = [];
  final Set<String> _liveAlertAttemptIds = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        ExamService.getExamByIdAdmin(widget.examId),
        ExamService.getExamModulesAdmin(widget.examId),
        ExamService.getExamQuestionsAdmin(widget.examId),
        ExamService.getExamAttemptsMonitoring(widget.examId),
        ExamService.getExamAuditLogs(widget.examId),
      ]);
      if (mounted) {
        setState(() {
          _exam = results[0] as Map<String, dynamic>;
          _modules = results[1] as List<Map<String, dynamic>>;
          _questions = results[2] as List<Map<String, dynamic>>;
          _attempts = results[3] as List<Map<String, dynamic>>;
          _auditLogs = results[4] as List<Map<String, dynamic>>;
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

  Future<void> _openEditExam() async {
    if (_exam == null) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 680),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminExamFormSheet(existing: _exam),
    );
    if (saved == true && mounted) _loadAll();
  }

  Future<void> _onLiveViolation(ExamViolationAlert alert) async {
    if (!mounted) return;
    setState(() => _liveAlertAttemptIds.add(alert.attemptId));
    try {
      final attempts = await ExamService.getExamAttemptsMonitoring(widget.examId);
      if (mounted) {
        setState(() => _attempts = attempts);
      }
    } catch (_) {}
  }

  Future<void> _previewExam() async {
    if (_exam == null) return;
    try {
      final session = await ExamService.startExamSession(
        examId: widget.examId,
        isPreview: true,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudentExamLockdownScreen(
            exam: _exam!,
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
    final title = _exam?['title'] as String? ?? 'Kelola Ujian';
    final isStrict = _exam?['is_strict_mode'] == true;
    final subtitle = _exam == null
        ? null
        : '${isStrict ? 'Strict Mode' : 'Mode Reguler'} • ${_modules.length} Modul • ${_questions.length} Soal';

    return DefaultTabController(
      length: 3,
      child: ExamViolationAlertListener(
        examId: widget.examId,
        onAlert: _onLiveViolation,
        child: Scaffold(
          appBar: BlueGradientAppBar(
            title: title,
            subtitle: subtitle,
            actions: [
              if (_exam != null && _questions.isNotEmpty)
                IconButton(
                  onPressed: _previewExam,
                  icon: const Icon(Icons.play_circle_outline_rounded, color: Colors.white),
                  tooltip: 'Preview / Uji Coba Ujian',
                ),
              if (_exam != null)
                IconButton(
                  onPressed: _openEditExam,
                  icon: const Icon(Icons.settings_rounded, color: Colors.white),
                  tooltip: 'Pengaturan Ujian',
                ),
            ],
            bottom: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              indicatorWeight: 3,
              tabs: [
                Tab(text: 'Modul Materi'),
                Tab(text: 'Bank Soal'),
                Tab(text: 'Monitoring Sesi'),
              ],
            ),
          ),
          body: BlueWhiteBackground(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: TabBarView(
                        children: [
                          _buildModulesTab(),
                          _buildQuestionsTab(),
                          _buildMonitoringTab(),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // Tab 1: Modul Materi
  // ============================================================

  Widget _buildModulesTab() {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_mod',
        onPressed: () => _showModuleSheet(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Modul'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: _modules.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  ElegantCard(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        'Belum ada modul pembelajaran. Tambahkan modul teks, PDF (maks 10 MB), atau link video.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
                itemCount: _modules.length,
                itemBuilder: (context, index) {
                  final m = _modules[index];
                  final type = m['content_type'] as String? ?? 'text';
                  final isPrereq = m['is_prerequisite'] == true;
                  final isPub = m['is_published'] == true;

                  IconData icon = Icons.article_rounded;
                  Color iconColor = AppColors.primaryBlue;
                  if (type == 'pdf') {
                    icon = Icons.picture_as_pdf_rounded;
                    iconColor = AppColors.error;
                  } else if (type == 'video') {
                    icon = Icons.ondemand_video_rounded;
                    iconColor = const Color(0xFF7C3AED);
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ElegantCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: iconColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(icon, color: iconColor),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m['sort_order'] ?? index + 1}. ${m['title']}',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _pill(type.toUpperCase(), AppColors.iceBlue, AppColors.primaryBlue),
                                    if (isPrereq)
                                      _pill('PRASYARAT WAJIB', AppColors.warningLight, const Color(0xFFB45309)),
                                    if (!isPub)
                                      _pill('DRAFT', Colors.grey.shade200, AppColors.textSecondary),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _showModuleSheet(existing: m),
                            icon: const Icon(Icons.edit_outlined, color: AppColors.primaryBlue),
                          ),
                          IconButton(
                            onPressed: () async {
                              await ExamService.deleteExamModule(m['id'] as String);
                              if (mounted) _loadAll();
                            },
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _showModuleSheet({Map<String, dynamic>? existing}) async {
    final titleCtrl = TextEditingController(text: existing?['title'] ?? '');
    final bodyCtrl = TextEditingController(text: existing?['content_body'] ?? '');
    final urlCtrl = TextEditingController(text: existing?['file_url'] ?? '');
    final orderCtrl = TextEditingController(
      text: (existing?['sort_order'] ?? (_modules.length + 1)).toString(),
    );

    String type = existing?['content_type'] as String? ?? 'text';
    bool isPrereq = existing?['is_prerequisite'] ?? true;
    bool isPub = existing?['is_published'] ?? true;
    bool isUploading = false;
    bool isSaving = false;
    String? uploadedFileName;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existing == null ? 'Tambah Modul Materi' : 'Edit Modul Materi',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Judul Modul'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: type,
                          decoration: const InputDecoration(labelText: 'Format Konten'),
                          items: const [
                            DropdownMenuItem(value: 'text', child: Text('Teks Materi')),
                            DropdownMenuItem(value: 'pdf', child: Text('Dokumen PDF (Max 10MB)')),
                            DropdownMenuItem(value: 'video', child: Text('Tautan Video')),
                          ],
                          onChanged: (v) {
                            if (v != null) setStateModal(() => type = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: orderCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Urutan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (type == 'text')
                    TextField(
                      controller: bodyCtrl,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Isi Materi Pembelajaran',
                        alignLabelWithHint: true,
                      ),
                    )
                  else if (type == 'pdf') ...[
                    OutlinedButton.icon(
                      onPressed: isUploading
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final res = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['pdf'],
                                withData: true,
                              );
                              if (res == null || res.files.isEmpty) return;
                              final picked = res.files.single;
                              final bytes = picked.bytes;
                              if (bytes == null) {
                                messenger.showSnackBar(
                                  const SnackBar(content: Text('Gagal membaca file PDF')),
                                );
                                return;
                              }
                              setStateModal(() => isUploading = true);
                              try {
                                final publicUrl = await ExamService.uploadModuleFile(
                                  examId: widget.examId,
                                  fileName: picked.name,
                                  fileBytes: bytes,
                                );
                                setStateModal(() {
                                  urlCtrl.text = publicUrl;
                                  uploadedFileName = picked.name;
                                  isUploading = false;
                                });
                              } catch (e) {
                                setStateModal(() => isUploading = false);
                                messenger.showSnackBar(
                                  SnackBar(content: Text('Upload gagal: $e')),
                                );
                              }
                            },
                      icon: const Icon(Icons.upload_file_rounded),
                      label: Text(
                        isUploading
                            ? 'Mengunggah PDF...'
                            : (uploadedFileName ??
                                (urlCtrl.text.isNotEmpty
                                    ? 'PDF Terunggah (Klik untuk ganti)'
                                    : 'Pilih Dokumen PDF (Max 10 MB)')),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: urlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'URL PDF (Otomatis terisi atau tempel tautan)',
                      ),
                    ),
                  ] else
                    TextField(
                      controller: urlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'URL / Link Video Pembelajaran',
                        hintText: 'https://youtu.be/...',
                      ),
                    ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Wajib Dibaca (Prasyarat Ujian)',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Jika aktif, peserta tidak bisa memulai ujian sebelum modul ini selesai dibaca.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: isPrereq,
                    onChanged: (v) => setStateModal(() => isPrereq = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Publikasikan Modul', style: TextStyle(fontSize: 13.5)),
                    value: isPub,
                    onChanged: (v) => setStateModal(() => isPub = v),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: isSaving || isUploading
                        ? null
                        : () async {
                            if (titleCtrl.text.trim().isEmpty) return;
                            setStateModal(() => isSaving = true);
                            try {
                              await ExamService.upsertExamModule(
                                moduleId: existing?['id'] as String?,
                                examId: widget.examId,
                                title: titleCtrl.text.trim(),
                                contentType: type,
                                contentBody: type == 'text' ? bodyCtrl.text.trim() : null,
                                fileUrl: type == 'text' ? null : urlCtrl.text.trim(),
                                sortOrder: int.tryParse(orderCtrl.text.trim()) ?? 1,
                                isPrerequisite: isPrereq,
                                isPublished: isPub,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (mounted) _loadAll();
                            } catch (e) {
                              setStateModal(() => isSaving = false);
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Gagal menyimpan modul: $e')),
                              );
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Simpan Modul'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // Tab 2: Bank Soal
  // ============================================================

  Widget _buildQuestionsTab() {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_q',
        onPressed: () => _showQuestionSheet(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Soal'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: _questions.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  ElegantCard(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        'Belum ada soal di bank soal. Mendukung Pilihan Ganda, Pilihan Ganda Kompleks, Benar/Salah, dan Esai.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
                itemCount: _questions.length,
                itemBuilder: (context, index) {
                  final q = _questions[index];
                  final type = q['question_type'] as String? ?? 'multiple_choice';
                  final opts = (q['options_json'] as List<dynamic>? ?? [])
                      .map((e) => e.toString())
                      .toList();
                  final correct = q['correct_answer'] as String? ?? '';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ElegantCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _pill(
                                '${index + 1}. ${formatQuestionTypeLabel(type)}',
                                AppColors.iceBlue,
                                AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 8),
                              _pill(
                                '${q['score_weight'] ?? 10} Poin',
                                AppColors.successLight,
                                AppColors.success,
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () => _showQuestionSheet(existing: q),
                                icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primaryBlue),
                              ),
                              IconButton(
                                onPressed: () async {
                                  await ExamService.deleteExamQuestion(q['id'] as String);
                                  if (mounted) _loadAll();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            q['question_text'] ?? '',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (opts.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            ...opts.map((opt) {
                              final selectedKeys = correct
                                  .split('||')
                                  .map((e) => e.trim())
                                  .toSet();
                              final isRight = type == 'multiple_select'
                                  ? selectedKeys.contains(opt)
                                  : opt == correct;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 5),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                                        opt,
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
              ),
      ),
    );
  }

  Future<void> _showQuestionSheet({Map<String, dynamic>? existing}) async {
    final textCtrl = TextEditingController(text: existing?['question_text'] ?? '');
    final weightCtrl = TextEditingController(
      text: (existing?['score_weight'] ?? 10).toString(),
    );
    final orderCtrl = TextEditingController(
      text: (existing?['sort_order'] ?? (_questions.length + 1)).toString(),
    );

    String type = existing?['question_type'] as String? ?? 'multiple_choice';
    final existingOpts = (existing?['options_json'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final optionCtrls = List.generate(
      4,
      (i) => TextEditingController(text: i < existingOpts.length ? existingOpts[i] : ''),
    );

    final existingCorrect = existing?['correct_answer'] as String? ?? '';
    int singleCorrectIdx = 0;
    final multiCorrectIdx = <int>{0};
    bool trueFalseCorrect = existingCorrect.toLowerCase() != 'salah';

    if (type == 'multiple_choice' && existingOpts.isNotEmpty) {
      final idx = existingOpts.indexOf(existingCorrect);
      if (idx >= 0) singleCorrectIdx = idx;
    } else if (type == 'multiple_select' && existingOpts.isNotEmpty) {
      multiCorrectIdx.clear();
      final keys = existingCorrect.split('||').map((e) => e.trim()).toSet();
      for (int i = 0; i < existingOpts.length; i++) {
        if (keys.contains(existingOpts[i])) multiCorrectIdx.add(i);
      }
      if (multiCorrectIdx.isEmpty) multiCorrectIdx.add(0);
    }

    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 660),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    existing == null ? 'Tambah Soal Ujian' : 'Edit Soal Ujian',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: type,
                          decoration: const InputDecoration(labelText: 'Tipe Soal'),
                          items: const [
                            DropdownMenuItem(value: 'multiple_choice', child: Text('Pilihan Ganda')),
                            DropdownMenuItem(value: 'multiple_select', child: Text('Pilihan Ganda Kompleks')),
                            DropdownMenuItem(value: 'true_false', child: Text('Benar / Salah')),
                            DropdownMenuItem(value: 'essay', child: Text('Esai')),
                          ],
                          onChanged: (v) {
                            if (v != null) setStateModal(() => type = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: weightCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Bobot'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: orderCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Urut'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Pertanyaan',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (type == 'multiple_choice' || type == 'multiple_select') ...[
                    Text(
                      type == 'multiple_choice'
                          ? 'Pilihan Jawaban (ketuk huruf untuk pilih 1 kunci jawaban):'
                          : 'Pilihan Jawaban (ketuk huruf untuk pilih lebih dari 1 kunci jawaban):',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < 4; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                setStateModal(() {
                                  if (type == 'multiple_choice') {
                                    singleCorrectIdx = i;
                                  } else {
                                    if (multiCorrectIdx.contains(i) &&
                                        multiCorrectIdx.length > 1) {
                                      multiCorrectIdx.remove(i);
                                    } else {
                                      multiCorrectIdx.add(i);
                                    }
                                  }
                                });
                              },
                              child: Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: (type == 'multiple_choice'
                                          ? singleCorrectIdx == i
                                          : multiCorrectIdx.contains(i))
                                      ? AppColors.success
                                      : AppColors.iceBlue,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  ['A', 'B', 'C', 'D'][i],
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    color: (type == 'multiple_choice'
                                            ? singleCorrectIdx == i
                                            : multiCorrectIdx.contains(i))
                                        ? Colors.white
                                        : AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: optionCtrls[i],
                                decoration: InputDecoration(
                                  hintText: 'Opsi ${['A', 'B', 'C', 'D'][i]}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ] else if (type == 'true_false') ...[
                    const Text('Kunci Jawaban:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Benar')),
                            selected: trueFalseCorrect,
                            onSelected: (_) => setStateModal(() => trueFalseCorrect = true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Salah')),
                            selected: !trueFalseCorrect,
                            onSelected: (_) => setStateModal(() => trueFalseCorrect = false),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            if (textCtrl.text.trim().isEmpty) return;
                            List<String>? opts;
                            String? correct;

                            if (type == 'multiple_choice' || type == 'multiple_select') {
                              opts = optionCtrls.map((c) => c.text.trim()).toList();
                              if (opts.any((o) => o.isEmpty)) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('Semua 4 opsi wajib diisi')),
                                );
                                return;
                              }
                              if (type == 'multiple_choice') {
                                correct = opts[singleCorrectIdx];
                              } else {
                                correct = multiCorrectIdx
                                    .map((idx) => opts![idx])
                                    .join('||');
                              }
                            } else if (type == 'true_false') {
                              opts = ['Benar', 'Salah'];
                              correct = trueFalseCorrect ? 'Benar' : 'Salah';
                            }

                            setStateModal(() => isSaving = true);
                            try {
                              await ExamService.upsertExamQuestion(
                                questionId: existing?['id'] as String?,
                                examId: widget.examId,
                                questionType: type,
                                questionText: textCtrl.text.trim(),
                                options: opts,
                                correctAnswer: correct,
                                scoreWeight: int.tryParse(weightCtrl.text.trim()) ?? 10,
                                sortOrder: int.tryParse(orderCtrl.text.trim()) ?? 1,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (mounted) _loadAll();
                            } catch (e) {
                              setStateModal(() => isSaving = false);
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Gagal menyimpan soal: $e')),
                              );
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Simpan Soal'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // Tab 3: Monitoring Sesi & Intervensi Super Admin
  // ============================================================

  Widget _buildMonitoringTab() {
    final activeCount =
        _attempts.where((a) => a['status'] == 'in_progress').length;
    final lockedCount =
        _attempts.where((a) => a['status'] == 'locked').length;
    final submittedCount =
        _attempts.where((a) => a['status'] == 'submitted').length;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.pending_actions_rounded,
                  value: '$activeCount',
                  label: 'Mengerjakan',
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  icon: Icons.lock_rounded,
                  value: '$lockedCount',
                  label: 'Terkunci',
                  color: AppColors.error,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  icon: Icons.check_circle_rounded,
                  value: '$submittedCount',
                  label: 'Selesai',
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'LIVE • Pemantauan real-time aktif — pengawas diberi peringatan saat siswa keluar aplikasi',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_attempts.isEmpty)
            const ElegantCard(
              padding: EdgeInsets.all(28),
              child: Center(
                child: Text(
                  'Belum ada peserta yang memulai ujian ini.',
                  style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ..._attempts.map((att) {
              final profile = att['profiles'] as Map<String, dynamic>?;
              final name = profile?['full_name'] as String? ?? 'Peserta';
              final nisn = profile?['identity_number'] as String? ?? '-';
              final status = att['status'] as String? ?? 'in_progress';
              final violations = (att['violation_count'] as num?)?.toInt() ?? 0;
              final score = att['final_score'];
              final isNewLiveAlert = _liveAlertAttemptIds.contains(att['id']);

              Color statusColor = AppColors.primaryBlue;
              Color statusBg = AppColors.iceBlue;
              String statusLabel = 'MENGERJAKAN';
              if (status == 'locked') {
                statusColor = AppColors.error;
                statusBg = AppColors.errorLight;
                statusLabel = 'TERKUNCI';
              } else if (status == 'submitted') {
                statusColor = AppColors.success;
                statusBg = AppColors.successLight;
                statusLabel = score != null ? 'SELESAI • $score' : 'SELESAI (KOREKSI)';
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ElegantCard(
                  onTap: () => _showParticipantInterventionSheet(att),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.iceBlue,
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'P',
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
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                if (isNewLiveAlert)
                                  _pill(
                                    'PELANGGARAN BARU',
                                    AppColors.errorLight,
                                    AppColors.error,
                                  ),
                              ],
                            ),
                            Text(
                              'ID: $nisn • Pelanggaran: $violations',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: (violations > 0 || isNewLiveAlert)
                                    ? AppColors.error
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _pill(statusLabel, statusBg, statusColor),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ],
                  ),
                ),
              );
            }),
          if (_auditLogs.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Audit Trail Intervensi Super Admin',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ElegantCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: _auditLogs.take(10).map((log) {
                  final actor = log['profiles']?['full_name'] ?? 'Super Admin';
                  final action = log['action'] ?? '-';
                  final time = DateFormat('dd/MM HH:mm').format(
                    DateTime.parse(log['created_at']).toLocal(),
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        _pill(action, AppColors.iceBlue, AppColors.primaryBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$actor',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Text(
                          time,
                          style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showParticipantInterventionSheet(Map<String, dynamic> attempt) async {
    final attemptId = attempt['id'] as String;
    if (mounted && _liveAlertAttemptIds.remove(attemptId)) {
      setState(() {});
    }
    final name = attempt['profiles']?['full_name'] ?? 'Peserta';
    final status = attempt['status'] as String? ?? 'in_progress';
    final noteCtrl = TextEditingController(text: 'Kendala teknis terkonfirmasi');
    final scoreCtrl = TextEditingController(
      text: attempt['final_score']?.toString() ?? '',
    );

    final logsFuture = ExamService.getAttemptViolationLogs(attemptId);
    final answersFuture = ExamService.getAttemptAnswersAdmin(attemptId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 680),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Kontrol Sesi: $name',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Status: ${status.toUpperCase()} • Pelanggaran: ${attempt['violation_count'] ?? 0}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),

              // Tombol Intervensi Super Admin
              if (status == 'locked') ...[
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Alasan Unlock (Audit Log)',
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    await ExamService.unlockExamAttempt(
                      attemptId: attemptId,
                      note: noteCtrl.text.trim().isEmpty
                          ? 'Dibuka oleh Super Admin'
                          : noteCtrl.text.trim(),
                      extraMinutes: 5,
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (mounted) _loadAll();
                  },
                  icon: const Icon(Icons.lock_open_rounded),
                  label: const Text('Unlock Sesi (+5 Menit)'),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                ),
                const SizedBox(height: 10),
              ],
              if (status == 'in_progress') ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ExamService.extendExamAttemptTime(
                            attemptId: attemptId,
                            extraMinutes: 10,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (mounted) _loadAll();
                        },
                        icon: const Icon(Icons.more_time_rounded),
                        label: const Text('Tambah +10 Menit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await ExamService.forceSubmitExamAttempt(attemptId);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (mounted) _loadAll();
                        },
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Force Submit'),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Penilaian Akhir / Koreksi Esai
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: scoreCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nilai Akhir (0–100)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () async {
                      final parsed = int.tryParse(scoreCtrl.text.trim());
                      if (parsed == null || parsed < 0 || parsed > 100) return;
                      await ExamService.gradeExamAttempt(
                        attemptId: attemptId,
                        finalScore: parsed,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (mounted) _loadAll();
                    },
                    child: const Text('Simpan Nilai'),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Log Pelanggaran
              const Text(
                'Log Pelanggaran',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: logsFuture,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const LinearProgressIndicator();
                  }
                  final logs = snap.data!;
                  if (logs.isEmpty) {
                    return const Text(
                      'Tidak ada pelanggaran tercatat.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    );
                  }
                  return Column(
                    children: logs.map((l) {
                      final ts = DateFormat('dd/MM HH:mm:ss').format(
                        DateTime.parse(l['occurred_at']).toLocal(),
                      );
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.warning_rounded, color: AppColors.error, size: 18),
                        title: Text(
                          formatViolationTypeLabel(l['violation_type'] ?? ''),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '$ts • ${l['device_info'] ?? '-'}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Ringkasan Jawaban
              const Text(
                'Jawaban Peserta',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: answersFuture,
                builder: (context, snap) {
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final ansMap = {
                    for (final a in snap.data!) a['question_id'] as String: a,
                  };
                  return Column(
                    children: [
                      for (int i = 0; i < _questions.length; i++)
                        Builder(builder: (_) {
                          final q = _questions[i];
                          final a = ansMap[q['id']];
                          final val = (a?['answer_value'] as String?) ?? '';
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${i + 1}. ${q['question_text']}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  val.isEmpty ? '(Kosong)' : 'Jawaban: $val',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
