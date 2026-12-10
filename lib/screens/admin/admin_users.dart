import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../services/supabase_service.dart';
import '../../utils/student_filter_utils.dart';
import '../../widgets/logout_button.dart';

/// Manajemen Pengguna (Admin)
class AdminUsers extends StatefulWidget {
  const AdminUsers({super.key});

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  
  bool _isLoading = true;
  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _classes = [];

  // Filter bertingkat untuk tab Siswa: Angkatan (Tingkat) -> Kelas -> Murid
  String? _selectedLevel;
  String? _selectedClassId;
  String? _selectedStudentId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        SupabaseService.getProfilesByRole('teacher'),
        SupabaseService.getProfilesByRole('student'),
        SupabaseService.getClasses(),
      ]);

      if (mounted) {
        setState(() {
          _teachers = results[0];
          _students = results[1];
          _classes = results[2];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memuat pengguna: $e')));
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Pengguna'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LogoutButton(onDarkBackground: true)),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryBlue,
          labelColor: AppColors.primaryBlue,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontFamily: 'Poppins'),
          tabs: const [
            Tab(text: 'Guru'),
            Tab(text: 'Siswa'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddUser(context),
        child: const Icon(Icons.person_add_rounded),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari pengguna...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => _searchController.clear(),
                    ),
                  ),
                ),
              ),

              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Guru tab
                    _buildUserList(_filteredTeachers(), 'teacher'),
                    // Siswa tab dengan filter bertingkat Angkatan -> Kelas -> Murid
                    _buildStudentTab(),
                  ],
                ),
              ),
            ],
          ),
    );
  }

  List<Map<String, dynamic>> _filteredTeachers() {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _teachers;
    return _teachers.where((t) {
      final name = (t['full_name'] ?? '').toString().toLowerCase();
      final email = (t['email'] ?? '').toString().toLowerCase();
      final nip = (t['identity_number'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q) || nip.contains(q);
    }).toList();
  }

  Widget _buildStudentTab() {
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
    final filteredStudents = filterStudentsHierarchy(
      students: _students,
      classes: _classes,
      selectedLevel: _selectedLevel,
      selectedClassId: _selectedClassId,
      selectedStudentId: _selectedStudentId,
      searchQuery: _searchController.text,
    );
    final hasFilter = _selectedLevel != null ||
        _selectedClassId != null ||
        _selectedStudentId != null;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.iceBlue.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.filter_alt_rounded,
                    size: 18,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Filter Bertingkat: Angkatan → Kelas → Murid (${filteredStudents.length}/${_students.length})',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (hasFilter)
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _selectedLevel = null;
                          _selectedClassId = null;
                          _selectedStudentId = null;
                        });
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text(
                        'Reset',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 680;
                  final angkatanDropdown = DropdownButtonFormField<String?>(
                    key: ValueKey('angkatan_${_selectedLevel ?? 'all'}'),
                    initialValue: _selectedLevel,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: '1. Angkatan (Tingkat)',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Semua Angkatan'),
                      ),
                      ...levels.map(
                        (lvl) => DropdownMenuItem<String?>(
                          value: lvl,
                          child: Text('Tingkat $lvl'),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedLevel = val;
                        _selectedClassId = null;
                        _selectedStudentId = null;
                      });
                    },
                  );

                  final kelasDropdown = DropdownButtonFormField<String?>(
                    key: ValueKey(
                      'kelas_${_selectedLevel ?? 'all'}_${_selectedClassId ?? 'all'}',
                    ),
                    initialValue: classesInLevel.any((c) => c['id'] == _selectedClassId)
                        ? _selectedClassId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: '2. Kelas',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Semua Kelas'),
                      ),
                      ...classesInLevel.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c['id'] as String,
                          child: Text(
                            '${c['name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedClassId = val;
                        _selectedStudentId = null;
                      });
                    },
                  );

                  final muridDropdown = DropdownButtonFormField<String?>(
                    key: ValueKey(
                      'murid_${_selectedLevel ?? 'all'}_${_selectedClassId ?? 'all'}_${_selectedStudentId ?? 'all'}',
                    ),
                    initialValue: studentsInScope.any((s) => s['id'] == _selectedStudentId)
                        ? _selectedStudentId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: '3. Murid',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Semua Murid (${studentsInScope.length})'),
                      ),
                      ...studentsInScope.map(
                        (s) => DropdownMenuItem<String?>(
                          value: s['id'] as String,
                          child: Text(
                            '${s['full_name'] ?? '-'} (${s['identity_number'] ?? '-'})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setState(() => _selectedStudentId = val);
                    },
                  );

                  if (isWide) {
                    return Row(
                      children: [
                        Expanded(child: angkatanDropdown),
                        const SizedBox(width: 10),
                        Expanded(child: kelasDropdown),
                        const SizedBox(width: 10),
                        Expanded(child: muridDropdown),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: angkatanDropdown),
                          const SizedBox(width: 8),
                          Expanded(child: kelasDropdown),
                        ],
                      ),
                      const SizedBox(height: 8),
                      muridDropdown,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(child: _buildUserList(filteredStudents, 'student')),
      ],
    );
  }

  Widget _buildUserList(List<Map<String, dynamic>> users, String role) {
    if (users.isEmpty) {
      return Center(child: Text('Belum ada data ${role == 'teacher' ? 'guru' : 'siswa'}'));
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: users.length,
      itemBuilder: (context, index) {
        final u = users[index];
        final name = u['full_name'] ?? 'Tanpa Nama';
        final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
        final identifier = u['identity_number'] ?? '-';
        final className = u['class_name'];
        final teacherData = (u['teachers'] is List && (u['teachers'] as List).isNotEmpty) ? u['teachers'][0] : null;
        final waliClassName = teacherData?['classes']?['name'];
        final displayClassName = role == 'teacher' ? (waliClassName != null ? 'Wali: $waliClassName' : 'Bukan Wali Kelas') : (className ?? 'Belum ada kelas');

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: CircleAvatar(
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
              child: Text(
                initial,
                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
              ),
            ),
            title: Text(name, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u['email'] ?? '', style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Colors.grey.shade500)),
                Row(
                  children: [
                    Text(
                      '${role == 'teacher' ? 'NIP' : 'NISN'}: $identifier • $displayClassName',
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 11, color: Colors.grey.shade400),
                    ),
                    const SizedBox(width: 8),
                    if (u['is_active'] == false)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.red.shade100, borderRadius: BorderRadius.circular(4)),
                        child: Text('Nonaktif', style: TextStyle(fontSize: 10, color: Colors.red.shade700, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              ],
            ),
            trailing: PopupMenuButton(
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (role == 'teacher') const PopupMenuItem(value: 'set_wali', child: Text('Atur Wali Kelas')),
                PopupMenuItem(value: 'toggle', child: Text(u['is_active'] == false ? 'Aktifkan' : 'Nonaktifkan')),
                const PopupMenuItem(value: 'delete', child: Text('Hapus', style: TextStyle(color: AppColors.error))),
              ],
              onSelected: (v) async {
                if (v == 'set_wali') {
                  _showSetWaliKelasDialog(u);
                } else if (v == 'delete') {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Hapus Pengguna?'),
                      content: Text('Yakin ingin menghapus $name?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus', style: TextStyle(color: AppColors.error))),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    try {
                      await SupabaseService.deleteUserByAdmin(u['id']);
                      _fetchUsers();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengguna berhasil dihapus')));
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
                    }
                  }
                } else if (v == 'toggle') {
                  final newStatus = u['is_active'] == false;
                  try {
                    await SupabaseService.toggleUserStatusByAdmin(u['id'], newStatus);
                    _fetchUsers();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(newStatus ? 'Pengguna diaktifkan' : 'Pengguna dinonaktifkan')));
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengubah status: $e')));
                  }
                } else if (v == 'edit') {
                  _showEditUser(context, u);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Aksi $v belum diimplementasikan'), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  );
                }
              },
            ),
          ),
        );
      },
    );
  }

  void _showEditUser(BuildContext context, Map<String, dynamic> user) {
    final nameCtrl = TextEditingController(text: user['full_name']);
    final identityCtrl = TextEditingController(text: user['nisn_nip']);
    final role = user['role'];
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setStateModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24, right: 24, top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Edit Pengguna (${user['email']})', style: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 20),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nama Lengkap', prefixIcon: Icon(Icons.person_outline_rounded)),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: identityCtrl,
                      decoration: InputDecoration(labelText: role == 'teacher' ? 'NIP' : 'NISN', prefixIcon: const Icon(Icons.badge_outlined)),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSaving ? null : () async {
                          if (nameCtrl.text.isEmpty || identityCtrl.text.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama dan Identitas harus diisi!')));
                            return;
                          }
                          setStateModal(() => isSaving = true);
                          try {
                            await SupabaseService.updateUserProfileByAdmin(
                              user['id'],
                              fullName: nameCtrl.text.trim(),
                              nisnNip: identityCtrl.text.trim(),
                            );
                            if (!ctx.mounted || !context.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil pengguna berhasil diperbarui')));
                            _fetchUsers();
                          } catch (e) {
                            setStateModal(() => isSaving = false);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memperbarui: $e')));
                          }
                        },
                        child: isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Simpan Perubahan'),
                      ),
                    )
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddUser(BuildContext context) {
    String role = 'teacher';
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    final identityCtrl = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        String? errorMessage;
        bool showPassword = false;
        bool showConfirmPassword = false;
        
        return StatefulBuilder(
          builder: (modalContext, setStateModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24, right: 24, top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
                    const SizedBox(height: 20),
                    const Text('Tambah Pengguna', style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role', prefixIcon: Icon(Icons.badge_outlined)),
                      items: const [
                        DropdownMenuItem(value: 'teacher', child: Text('Guru')),
                        DropdownMenuItem(value: 'student', child: Text('Siswa')),
                      ],
                      onChanged: (v) => setStateModal(() => role = v!),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Lengkap', prefixIcon: Icon(Icons.person_outline))),
                    const SizedBox(height: 12),
                    TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passCtrl, 
                      obscureText: !showPassword, 
                      decoration: InputDecoration(
                        labelText: 'Password', 
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(showPassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                          onPressed: () => setStateModal(() => showPassword = !showPassword),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPassCtrl, 
                      obscureText: !showConfirmPassword, 
                      decoration: InputDecoration(
                        labelText: 'Konfirmasi Password', 
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(showConfirmPassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                          onPressed: () => setStateModal(() => showConfirmPassword = !showConfirmPassword),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: identityCtrl, decoration: InputDecoration(labelText: role == 'teacher' ? 'NIP' : 'NISN', prefixIcon: const Icon(Icons.badge_outlined))),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: Colors.red.shade700),
                            const SizedBox(width: 8),
                            Expanded(child: Text(errorMessage!, style: TextStyle(color: Colors.red.shade700, fontSize: 13))),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSaving ? null : () async {
                          if (emailCtrl.text.isEmpty || passCtrl.text.isEmpty || nameCtrl.text.isEmpty) {
                            setStateModal(() => errorMessage = 'Harap lengkapi semua data');
                            return;
                          }
                          if (passCtrl.text != confirmPassCtrl.text) {
                            setStateModal(() => errorMessage = 'Password dan Konfirmasi Password tidak cocok');
                            return;
                          }
                          setStateModal(() {
                            isSaving = true;
                            errorMessage = null;
                          });
                          try {
                            await SupabaseService.createUserByAdmin(
                              email: emailCtrl.text.trim(),
                              password: passCtrl.text,
                              fullName: nameCtrl.text.trim(),
                              role: role,
                              identityNumber: identityCtrl.text.trim(),
                            );
                            
                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _fetchUsers();
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengguna berhasil ditambahkan')));
                          } catch (e) {
                            setStateModal(() {
                              isSaving = false;
                              errorMessage = 'Gagal menambah: $e';
                            });
                          }
                        },
                        child: isSaving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSetWaliKelasDialog(Map<String, dynamic> user) async {
    final classes = await SupabaseService.client.from('classes').select().order('name');
    final teacherData = (user['teachers'] is List && (user['teachers'] as List).isNotEmpty) ? user['teachers'][0] : null;
    String? selectedClassId = teacherData?['wali_class_id'];

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Atur Wali Kelas'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pilih kelas untuk ${user['full_name']}'),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedClassId,
                    decoration: const InputDecoration(labelText: 'Kelas'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Bukan Wali Kelas')),
                      ...classes.map((c) => DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] as String))),
                    ],
                    onChanged: (val) => setStateDialog(() => selectedClassId = val),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      await SupabaseService.setWaliKelas(user['id'], selectedClassId);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      _fetchUsers();
                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Wali kelas berhasil diatur')));
                    } catch (e) {
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Gagal mengatur: $e')));
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
