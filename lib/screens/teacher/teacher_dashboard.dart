import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/logout_button.dart';
import '../../services/supabase_service.dart';

/// Dashboard Guru
class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  final int _currentNavIndex = 0;
  Map<String, dynamic>? _userProfile;
  late final Future<Map<String, int>> _statsFuture;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _statsFuture = SupabaseService.getTeacherDashboardStats();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    final profile = await SupabaseService.getCurrentUserProfile();
    if (mounted) {
      setState(() {
        _userProfile = profile;
        _isLoading = false;
      });
    }
  }

  void _onNavTap(int index) {
    AppBottomNav.handleTap(
      context,
      role: 'teacher',
      index: index,
      currentIndex: _currentNavIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final name = _userProfile?['full_name'] as String? ?? 'Guru';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'G';

    return Scaffold(
      body: BlueWhiteBackground(
        child: FutureBuilder<Map<String, int>>(
          future: _statsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
            }
            final stats = snapshot.data ??
                {'total_siswa': 0, 'hadir_hari_ini': 0, 'tugas_aktif': 0};

            return SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth >= 900;
                  final isTablet = constraints.maxWidth >= 640;

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 32 : 20,
                      vertical: 22,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeroHeader(name, initial, isTablet),
                            const SizedBox(height: 22),

                            // Stats
                            Row(
                              children: [
                                Expanded(
                                  child: StatCard(
                                    icon: Icons.people_rounded,
                                    value: '${stats['total_siswa']}',
                                    label: 'Total Siswa',
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StatCard(
                                    icon: Icons.check_circle_rounded,
                                    value: '${stats['hadir_hari_ini']}',
                                    label: 'Hadir Hari Ini',
                                    color: AppColors.success,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StatCard(
                                    icon: Icons.assignment_rounded,
                                    value: '${stats['tugas_aktif']}',
                                    label: 'Tugas Aktif',
                                    color: const Color(0xFFEC4899),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),

                            // Quick Actions
                            const Text(
                              'Menu Guru',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _buildMenuCard(
                                  'Tugas / PR',
                                  'Beri PR, file & nilai',
                                  Icons.assignment_rounded,
                                  const Color(0xFF0EA5E9),
                                  () => Navigator.pushNamed(context, '/homework'),
                                  isTablet: isTablet,
                                ),
                                const SizedBox(width: 12),
                                _buildMenuCard(
                                  'Jadwal',
                                  'Kelas & absensi mapel',
                                  Icons.schedule_rounded,
                                  AppColors.primaryBlue,
                                  () => Navigator.pushNamed(context, '/teacher-schedule'),
                                  isTablet: isTablet,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _buildMenuCard(
                                  'Wali Kelas',
                                  'Pantau kelas binaan',
                                  Icons.admin_panel_settings_rounded,
                                  const Color(0xFFD97706),
                                  () => Navigator.pushNamed(context, '/wali-kelas'),
                                  isTablet: isTablet,
                                ),
                                const SizedBox(width: 12),
                                _buildMenuCard(
                                  'Laporan',
                                  'Ekspor rekap CSV',
                                  Icons.insert_chart_outlined_rounded,
                                  AppColors.success,
                                  () => Navigator.pushNamed(context, '/teacher-reports'),
                                  isTablet: isTablet,
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),

                            // Today's student attendance
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Absensi Siswa Hari Ini',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pushNamed(context, '/teacher-attendance'),
                                  child: const Text('Lihat Semua'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const ElegantCard(
                              padding: EdgeInsets.symmetric(vertical: 22, horizontal: 18),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, color: AppColors.primaryBlue),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Data absensi ditampilkan per kelas melalui menu Jadwal.',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _currentNavIndex,
        role: 'teacher',
        onTap: _onNavTap,
      ),
    );
  }

  Widget _buildHeroHeader(String name, String initial, bool isTablet) {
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
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/profile'),
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
                      ),
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white,
                        backgroundImage: _userProfile?['avatar_url'] != null
                            ? NetworkImage(_userProfile!['avatar_url'])
                            : null,
                        child: _userProfile?['avatar_url'] == null
                            ? Text(
                                initial,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryBlue,
                                  fontSize: 18,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Selamat Datang 👋',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        Text(
                          name,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: isTablet ? 21 : 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Guru',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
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

  Widget _buildMenuCard(
    String label,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    bool isTablet = false,
  }) {
    return Expanded(
      child: ElegantCard(
        onTap: onTap,
        padding: EdgeInsets.symmetric(vertical: 18, horizontal: isTablet ? 16 : 10),
        borderRadius: 20,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            if (isTablet) ...[
              const SizedBox(height: 3),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
