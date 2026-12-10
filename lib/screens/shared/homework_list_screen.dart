import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/homework_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/student_filter_utils.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/stat_card.dart';
import 'homework_detail_screen.dart';

/// Menu Tugas Harian / PR untuk Guru, Admin, dan Siswa:
/// - Guru & Admin: buat/edit/hapus PR, pilih target (Semua / Angkatan / Kelas / Murid), lampirkan file, dan nilai jawaban.
/// - Siswa: lihat PR sesuai targetnya, lampirkan file jawaban, dan lihat nilai & catatan guru.
class HomeworkListScreen extends StatefulWidget {
  const HomeworkListScreen({super.key});

  @override
  State<HomeworkListScreen> createState() => _HomeworkListScreenState();
}

class _HomeworkListScreenState extends State<HomeworkListScreen> {
  bool _isLoading = true;
  String _role = 'student';
  String _studentFilter = 'all'; // 'all' | 'pending' | 'submitted' | 'graded'
  List<Map<String, dynamic>> _homeworks = [];

  bool get _isStaff => _role == 'admin' || _role == 'teacher';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final profile = await SupabaseService.getCurrentUserProfile();
      final role = (profile?['role'] as String?) ?? 'student';
      final isStaff = role == 'admin' || role == 'teacher';

      final list = isStaff
          ? await HomeworkService.getHomeworksForStaff()
          : await HomeworkService.getHomeworksForStudent();

      if (mounted) {
        setState(() {
          _role = role;
          _homeworks = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat Tugas / PR: $e')),
        );
      }
    }
  }

  Future<void> _openHomeworkForm({Map<String, dynamic>? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 680),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HomeworkFormSheet(existing: existing),
    );
    if (saved == true && mounted) {
      _loadAll();
    }
  }

  Future<void> _confirmDelete(Map<String, dynamic> hw) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Tugas / PR',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Yakin menghapus "${hw['title']}"? Seluruh pengumpulan & nilai siswa pada tugas ini ikut terhapus.',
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
        await HomeworkService.deleteHomework(hw['id'] as String);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tugas berhasil dihapus')),
        );
        _loadAll();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus tugas: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> _filteredStudentHomeworks() {
    if (_studentFilter == 'all') return _homeworks;
    return _homeworks.where((hw) {
      final sub = hw['my_submission'] as Map<String, dynamic>?;
      if (_studentFilter == 'pending') return sub == null;
      if (_studentFilter == 'submitted') {
        return sub != null && sub['score'] == null;
      }
      if (_studentFilter == 'graded') {
        return sub != null && sub['score'] != null;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final activeCount = _homeworks.where((h) {
      final due = DateTime.tryParse(h['due_at'] as String? ?? '');
      return due != null && due.isAfter(now);
    }).length;
    final listToShow =
        _isStaff ? _homeworks : _filteredStudentHomeworks();
    final navIndex = _role == 'admin' ? 2 : (_role == 'teacher' ? 2 : 3);

    return Scaffold(
      appBar: BlueGradientAppBar(
        title: 'Tugas Harian / PR',
        subtitle: _isStaff
            ? 'Buat tugas, lampirkan file & nilai pengumpulan siswa'
            : 'Daftar pekerjaan rumah & tugas harian Anda',
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Muat Ulang',
          ),
        ],
      ),
      floatingActionButton: _isStaff
          ? FloatingActionButton.extended(
              onPressed: () => _openHomeworkForm(),
              icon: const Icon(Icons.add_task_rounded),
              label: const Text(
                'Buat Tugas / PR',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
              ),
            )
          : null,
      bottomNavigationBar: _isLoading
          ? null
          : AppBottomNav(
              currentIndex: navIndex,
              role: _role,
              onTap: (i) => AppBottomNav.handleTap(
                context,
                role: _role,
                index: i,
                currentIndex: navIndex,
              ),
            ),
      body: BlueWhiteBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadAll,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: StatCard(
                                  icon: Icons.assignment_rounded,
                                  value: '${_homeworks.length}',
                                  label: 'Total PR',
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: StatCard(
                                  icon: Icons.schedule_rounded,
                                  value: '$activeCount',
                                  label: 'Masih Aktif',
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ),
                          if (!_isStaff) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _filterChip('all', 'Semua'),
                                _filterChip('pending', 'Belum Dikumpul'),
                                _filterChip('submitted', 'Menunggu Nilai'),
                                _filterChip('graded', 'Sudah Dinilai'),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          if (listToShow.isEmpty)
                            ElegantCard(
                              padding: const EdgeInsets.all(32),
                              child: Center(
                                child: Text(
                                  _isStaff
                                      ? 'Belum ada Tugas Harian / PR. Tekan "Buat Tugas / PR" untuk menambahkan.'
                                      : 'Tidak ada tugas pada kategori ini.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            )
                          else
                            ...listToShow.map(_buildHomeworkCard),
                          const SizedBox(height: 60),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final selected = _studentFilter == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.primaryBlue,
      onSelected: (_) => setState(() => _studentFilter = key),
    );
  }

  Widget _buildHomeworkCard(Map<String, dynamic> hw) {
    final title = hw['title'] as String? ?? 'Tugas / PR';
    final subjectName = hw['subject_name'] as String?;
    final dueAt = DateTime.tryParse(hw['due_at'] as String? ?? '')?.toLocal();
    final isPastDue = dueAt != null && DateTime.now().isAfter(dueAt);
    final hasFile = (hw['attachment_url'] as String?)?.isNotEmpty == true;
    final subs = (hw['homework_submissions'] as List<dynamic>?) ?? [];
    final mySub = hw['my_submission'] as Map<String, dynamic>?;
    final myScore = mySub?['score'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ElegantCard(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HomeworkDetailScreen(
                homework: hw,
                role: _role,
              ),
            ),
          );
          if (mounted) _loadAll();
        },
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.iceBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_rounded,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subjectName != null && subjectName.isNotEmpty
                            ? '$subjectName • ${HomeworkService.describeTarget(hw)}'
                            : HomeworkService.describeTarget(hw),
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isStaff)
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') {
                        _openHomeworkForm(existing: hw);
                      } else if (v == 'delete') {
                        _confirmDelete(hw);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit Tugas')),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Hapus',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (dueAt != null)
                  _pill(
                    'Tenggat: ${DateFormat('dd MMM HH:mm').format(dueAt)}',
                    isPastDue ? AppColors.errorLight : AppColors.warningLight,
                    isPastDue ? AppColors.error : AppColors.warning,
                  ),
                if (hasFile)
                  _pill(
                    'Ada Lampiran File',
                    AppColors.iceBlue,
                    AppColors.primaryBlue,
                  ),
                if (_isStaff)
                  _pill(
                    '${subs.length} Pengumpulan',
                    AppColors.successLight,
                    AppColors.success,
                  )
                else if (mySub == null)
                  _pill('Belum Dikumpul', AppColors.errorLight, AppColors.error)
                else if (myScore != null)
                  _pill(
                    'Nilai: $myScore / 100',
                    AppColors.successLight,
                    AppColors.success,
                  )
                else
                  _pill(
                    'Menunggu Penilaian',
                    AppColors.iceBlue,
                    AppColors.primaryBlue,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _HomeworkFormSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;

  const _HomeworkFormSheet({this.existing});

  @override
  State<_HomeworkFormSheet> createState() => _HomeworkFormSheetState();
}

class _HomeworkFormSheetState extends State<_HomeworkFormSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  bool _isLoadingMeta = true;
  bool _isUploading = false;
  bool _isSaving = false;

  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _students = [];

  String? _selectedSubjectId;
  String _targetType = 'all'; // 'all' | 'level' | 'class' | 'student'
  String? _selectedLevel;
  String? _selectedClassId;
  String? _selectedStudentId;

  DateTime _dueAt = DateTime.now().add(const Duration(days: 2));
  String? _attachmentUrl;
  String? _attachmentName;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _titleCtrl.text = (e['title'] as String?) ?? '';
      _descCtrl.text = (e['description'] as String?) ?? '';
      _selectedSubjectId = e['subject_id'] as String?;
      _targetType = (e['target_type'] as String?) ?? 'all';
      _selectedLevel = e['target_level'] as String?;
      _selectedClassId = e['target_class_id'] as String?;
      _selectedStudentId = e['target_student_id'] as String?;
      _attachmentUrl = e['attachment_url'] as String?;
      _attachmentName = e['attachment_name'] as String?;
      final due = DateTime.tryParse(e['due_at'] as String? ?? '')?.toLocal();
      if (due != null) _dueAt = due;
    }
    _loadMetadata();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    try {
      final results = await Future.wait([
        SupabaseService.getSubjects(),
        SupabaseService.getClasses(),
        SupabaseService.getProfilesByRole('student'),
      ]);
      if (mounted) {
        setState(() {
          _subjects = results[0];
          _classes = results[1];
          _students = results[2];

          // Jika edit target kelas/murid, bantu prefill _selectedLevel agar dropdown sinkron
          if (_selectedLevel == null && _selectedClassId != null) {
            final cls = _classes.where((c) => c['id'] == _selectedClassId).firstOrNull;
            _selectedLevel = cls?['level']?.toString();
          }
          if (_selectedStudentId != null) {
            final st = _students.where((s) => s['id'] == _selectedStudentId).firstOrNull;
            if (st != null) {
              _selectedClassId ??= resolveStudentClassId(st, classes: _classes);
              _selectedLevel ??= resolveStudentLevel(st, classes: _classes);
            }
          }
          _isLoadingMeta = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingMeta = false);
      }
    }
  }

  Future<void> _pickDueDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _dueAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _pickAndUploadAttachment() async {
    final picked = await FilePicker.pickFiles(withData: true);
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) return;

    setState(() => _isUploading = true);
    try {
      final url = await HomeworkService.uploadAttachment(
        folder: 'assignments',
        fileName: file.name,
        bytes: bytes,
      );
      if (mounted) {
        setState(() {
          _attachmentUrl = url;
          _attachmentName = file.name;
          _isUploading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah lampiran: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul tugas wajib diisi')),
      );
      return;
    }
    if (_targetType == 'level' && _selectedLevel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih Angkatan / Tingkat target')),
      );
      return;
    }
    if (_targetType == 'class' && _selectedClassId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih Kelas target')),
      );
      return;
    }
    if (_targetType == 'student' && _selectedStudentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih Murid target')),
      );
      return;
    }

    String? subjectName;
    if (_selectedSubjectId != null) {
      final subj = _subjects.where((s) => s['id'] == _selectedSubjectId).firstOrNull;
      subjectName = subj?['name'] as String?;
    }

    setState(() => _isSaving = true);
    try {
      await HomeworkService.upsertHomework(
        homeworkId: widget.existing?['id'] as String?,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        subjectId: _selectedSubjectId,
        subjectName: subjectName,
        targetType: _targetType,
        targetLevel: _selectedLevel,
        targetClassId: _selectedClassId,
        targetStudentId: _selectedStudentId,
        attachmentUrl: _attachmentUrl,
        attachmentName: _attachmentName,
        dueAt: _dueAt,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan tugas: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final levels = extractAngkatanLevels(classes: _classes, students: _students);
    final classesInLevel = filterClassesByAngkatan(
      classes: _classes,
      selectedLevel: _selectedLevel,
    );
    final studentsInScope = filterStudentsHierarchy(
      students: _students,
      classes: _classes,
      selectedLevel: _selectedLevel,
      selectedClassId: _selectedClassId,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 22,
          right: 22,
          top: 18,
          bottom: MediaQuery.of(context).viewInsets.bottom + 22,
        ),
        child: _isLoadingMeta
            ? const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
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
                      widget.existing == null
                          ? 'Buat Tugas Harian / PR'
                          : 'Edit Tugas Harian / PR',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Judul Tugas / PR',
                        prefixIcon: Icon(Icons.title_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Instruksi / Deskripsi (Opsional)',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      key: ValueKey('subj_${_selectedSubjectId ?? 'none'}'),
                      initialValue: _subjects.any((s) => s['id'] == _selectedSubjectId)
                          ? _selectedSubjectId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Mata Pelajaran (Opsional)',
                        prefixIcon: Icon(Icons.menu_book_rounded),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Umum / Semua Mapel'),
                        ),
                        ..._subjects.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s['id'] as String,
                            child: Text('${s['name']}'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _selectedSubjectId = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey('target_$_targetType'),
                      initialValue: _targetType,
                      decoration: const InputDecoration(
                        labelText: 'Sasaran Penerima Tugas',
                        prefixIcon: Icon(Icons.groups_rounded),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('Semua Siswa')),
                        DropdownMenuItem(
                          value: 'level',
                          child: Text('Berdasarkan Angkatan (Tingkat 10/11/12)'),
                        ),
                        DropdownMenuItem(
                          value: 'class',
                          child: Text('Berdasarkan Kelas'),
                        ),
                        DropdownMenuItem(
                          value: 'student',
                          child: Text('Murid Tertentu'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          _targetType = val;
                          if (val == 'all') {
                            _selectedLevel = null;
                            _selectedClassId = null;
                            _selectedStudentId = null;
                          } else if (val == 'level') {
                            _selectedClassId = null;
                            _selectedStudentId = null;
                          } else if (val == 'class') {
                            _selectedStudentId = null;
                          }
                        });
                      },
                    ),
                    if (_targetType == 'level' ||
                        _targetType == 'class' ||
                        _targetType == 'student') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        key: ValueKey('hw_lvl_${_selectedLevel ?? 'all'}'),
                        initialValue: levels.contains(_selectedLevel)
                            ? _selectedLevel
                            : null,
                        decoration: InputDecoration(
                          labelText: _targetType == 'level'
                              ? 'Pilih Angkatan (Tingkat)'
                              : 'Filter Angkatan (Tingkat)',
                          prefixIcon: const Icon(Icons.layers_rounded),
                        ),
                        items: [
                          if (_targetType != 'level')
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Semua Angkatan'),
                            ),
                          ...levels.map(
                            (l) => DropdownMenuItem<String?>(
                              value: l,
                              child: Text('Tingkat $l'),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedLevel = v;
                            _selectedClassId = null;
                            _selectedStudentId = null;
                          });
                        },
                      ),
                    ],
                    if (_targetType == 'class' || _targetType == 'student') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        key: ValueKey(
                          'hw_cls_${_selectedLevel ?? 'all'}_${_selectedClassId ?? 'none'}',
                        ),
                        initialValue: classesInLevel.any((c) => c['id'] == _selectedClassId)
                            ? _selectedClassId
                            : null,
                        decoration: InputDecoration(
                          labelText: _targetType == 'class'
                              ? 'Pilih Kelas'
                              : 'Filter Kelas',
                          prefixIcon: const Icon(Icons.class_rounded),
                        ),
                        items: [
                          if (_targetType != 'class')
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Semua Kelas'),
                            ),
                          ...classesInLevel.map(
                            (c) => DropdownMenuItem<String?>(
                              value: c['id'] as String,
                              child: Text('${c['name']}'),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedClassId = v;
                            _selectedStudentId = null;
                          });
                        },
                      ),
                    ],
                    if (_targetType == 'student') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        key: ValueKey(
                          'hw_st_${_selectedLevel ?? 'all'}_${_selectedClassId ?? 'all'}_${_selectedStudentId ?? 'none'}',
                        ),
                        initialValue:
                            studentsInScope.any((s) => s['id'] == _selectedStudentId)
                                ? _selectedStudentId
                                : null,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Murid',
                          prefixIcon: Icon(Icons.person_rounded),
                        ),
                        items: studentsInScope
                            .map(
                              (s) => DropdownMenuItem<String?>(
                                value: s['id'] as String,
                                child: Text(
                                  '${s['full_name']} (${s['identity_number'] ?? '-'})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _selectedStudentId = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.cardBorder),
                      ),
                      leading: const Icon(
                        Icons.event_rounded,
                        color: AppColors.primaryBlue,
                      ),
                      title: const Text(
                        'Batas Waktu Pengumpulan',
                        style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5),
                      ),
                      subtitle: Text(
                        DateFormat('dd MMM yyyy • HH:mm').format(_dueAt),
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(Icons.edit_calendar_rounded),
                      onTap: _pickDueDateTime,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _isUploading ? null : _pickAndUploadAttachment,
                            icon: _isUploading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.attach_file_rounded),
                            label: Text(
                              _attachmentName ?? 'Lampirkan File Soal / Materi (Opsional)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (_attachmentUrl != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Hapus Lampiran',
                            onPressed: () {
                              setState(() {
                                _attachmentUrl = null;
                                _attachmentName = null;
                              });
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      text: _isSaving ? 'Menyimpan...' : 'Simpan Tugas / PR',
                      icon: Icons.save_rounded,
                      isLoading: _isSaving,
                      onPressed: (_isSaving || _isUploading) ? () {} : _save,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
