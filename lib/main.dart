import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

// Screens
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/face_scan_screen.dart';
import 'screens/face_enrollment_screen.dart';
import 'screens/update_password_screen.dart';
// Student
import 'screens/student/student_dashboard.dart';
import 'screens/student/student_exams.dart';
import 'screens/student/student_quiz_attempt.dart';
import 'screens/student/student_schedule.dart';
import 'screens/student/notifications_screen.dart';
// Teacher
import 'screens/teacher/teacher_dashboard.dart';
import 'screens/teacher/teacher_create_quiz.dart';
import 'screens/teacher/teacher_quiz_detail.dart';
import 'screens/teacher/teacher_schedule.dart';
import 'screens/teacher/teacher_reports.dart';
import 'screens/admin/admin_dashboard.dart';
import 'screens/admin/admin_exams.dart';
import 'screens/admin/admin_users.dart';
import 'screens/admin/admin_gps_settings.dart';
import 'screens/admin/admin_schedule.dart';
import 'screens/admin/admin_reports.dart';
import 'screens/admin/admin_classes.dart';
import 'screens/admin/admin_class_detail.dart';
import 'screens/admin/admin_schedule_form.dart';

// Shared
import 'screens/shared/homework_list_screen.dart';
import 'screens/shared/mapel_dashboard.dart';
import 'screens/teacher/wali_kelas_monitoring.dart';
import 'screens/shared/profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://asflwdvbtufxzojlrdhg.supabase.co',
    publishableKey: 'sb_publishable_SZ7Sxxw4v8dHLt-ME3shpg_Qrv9w2bk',
  );
  if (kIsWeb &&
      Supabase.instance.client.auth.currentSession != null &&
      (Uri.base.queryParameters['recovery'] == '1' ||
          Uri.base.queryParameters['type'] == 'recovery' ||
          Uri.base.fragment.contains('type=recovery'))) {
    SupabaseService.isPasswordRecoveryFlow = true;
  }
  runApp(const MyApp());
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.passwordRecovery &&
          !SupabaseService.isHandlingRecoveryOtp) {
        SupabaseService.isPasswordRecoveryFlow = true;
        navigatorKey.currentState?.pushNamedAndRemoveUntil(
          '/update-password',
          (route) => false,
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EduPresence',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/':
            return MaterialPageRoute(builder: (_) => const SplashScreen());
          // Auth
          case '/login':
            return _buildRoute(const LoginScreen(), settings);
          case '/register':
            return _buildRoute(const RegisterScreen(), settings);
          case '/update-password':
            return _buildRoute(const UpdatePasswordScreen(), settings);

          // Face
          case '/face-scan':
            final args =
                settings.arguments as Map<String, dynamic>? ??
                {'type': 'masuk', 'scheduleId': ''};
            return _buildRoute(
              FaceScanScreen(
                type: args['type'] as String,
                scheduleId: args['scheduleId'] as String,
              ),
              settings,
            );
          case '/face-enrollment':
            return _buildRoute(const FaceEnrollmentScreen(), settings);

          // Student
          case '/student-dashboard':
            return _buildRoute(const StudentDashboard(), settings);
          case '/student-exams':
            return _buildRoute(const StudentExamsScreen(), settings);
          case '/student-schedule':
            return _buildRoute(const StudentScheduleScreen(), settings);
          case '/student-quiz-attempt':
            final args = settings.arguments as Map<String, dynamic>? ?? {};
            return _buildRoute(StudentQuizAttemptScreen(quiz: args), settings);
          case '/notifications':
            return _buildRoute(const NotificationsScreen(), settings);

          // Teacher
          case '/teacher-dashboard':
            return _buildRoute(const TeacherDashboard(), settings);
          case '/teacher-schedule':
            return _buildRoute(const TeacherScheduleScreen(), settings);
          case '/teacher-quiz-detail':
            final args = settings.arguments as Map<String, dynamic>? ?? {};
            return _buildRoute(TeacherQuizDetailScreen(quiz: args), settings);
          case '/teacher-create-quiz':
            final args = settings.arguments as Map<String, dynamic>? ?? {};
            return _buildRoute(
              TeacherCreateQuizScreen(
                scheduleId: args['scheduleId'] as String? ?? '',
              ),
              settings,
            );
          case '/teacher-reports':
            return _buildRoute(const TeacherReportsScreen(), settings);
          case '/wali-kelas':
            return _buildRoute(const WaliKelasMonitoringScreen(), settings);

          // Admin
          case '/admin-dashboard':
            return _buildRoute(const AdminDashboard(), settings);
          case '/admin-exams':
            return _buildRoute(const AdminExamsScreen(), settings);
          case '/admin-users':
            return _buildRoute(const AdminUsers(), settings);
          case '/admin-gps':
            return _buildRoute(const AdminGpsSettingsScreen(), settings);
          case '/admin-schedule':
            return _buildRoute(const AdminScheduleScreen(), settings);
          case '/admin-reports':
            return _buildRoute(const AdminReportsScreen(), settings);
          case '/admin-classes':
            return _buildRoute(const AdminClassesScreen(), settings);
          case '/admin-class-detail':
            final args = settings.arguments as Map<String, dynamic>;
            return _buildRoute(AdminClassDetailScreen(classData: args), settings);
          case '/admin-schedule-form':
            return _buildRoute(const AdminScheduleFormScreen(), settings);

          // Shared
          case '/homework':
            return _buildRoute(const HomeworkListScreen(), settings);
          case '/mapel-dashboard':
            final args = settings.arguments as Map<String, dynamic>;
            return MaterialPageRoute(
              builder: (_) => MapelDashboardScreen(
                scheduleId: args['scheduleId'],
                classId: args['classId'] ?? '',
                role: args['role'],
              ),
              settings: settings,
            );
          case '/profile':
            return _buildRoute(const ProfileScreen(), settings);

          default:
            return _buildRoute(const LoginScreen(), settings);
        }
      },
    );
  }

  MaterialPageRoute _buildRoute(Widget page, RouteSettings settings) {
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // Memberi sedikit delay agar UI loading sempat muncul (opsional)
    await Future.delayed(const Duration(milliseconds: 500));

    final session = Supabase.instance.client.auth.currentSession;
    if (SupabaseService.isPasswordRecoveryFlow && session != null) {
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/update-password');
      }
      return;
    }

    if (session == null) {
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
      return;
    }

    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('role, is_active')
          .eq('id', session.user.id)
          .single();
          
      if (data['is_active'] == false) {
        await Supabase.instance.client.auth.signOut();
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
        return;
      }

      final role = data['role'] as String;
      if (!mounted) return;
      
      if (role == 'student') {
        Navigator.pushReplacementNamed(context, '/student-dashboard');
      } else if (role == 'teacher') {
        Navigator.pushReplacementNamed(context, '/teacher-dashboard');
      } else if (role == 'admin') {
        Navigator.pushReplacementNamed(context, '/admin-dashboard');
      } else {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      // Jika profil tidak ditemukan atau error lain
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.blueWhiteHeroGradient,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.18),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Image.asset('assets/images/logo-loading.png', width: 96, height: 96),
              ),
              const SizedBox(height: 24),
              const Text(
                'EduPresence',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Absensi Biometrik & E-Learning',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 40),
              const CircularProgressIndicator(color: AppColors.primaryBlue),
            ],
          ),
        ),
      ),
    );
  }
}
