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

  @override
  void dispose() {
    super.dispose();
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
    if (index == _currentNavIndex) return;
    switch (index) {
      case 1:
        Navigator.pushNamed(context, '/student-schedule');
        break;
      case 2:
        Navigator.pushNamed(context, '/profile');
        break;
    }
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

                  int countHadir = attendances.where((a) => a['status'] == 'hadir').length;
                  int countTerlambat = attendances.where((a) => a['status'] == 'terlambat').length;
                  int countAlpa = attendances.where((a) => a['status'] == 'alpa').length;
                  int countIzin = attendances.where((a) => a['status'] == 'izin').length;

                  return SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Hero Header Gradasi Biru
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: AppColors.heroGradient,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryBlue.withValues(alpha: 0.25),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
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
                                      radius: 24,
                                      backgroundColor: Colors.white,
                                      backgroundImage: _userProfile?['avatar_url'] != null ? NetworkImage(_userProfile!['avatar_url']) : null,
                                      child: _userProfile?['avatar_url'] == null
                                          ? Text(initial, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, color: AppColors.primaryBlue, fontSize: 18))
                                          : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Selamat Datang 👋', style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
                                      Text(fullName, style: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                                    ],
                                  ),
                                ),
                                StreamBuilder<List<Map<String, dynamic>>>(
                                  stream: Supabase.instance.client
                                      .from('notifications')
                                      .stream(primaryKey: ['id'])
                                      .eq('user_id', Supabase.instance.client.auth.currentUser!.id),
                                  builder: (context, snapshot) {
                                    final unreadCount = snapshot.data?.where((n) => n['is_read'] == false).length ?? 0;
                                    return IconButton(
                                      onPressed: () {
                                        Navigator.pushNamed(context, '/notifications').then((_) {
                                          _fetchProfile();
                                        });
                                      },
                                      icon: Badge(
                                        isLabelVisible: unreadCount > 0,
                                        label: Text('$unreadCount', style: const TextStyle(color: Colors.white, fontSize: 10)),
                                        backgroundColor: AppColors.error,
                                        child: const Icon(Icons.notifications_outlined, color: Colors.white),
                                      ),
                                      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.16)),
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
                          const SizedBox(height: 22),

                          // Stats
                          Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: StatCard(icon: Icons.check_circle_rounded, value: countHadir.toString(), label: 'Hadir', color: AppColors.success)),
                                  const SizedBox(width: 10),
                                  Expanded(child: StatCard(icon: Icons.schedule_rounded, value: countTerlambat.toString(), label: 'Terlambat', color: AppColors.warning)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(child: StatCard(icon: Icons.assignment_rounded, value: countIzin.toString(), label: 'Izin/Sakit', color: AppColors.primaryBlue)),
                                  const SizedBox(width: 10),
                                  Expanded(child: StatCard(icon: Icons.cancel_rounded, value: countAlpa.toString(), label: 'Alpa', color: AppColors.error)),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Quick Actions
                          const Text('Menu', style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildMenuCard('Jadwal', Icons.schedule_rounded, AppColors.primaryBlue, () {
                                Navigator.pushNamed(context, '/student-schedule');
                              }),
                              const SizedBox(width: 10),
                              _buildMenuCard('Daftar Wajah', Icons.face_retouching_natural_rounded, AppColors.success, () {
                                Navigator.pushNamed(context, '/face-enrollment');
                              }),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Recent attendance
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Absensi Terbaru', style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                              TextButton(
                                onPressed: () => Navigator.pushNamed(context, '/student-attendance'),
                                child: const Text('Lihat Semua'),
                              ),
                            ],
                          ),
                          if (attendances.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 20),
                              child: Center(child: Text('Belum ada data absensi', style: TextStyle(fontFamily: 'Poppins', color: Colors.grey))),
                            )
                          else
                            ...attendances.take(3).map((a) => AttendanceTile(
                                  name: a['schedules']?['mapel_name'] ?? 'Mapel',
                                  date: a['date'] ?? '',
                                  checkIn: a['check_in'] ?? '',
                                  checkOut: a['check_out'],
                                  status: a['status'] ?? 'hadir',
                                )),
                        ],
                      ),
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

  Widget _buildMenuCard(String label, IconData icon, Color color, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            gradient: AppColors.cardSurfaceGradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryBlue.withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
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
              const SizedBox(height: 9),
              Text(label, style: TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
