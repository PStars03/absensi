import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class MapelController extends ChangeNotifier {
  bool isLoading = true;
  List<Map<String, dynamic>> materiList = [];
  List<Map<String, dynamic>> tasks = [];
  List<Map<String, dynamic>> quizzes = [];
  Map<String, Map<String, dynamic>> myQuizSubmissions = {};
  List<Map<String, dynamic>> attendances = [];
  Map<String, dynamic>? schedule;
  String? errorMessage;

  Future<void> loadDashboardData(String scheduleId, String classId, String role) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final schedules = await SupabaseService.getSchedules();
      schedule = schedules.firstWhere(
        (s) => s['id'] == scheduleId,
        orElse: () => <String, dynamic>{},
      );

      final results = await Future.wait([
        role == 'teacher'
            ? SupabaseService.getScheduleAttendances(scheduleId)
            : SupabaseService.getMeetingsWithAttendances(scheduleId),
        SupabaseService.getMaterials(scheduleId),
        SupabaseService.getTasks(scheduleId),
        SupabaseService.getQuizzes(scheduleId),
      ]);

      attendances = results[0];
      materiList = results[1];
      tasks = results[2];
      quizzes = results[3];

      if (role == 'student' && quizzes.isNotEmpty) {
        final quizIds = quizzes
            .map((q) => q['id'] as String?)
            .whereType<String>()
            .toList();
        myQuizSubmissions =
            await SupabaseService.getMyQuizSubmissionsForQuizzes(quizIds);
      } else {
        myQuizSubmissions = {};
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> hasTeacherStartedClass(String scheduleId) async {
    return await SupabaseService.hasTeacherStartedClass(scheduleId);
  }
}
