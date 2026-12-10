import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/exam_violation_alert_listener.dart';
import '../../widgets/logout_button.dart';
import '../../services/supabase_service.dart';

/// Dashboard Super Admin
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final int _currentNavIndex = 0;

  int _totalTeachers = 0;
  int _totalStudents = 0;
  int _totalClasses = 0;
  int _attendancesToday = 0;
  bool _isLoading = true;
  Map<String, dynamic>? _userProfile;
  List<Map<String, dynamic>> _recentActivities = [];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final client = SupabaseService.client;

      final teachers = await client.from('profiles').select('id').eq('role', 'teacher');
      final students = await client.from('profiles').select('id').eq('role', 'student');
      final classes = await client.from('classes').select('id');

      final today = DateTime.now().toIso8601String().split('T').first;
      final attendances = await client.from('attendances').select('id').eq('date', today);

      final profile = await SupabaseService.getCurrentUserProfile();
      final activities = await SupabaseService.getRecentAttendances();

      if (mounted) {
        setState(() {
          _totalTeachers = teachers.length;
          _totalStudents = students.length;
          _totalClasses = classes.length;
          _attendancesToday = attendances.length;
          _userProfile = profile;
          _recentActivities = activities;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onNavTap(int index) {
    AppBottomNav.handleTap(
      context,
      role: 'admin',
      index: index,
      currentIndex: _currentNavIndex,
    );
  }

  String _formattedToday() {
    const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    return ExamViolationAlertListener(
      child: Scaffold(
        body: BlueWhiteBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, viewportConstraints) {
                    final width = viewportConstraints.maxWidth;
                    final isDesktop = width >= 920;
                    final isTablet = width >= 640;

                    return RefreshIndicator(
                      onRefresh: _loadStats,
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
                                const SizedBox(height: 22),
                                _buildStatsSection(isTablet),
                                const SizedBox(height: 26),
                                if (isDesktop)
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 7,
                                        child: _buildMenuSection(columns: 2),
                                      ),
                                      const SizedBox(width: 24),
                                      Expanded(
                                        flex: 5,
                                        child: _buildActivitiesSection(),
                                      ),
                                    ],
                                  )
                                else ...[
                                  _buildMenuSection(columns: isTablet ? 2 : 1),
                                  const SizedBox(height: 26),
                                  _buildActivitiesSection(),
                                ],
                                const SizedBox(height: 16),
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
        bottomNavigationBar: AppBottomNav(
          currentIndex: _currentNavIndex,
          role: 'admin',
          onTap: _onNavTap,
        ),
      ),
    );
  }

  Widget _buildHeroHeader(bool isTablet) {
    final adminName = _userProfile?['full_name'] as String? ?? 'Super Admin';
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
            // Aksen lingkaran dekoratif halus
            Positioned(
              right: -35,
              top: -40,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 75,
              bottom: -55,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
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
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'PANEL ADMINISTRATOR',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: Colors.white.withValues(alpha: 0.95),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          adminName,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: isTablet ? 22 : 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formattedToday(),
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _loadStats,
                    tooltip: 'Muat Ulang Data',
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

  Widget _buildStatsSection(bool isTablet) {
    final cards = [
      StatCard(
        icon: Icons.school_rounded,
        value: '$_totalTeachers',
        label: 'Total Guru',
        color: AppColors.primaryBlue,
      ),
      StatCard(
        icon: Icons.people_rounded,
        value: '$_totalStudents',
        label: 'Total Siswa',
        color: const Color(0xFF4F46E5),
      ),
      StatCard(
        icon: Icons.check_circle_rounded,
        value: '$_attendancesToday',
        label: 'Absen Hari Ini',
        color: AppColors.success,
      ),
      StatCard(
        icon: Icons.class_rounded,
        value: '$_totalClasses',
        label: 'Total Kelas',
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

  Widget _buildSectionHeader(String title, {String? badge}) {
    return Row(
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
          title,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.iceBlue,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMenuSection({required int columns}) {
    final menuItems = [
      (
        icon: Icons.shield_rounded,
        title: 'Ujian & Modul (Strict)',
        subtitle: 'Kelola ujian, modul & lockdown',
        color: AppColors.primaryDark,
        route: '/admin-exams',
      ),
      (
        icon: Icons.assignment_rounded,
        title: 'Tugas Harian / PR',
        subtitle: 'Beri PR, lampiran file & nilai',
        color: const Color(0xFF0EA5E9),
        route: '/homework',
      ),
      (
        icon: Icons.people_rounded,
        title: 'Manajemen Pengguna',
        subtitle: 'Kelola akun guru & siswa',
        color: AppColors.primaryBlue,
        route: '/admin-users',
      ),
      (
        icon: Icons.assessment_rounded,
        title: 'Laporan Kehadiran',
        subtitle: 'Rekap absensi semua kelas',
        color: const Color(0xFF10B981),
        route: '/admin-reports',
      ),
      (
        icon: Icons.school_rounded,
        title: 'Data Kelas',
        subtitle: 'Kelola kelas & pemetaan siswa',
        color: const Color(0xFF6366F1),
        route: '/admin-classes',
      ),
      (
        icon: Icons.schedule_rounded,
        title: 'Jadwal Mata Pelajaran',
        subtitle: 'Atur jadwal & plot guru',
        color: const Color(0xFFEC4899),
        route: '/admin-schedule',
      ),
      (
        icon: Icons.location_on_rounded,
        title: 'Pengaturan GPS',
        subtitle: 'Atur titik lokasi & radius',
        color: const Color(0xFFF59E0B),
        route: '/admin-gps',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Menu Manajemen', badge: '${menuItems.length} Modul'),
        const SizedBox(height: 14),
        if (columns == 1)
          Column(
            children: [
              for (int i = 0; i < menuItems.length; i++) ...[
                _buildActionCard(
                  icon: menuItems[i].icon,
                  title: menuItems[i].title,
                  subtitle: menuItems[i].subtitle,
                  color: menuItems[i].color,
                  onTap: () => Navigator.pushNamed(context, menuItems[i].route),
                ),
                if (i < menuItems.length - 1) const SizedBox(height: 12),
              ],
            ],
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 14.0;
              final tileWidth = (constraints.maxWidth - spacing) / 2;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: menuItems.map((item) {
                  return SizedBox(
                    width: tileWidth,
                    child: _buildGridMenuCard(
                      icon: item.icon,
                      title: item.title,
                      subtitle: item.subtitle,
                      color: item.color,
                      onTap: () => Navigator.pushNamed(context, item.route),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _buildGridMenuCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ElegantCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  color: AppColors.iceBlue,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ElegantCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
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
            padding: const EdgeInsets.all(7),
            decoration: const BoxDecoration(
              color: AppColors.iceBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 12,
              color: AppColors.primaryBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitiesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          'Aktivitas Terbaru',
          badge: _recentActivities.isEmpty ? null : '${_recentActivities.length}',
        ),
        const SizedBox(height: 14),
        ElegantCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 20,
          child: _recentActivities.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.history_rounded, size: 36, color: AppColors.textTertiary),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada aktivitas absensi hari ini',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontFamily: 'Poppins',
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < _recentActivities.length; i++) ...[
                      _buildActivityRow(_recentActivities[i]),
                      if (i < _recentActivities.length - 1)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: AppColors.divider),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildActivityRow(Map<String, dynamic> activity) {
    final name = activity['profiles']?['full_name'] ?? 'Anonim';
    final status = (activity['status'] ?? 'hadir').toString().toLowerCase();
    final className = activity['schedules']?['classes']?['name'] ?? 'Kelas';
    final mapel = activity['schedules']?['mapel_name'] ?? 'Mapel';
    final time = activity['created_at'] != null
        ? DateTime.parse(activity['created_at']).toLocal()
        : DateTime.now();
    final timeStr =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    IconData icon = Icons.verified_rounded;
    Color color = AppColors.success;
    Color bgColor = AppColors.successLight;

    if (status == 'terlambat') {
      color = const Color(0xFFD97706);
      bgColor = AppColors.warningLight;
      icon = Icons.access_time_rounded;
    } else if (status == 'alpa') {
      color = AppColors.error;
      bgColor = AppColors.errorLight;
      icon = Icons.cancel_rounded;
    } else if (status == 'izin' || status == 'sakit') {
      color = AppColors.primaryBlue;
      bgColor = AppColors.iceBlue;
      icon = Icons.info_outline_rounded;
    }

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$className • $mapel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
