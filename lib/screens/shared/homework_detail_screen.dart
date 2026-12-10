import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/homework_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/student_filter_utils.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';

/// Layar Detail Tugas Harian / PR:
/// - Guru/Admin: lihat lampiran tugas, daftar pengumpulan vs belum mengumpulkan, buka file siswa, dan beri nilai (0-100 + feedback).
/// - Siswa: lihat instruksi & lampiran tugas, kumpulkan/perbarui jawaban + file, serta lihat nilai & catatan guru.
class HomeworkDetailScreen extends StatefulWidget {
  final Map<String, dynamic> homework;
  final String role; // 'admin' | 'teacher' | 'student'

  const HomeworkDetailScreen({
    super.key,
    required this.homework,
    required this.role,
  });

  @override
  State<HomeworkDetailScreen> createState() => _HomeworkDetailScreenState();
}

class _HomeworkDetailScreenState extends State<HomeworkDetailScreen> {
  bool _isLoading = true;
  bool _isSubmitting = false;

  // Staff state
  List<Map<String, dynamic>> _submissions = [];
  List<Map<String, dynamic>> _targetStudents = [];
  List<Map<String, dynamic>> _classes = [];

  // Student state
  Map<String, dynamic>? _mySubmission;
  final _answerCtrl = TextEditingController();
  String? _uploadedFileUrl;
  String? _uploadedFileName;
  bool _isUploadingFile = false;

  bool get _isStaff => widget.role == 'admin' || widget.role == 'teacher';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final hwId = widget.homework['id'] as String;
      if (_isStaff) {
        final results = await Future.wait([
          HomeworkService.getSubmissionsForHomework(hwId),
          SupabaseService.getProfilesByRole('student'),
          SupabaseService.getClasses(),
        ]);
        final subs = results[0];
        final allStudents = results[1];
        final classes = results[2];

        final targetType = widget.homework['target_type'] as String? ?? 'all';
        final targetLevel = widget.homework['target_level'] as String?;
        final targetClassId = widget.homework['target_class_id'] as String?;
        final targetStudentId = widget.homework['target_student_id'] as String?;

        final targeted = filterStudentsHierarchy(
          students: allStudents,
          classes: classes,
          selectedLevel: targetType == 'level' ? targetLevel : null,
          selectedClassId: targetType == 'class' ? targetClassId : null,
          selectedStudentId: targetType == 'student' ? targetStudentId : null,
        );

        if (mounted) {
          setState(() {
            _submissions = subs;
            _targetStudents = targeted;
            _classes = classes;
            _isLoading = false;
          });
        }
      } else {
        final sub = await HomeworkService.getMySubmission(hwId);
        if (mounted) {
          setState(() {
            _mySubmission = sub;
            if (sub != null) {
              _answerCtrl.text = (sub['answer_text'] as String?) ?? '';
              _uploadedFileUrl = sub['file_url'] as String?;
              _uploadedFileName = sub['file_name'] as String?;
            }
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat detail tugas: $e')),
        );
      }
    }
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _pickAndUploadStudentFile() async {
    final picked = await FilePicker.pickFiles(withData: true);
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membaca isi file yang dipilih')),
      );
      return;
    }

    setState(() => _isUploadingFile = true);
    try {
      final url = await HomeworkService.uploadAttachment(
        folder: 'submissions/${widget.homework['id']}',
        fileName: file.name,
        bytes: bytes,
      );
      if (mounted) {
        setState(() {
          _uploadedFileUrl = url;
          _uploadedFileName = file.name;
          _isUploadingFile = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingFile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah lampiran: $e')),
        );
      }
    }
  }

  Future<void> _submitStudentAnswer() async {
    final text = _answerCtrl.text.trim();
    if (text.isEmpty && (_uploadedFileUrl == null || _uploadedFileUrl!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi catatan jawaban atau lampirkan file terlebih dahulu'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await HomeworkService.submitHomework(
        homeworkId: widget.homework['id'] as String,
        answerText: text,
        fileUrl: _uploadedFileUrl,
        fileName: _uploadedFileName,
      );
      await _loadData();
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tugas berhasil dikumpulkan!'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengumpulkan tugas: $e')),
      );
    }
  }

  Future<void> _showGradeDialog(Map<String, dynamic> sub) async {
    final student = sub['student'] as Map<String, dynamic>?;
    final studentName = student?['full_name'] as String? ?? 'Siswa';
    final scoreCtrl = TextEditingController(
      text: sub['score']?.toString() ?? '',
    );
    final feedbackCtrl = TextEditingController(
      text: (sub['feedback'] as String?) ?? '',
    );
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(
            'Nilai Tugas • $studentName',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: scoreCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nilai (0 - 100)',
                  prefixIcon: Icon(Icons.grade_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feedbackCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan / Feedback Guru',
                  hintText: 'Contoh: Langkah pengerjaan sudah tepat!',
                  prefixIcon: Icon(Icons.comment_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final parsed = int.tryParse(scoreCtrl.text.trim());
                      if (parsed == null || parsed < 0 || parsed > 100) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Masukkan nilai angka 0 sampai 100'),
                          ),
                        );
                        return;
                      }
                      setStateDialog(() => saving = true);
                      try {
                        await HomeworkService.gradeSubmission(
                          submissionId: sub['id'] as String,
                          score: parsed,
                          feedback: feedbackCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx, true);
                      } catch (e) {
                        setStateDialog(() => saving = false);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal menyimpan nilai: $e')),
                        );
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Simpan Nilai'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nilai dan catatan berhasil disimpan'),
          backgroundColor: AppColors.success,
        ),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hw = widget.homework;
    final title = hw['title'] as String? ?? 'Tugas / PR';
    final subjectName = hw['subject_name'] as String?;

    return Scaffold(
      appBar: BlueGradientAppBar(
        title: title,
        subtitle: subjectName != null && subjectName.isNotEmpty
            ? '$subjectName • ${HomeworkService.describeTarget(hw)}'
            : HomeworkService.describeTarget(hw),
      ),
      body: BlueWhiteBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHomeworkInfoCard(),
                          const SizedBox(height: 18),
                          if (_isStaff)
                            _buildStaffSubmissionsSection()
                          else
                            _buildStudentSubmissionSection(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHomeworkInfoCard() {
    final hw = widget.homework;
    final description = hw['description'] as String?;
    final attachmentUrl = hw['attachment_url'] as String?;
    final attachmentName = hw['attachment_name'] as String?;
    final creatorName =
        (hw['creator'] is Map ? hw['creator']['full_name'] : null) as String? ??
            'Guru / Admin';
    final dueAt = DateTime.tryParse(hw['due_at'] as String? ?? '')?.toLocal();
    final isPastDue = dueAt != null && DateTime.now().isAfter(dueAt);

    return ElegantCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _badge(
                HomeworkService.describeTarget(hw),
                AppColors.iceBlue,
                AppColors.primaryBlue,
              ),
              if (dueAt != null)
                _badge(
                  'Batas: ${DateFormat('dd MMM yyyy • HH:mm').format(dueAt)}',
                  isPastDue ? AppColors.errorLight : AppColors.warningLight,
                  isPastDue ? AppColors.error : AppColors.warning,
                ),
              _badge(
                'Dari: $creatorName',
                Colors.grey.shade100,
                AppColors.textSecondary,
              ),
            ],
          ),
          if (description != null && description.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              description,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (attachmentUrl != null && attachmentUrl.isNotEmpty) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => _openExternalUrl(attachmentUrl),
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(
                attachmentName != null && attachmentName.isNotEmpty
                    ? 'Buka Lampiran: $attachmentName'
                    : 'Buka File Lampiran Tugas',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStaffSubmissionsSection() {
    final submittedStudentIds =
        _submissions.map((s) => s['student_id'] as String?).toSet();
    final missingStudents = _targetStudents
        .where((st) => !submittedStudentIds.contains(st['id']))
        .toList();
    final gradedCount = _submissions.where((s) => s['score'] != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Pengumpulan Siswa (${_submissions.length}/${_targetStudents.length} • $gradedCount dinilai)',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_submissions.isEmpty)
          const ElegantCard(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Belum ada siswa yang mengumpulkan tugas ini.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          )
        else
          ..._submissions.map((sub) {
            final st = sub['student'] as Map<String, dynamic>?;
            final name = st?['full_name'] as String? ?? 'Siswa';
            final cls = st?['classes'] is Map
                ? st!['classes']['name'] as String?
                : st?['class_name'] as String?;
            final submittedAt =
                DateTime.tryParse(sub['submitted_at'] as String? ?? '')
                    ?.toLocal();
            final score = sub['score'];
            final feedback = sub['feedback'] as String?;
            final answerText = sub['answer_text'] as String?;
            final fileUrl = sub['file_url'] as String?;
            final fileName = sub['file_name'] as String?;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ElegantCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.iceBlue,
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'S',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                '${cls ?? '-'} • ${submittedAt != null ? DateFormat('dd MMM HH:mm').format(submittedAt) : '-'}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _badge(
                          score != null ? 'Nilai: $score' : 'Belum Dinilai',
                          score != null
                              ? AppColors.successLight
                              : AppColors.warningLight,
                          score != null ? AppColors.success : AppColors.warning,
                        ),
                      ],
                    ),
                    if (answerText != null && answerText.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          answerText,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                    if (feedback != null && feedback.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Catatan Guru: $feedback',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.primaryBlue,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (fileUrl != null && fileUrl.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _openExternalUrl(fileUrl),
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: Text(
                              fileName != null && fileName.isNotEmpty
                                  ? fileName
                                  : 'Buka File Jawaban',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ElevatedButton.icon(
                          onPressed: () => _showGradeDialog(sub),
                          icon: const Icon(Icons.rate_review_rounded, size: 18),
                          label: Text(score != null ? 'Ubah Nilai' : 'Beri Nilai'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        if (missingStudents.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Belum Mengumpulkan (${missingStudents.length})',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ElegantCard(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: missingStudents.map((st) {
                final name = st['full_name'] as String? ?? 'Siswa';
                final lvl = resolveStudentLevel(st, classes: _classes);
                final clsName = st['classes'] is Map
                    ? st['classes']['name']
                    : st['class_name'];
                return Chip(
                  avatar: const Icon(
                    Icons.hourglass_empty_rounded,
                    size: 15,
                    color: AppColors.warning,
                  ),
                  label: Text(
                    clsName != null
                        ? '$name ($clsName${lvl != null ? ' • Tkt $lvl' : ''})'
                        : name,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 12),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStudentSubmissionSection() {
    final sub = _mySubmission;
    final score = sub?['score'];
    final feedback = sub?['feedback'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sub != null && score != null) ...[
          ElegantCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.successLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      '$score',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Hasil Penilaian Guru',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        feedback != null && feedback.trim().isNotEmpty
                            ? feedback
                            : 'Tidak ada catatan tambahan.',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        ElegantCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sub != null ? 'Jawaban Anda (Terkumpul)' : 'Kumpulkan Tugas',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (sub != null)
                    _badge(
                      score != null ? 'Sudah Dinilai' : 'Menunggu Penilaian',
                      score != null
                          ? AppColors.successLight
                          : AppColors.iceBlue,
                      score != null ? AppColors.success : AppColors.primaryBlue,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _answerCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Catatan / Jawaban Teks',
                  hintText: 'Tulis jawaban atau keterangan tambahan...',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploadingFile ? null : _pickAndUploadStudentFile,
                      icon: _isUploadingFile
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_rounded),
                      label: Text(
                        _uploadedFileName != null
                            ? 'File: $_uploadedFileName'
                            : 'Lampirkan File Jawaban (PDF/Doc/Gambar)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (_uploadedFileUrl != null && _uploadedFileUrl!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Lihat File Terunggah',
                      onPressed: () => _openExternalUrl(_uploadedFileUrl!),
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              GradientButton(
                text: _isSubmitting
                    ? 'Mengirim...'
                    : (sub != null ? 'Perbarui Pengumpulan' : 'Kumpulkan Tugas'),
                icon: Icons.send_rounded,
                isLoading: _isSubmitting,
                onPressed: (_isSubmitting || _isUploadingFile)
                    ? () {}
                    : _submitStudentAnswer,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
