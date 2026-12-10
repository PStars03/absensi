import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';

class _QuestionDraft {
  final TextEditingController textCtrl = TextEditingController();
  final TextEditingController pointsCtrl = TextEditingController(text: '10');
  final List<TextEditingController> optionCtrls = List.generate(
    4,
    (_) => TextEditingController(),
  );
  String type = 'multiple_choice'; // 'multiple_choice' or 'essay'
  int correctOptionIndex = 0;

  void dispose() {
    textCtrl.dispose();
    pointsCtrl.dispose();
    for (final c in optionCtrls) {
      c.dispose();
    }
  }
}

/// Halaman bagi Guru untuk membuat Ujian / Kuis baru (Pilihan Ganda & Esai).
class TeacherCreateQuizScreen extends StatefulWidget {
  final String scheduleId;

  const TeacherCreateQuizScreen({super.key, required this.scheduleId});

  @override
  State<TeacherCreateQuizScreen> createState() => _TeacherCreateQuizScreenState();
}

class _TeacherCreateQuizScreenState extends State<TeacherCreateQuizScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '60');

  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  bool _isSaving = false;

  final List<_QuestionDraft> _questions = [_QuestionDraft()];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _durationCtrl.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  void _addQuestion(String type) {
    setState(() {
      final draft = _QuestionDraft()..type = type;
      _questions.add(draft);
    });
  }

  void _removeQuestion(int index) {
    if (_questions.length <= 1) return;
    setState(() {
      _questions[index].dispose();
      _questions.removeAt(index);
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date != null) setState(() => _dueDate = date);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? const TimeOfDay(hour: 23, minute: 59),
    );
    if (time != null) setState(() => _dueTime = time);
  }

  Future<void> _saveQuiz() async {
    if (!_formKey.currentState!.validate()) return;

    if (_dueDate == null || _dueTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih tanggal dan jam batas waktu ujian')),
      );
      return;
    }

    final duration = int.tryParse(_durationCtrl.text.trim()) ?? 0;
    if (duration <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Durasi ujian harus lebih dari 0 menit')),
      );
      return;
    }

    final formattedQuestions = <Map<String, dynamic>>[];
    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      final text = q.textCtrl.text.trim();
      final points = int.tryParse(q.pointsCtrl.text.trim()) ?? 10;

      if (text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Teks soal nomor ${i + 1} belum diisi')),
        );
        return;
      }

      if (q.type == 'multiple_choice') {
        final opts = q.optionCtrls.map((c) => c.text.trim()).toList();
        if (opts.any((o) => o.isEmpty)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Semua 4 pilihan jawaban soal ${i + 1} wajib diisi')),
          );
          return;
        }
        if (opts.toSet().length < opts.length) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Pilihan jawaban pada soal ${i + 1} tidak boleh sama')),
          );
          return;
        }
        formattedQuestions.add({
          'question_text': text,
          'question_type': 'multiple_choice',
          'options': opts,
          'correct_answer': opts[q.correctOptionIndex],
          'points': points > 0 ? points : 10,
        });
      } else {
        formattedQuestions.add({
          'question_text': text,
          'question_type': 'essay',
          'options': null,
          'correct_answer': null,
          'points': points > 0 ? points : 10,
        });
      }
    }

    final deadline = DateTime(
      _dueDate!.year,
      _dueDate!.month,
      _dueDate!.day,
      _dueTime!.hour,
      _dueTime!.minute,
    );

    setState(() => _isSaving = true);
    try {
      await SupabaseService.createQuiz(
        scheduleId: widget.scheduleId,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        durationMinutes: duration,
        dueDate: deadline.toUtc().toIso8601String(),
        questions: formattedQuestions,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ujian berhasil dibuat dan diterbitkan'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat ujian: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BlueGradientAppBar(title: 'Buat Ujian Baru'),
      body: BlueWhiteBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _buildExamInfoCard(),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 20,
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Daftar Soal (${_questions.length})',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (int i = 0; i < _questions.length; i++) ...[
                    _buildQuestionCard(i),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _addQuestion('multiple_choice'),
                          icon: const Icon(Icons.check_box_outlined),
                          label: const Text('Tambah Pilihan Ganda'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _addQuestion('essay'),
                          icon: const Icon(Icons.notes_rounded),
                          label: const Text('Tambah Esai'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  GradientButton(
                    text: 'Terbitkan Ujian',
                    icon: Icons.publish_rounded,
                    isLoading: _isSaving,
                    onPressed: _saveQuiz,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExamInfoCard() {
    const presetDurations = [30, 45, 60, 90, 120];
    return ElegantCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Informasi Ujian',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Judul Ujian',
              hintText: 'Contoh: UTS Matematika Bab 1–3',
              prefixIcon: Icon(Icons.quiz_outlined),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Judul ujian wajib diisi' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _descCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Instruksi / Deskripsi (Opsional)',
              hintText: 'Contoh: Kerjakan secara mandiri tanpa membuka catatan.',
              prefixIcon: Icon(Icons.description_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _durationCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Durasi Pengerjaan (Menit)',
              prefixIcon: Icon(Icons.timer_outlined),
            ),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              if (n == null || n <= 0) return 'Masukkan durasi menit yang valid';
              return null;
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: presetDurations.map((min) {
              final selected = _durationCtrl.text.trim() == '$min';
              return ChoiceChip(
                label: Text('$min mnt'),
                selected: selected,
                selectedColor: AppColors.iceBlue,
                onSelected: (_) {
                  setState(() => _durationCtrl.text = '$min');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text(
            'Batas Waktu Pengerjaan (Tenggat)',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_rounded, size: 18),
                  label: Text(
                    _dueDate != null
                        ? DateFormat('dd MMM yyyy').format(_dueDate!)
                        : 'Pilih Tanggal',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.access_time_rounded, size: 18),
                  label: Text(
                    _dueTime != null ? _dueTime!.format(context) : 'Pilih Jam',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(int index) {
    final q = _questions[index];
    const optionLetters = ['A', 'B', 'C', 'D'];

    return ElegantCard(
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
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Soal ${index + 1}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: q.type,
                  isDense: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'multiple_choice',
                      child: Text('Pilihan Ganda', style: TextStyle(fontSize: 13)),
                    ),
                    DropdownMenuItem(
                      value: 'essay',
                      child: Text('Esai', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => q.type = val);
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 78,
                child: TextFormField(
                  controller: q.pointsCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    labelText: 'Poin',
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  ),
                ),
              ),
              if (_questions.length > 1)
                IconButton(
                  onPressed: () => _removeQuestion(index),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  tooltip: 'Hapus Soal',
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: q.textCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Pertanyaan',
              hintText: 'Tulis pertanyaan di sini...',
              alignLabelWithHint: true,
            ),
          ),
          if (q.type == 'multiple_choice') ...[
            const SizedBox(height: 14),
            const Text(
              'Pilihan Jawaban (ketuk huruf di kiri untuk menandai kunci jawaban):',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (int optIdx = 0; optIdx < 4; optIdx++) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => q.correctOptionIndex = optIdx),
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: q.correctOptionIndex == optIdx
                              ? AppColors.success
                              : AppColors.iceBlue,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: q.correctOptionIndex == optIdx
                                ? AppColors.success
                                : AppColors.cardBorder,
                          ),
                        ),
                        child: Text(
                          optionLetters[optIdx],
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            color: q.correctOptionIndex == optIdx
                                ? Colors.white
                                : AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: q.optionCtrls[optIdx],
                        decoration: InputDecoration(
                          hintText: 'Opsi ${optionLetters[optIdx]}',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          suffixIcon: q.correctOptionIndex == optIdx
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.success,
                                  size: 20,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.iceBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primaryBlue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Soal Esai akan dikoreksi dan diberi nilai secara manual oleh Guru.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11.5,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
