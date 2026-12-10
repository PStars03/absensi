import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/app_theme.dart';
import '../../services/notification_service.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/attendance_tile.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/elegant_background.dart';
import '../../widgets/logout_button.dart';
import '../../services/supabase_service.dart';

/// Dashboard Siswa
class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  final int _currentNavIndex = 0;
  Map<String, dynamic>? _userProfile;
  bool _isLoadingProfile = true;
  late final Future<List<Map<String, dynamic>>> _attendancesFuture;

  @override
  void initState() {
    super.initState();
    _attendancesFuture = SupabaseService.getMyAttendances();
    _fetchProfile();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.init(context);
    });
  }

  Future<void> _fetchProfile() async {
    final profile = await SupabaseService.getCurrentUserProfile();
    if (mounted) {
      setState(() {
        _userProfile = profile;
        _isLoadingProfile = false;
      });
    }
  }

  void _onNavTap(int index) {
    AppBottomNav.handleTap(
      context,
      role: 'student',
      index: index,
      currentIndex: _currentNavIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlueWhiteBackground(
        child: _isLoadingProfile
            ? const Center(child: CircularProgressIndicator())
            : FutureBuilder<List<Map<String, dynamic>>>(
                future: _attendancesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
                  }

                  final attendances = snapshot.data ?? [];
                  final fullName = _userProfile?['full_name'] as String? ?? 'Siswa';
                  final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'S';

                  final countHadir = attendances.where((a) => a['status'] == 'hadir').length;
                  final countTerlambat = attendances.where((a) => a['status'] == 'terlambat').length;
                  final countAlpa = attendances.where((a) => a['status'] == 'alpa').length;
                  final countIzin = attendances.where((a) => a['status'] == 'izin').length;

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
                                  _buildHeroHeader(fullName, initial, isTablet),
                                  const SizedBox(height: 22),
                                  _buildStatsGrid(
                                    isTablet,
                                    countHadir,
                                    countTerlambat,
                                    countIzin,
                                    countAlpa,
                                  ),
                                  const SizedBox(height: 26),
                                  if (isDesktop)
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(flex: 5, child: _buildQuickActionsSection()),
                                        const SizedBox(width: 24),
                                        Expanded(flex: 7, child: _buildRecentAttendanceSection(attendances)),
                                      ],
                                    )
                                  else ...[
                                    _buildQuickActionsSection(),
                                    const SizedBox(height: 26),
                                    _buildRecentAttendanceSection(attendances),
                                  ],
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
        role: 'student',
        onTap: _onNavTap,
      ),
    );
  }

  Widget _buildHeroHeader(String fullName, String initial, bool isTablet) {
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
                          fullName,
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
                  StreamBuilder<List<Map<String, dynamic>>>(
                    stream: Supabase.instance.client
                        .from('notifications')
                        .stream(primaryKey: ['id'])
                        .eq('user_id', Supabase.instance.client.auth.currentUser!.id),
                    builder: (context, snapshot) {
                      final unreadCount =
                          snapshot.data?.where((n) => n['is_read'] == false).length ?? 0;
                      return IconButton(
                        onPressed: () {
                          Navigator.pushNamed(context, '/notifications').then((_) {
                            _fetchProfile();
                          });
                        },
                        icon: Badge(
                          isLabelVisible: unreadCount > 0,
                          label: Text(
                            '$unreadCount',
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                          backgroundColor: AppColors.error,
                          child: const Icon(Icons.notifications_outlined, color: Colors.white),
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                        ),
                      );
                    },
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

  Widget _buildStatsGrid(
    bool isTablet,
    int countHadir,
    int countTerlambat,
    int countIzin,
    int countAlpa,
  ) {
    final cards = [
      StatCard(icon: Icons.check_circle_rounded, value: '$countHadir', label: 'Hadir', color: AppColors.success),
      StatCard(icon: Icons.schedule_rounded, value: '$countTerlambat', label: 'Terlambat', color: const Color(0xFFD97706)),
      StatCard(icon: Icons.assignment_rounded, value: '$countIzin', label: 'Izin/Sakit', color: AppColors.primaryBlue),
      StatCard(icon: Icons.cancel_rounded, value: '$countAlpa', label: 'Alpa', color: AppColors.error),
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
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Menu Cepat',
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
              'Ujian & Modul',
              'Kerjakan ujian terproteksi',
              Icons.shield_rounded,
              AppColors.primaryDark,
              () => Navigator.pushNamed(context, '/student-exams'),
            ),
            const SizedBox(width: 12),
            _buildMenuCard(
              'Tugas / PR',
              'Lihat & kumpulkan PR',
              Icons.assignment_rounded,
              const Color(0xFF0EA5E9),
              () => Navigator.pushNamed(context, '/homework'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildMenuCard(
              'Jadwal',
              'Lihat mapel & absensi',
              Icons.schedule_rounded,
              AppColors.primaryBlue,
              () => Navigator.pushNamed(context, '/student-schedule'),
            ),
            const SizedBox(width: 12),
            _buildMenuCard(
              'Daftar Wajah',
              'Atur data biometrik',
              Icons.face_retouching_natural_rounded,
              AppColors.success,
              () => Navigator.pushNamed(context, '/face-enrollment'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecentAttendanceSection(List<Map<String, dynamic>> attendances) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Absensi Terbaru',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, '/student-attendance'),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (attendances.isEmpty)
          const ElegantCard(
            padding: EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Center(
              child: Text(
                'Belum ada data absensi',
                style: TextStyle(fontFamily: 'Poppins', color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ...attendances.take(4).map(
                (a) => AttendanceTile(
                  name: a['schedules']?['mapel_name'] ?? 'Mapel',
                  date: a['date'] ?? '',
                  checkIn: a['check_in'] ?? '',
                  checkOut: a['check_out'],
                  status: a['status'] ?? 'hadir',
                ),
              ),
      ],
    );
  }

  Widget _buildMenuCard(
    String label,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: ElegantCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
