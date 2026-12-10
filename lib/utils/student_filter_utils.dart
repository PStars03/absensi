// Pure helper functions for cascading filter: Angkatan (Tingkat 10/11/12) -> Kelas -> Murid.

String? resolveStudentLevel(
  Map<String, dynamic> student, {
  List<Map<String, dynamic>> classes = const [],
}) {
  final joinedClass = student['classes'];
  if (joinedClass is Map) {
    final lvl = joinedClass['level']?.toString().trim();
    if (lvl != null && lvl.isNotEmpty) return lvl;
  }

  final classId = student['class_id']?.toString();
  if (classId != null && classId.isNotEmpty) {
    for (final c in classes) {
      if (c['id']?.toString() == classId) {
        final lvl = c['level']?.toString().trim();
        if (lvl != null && lvl.isNotEmpty) return lvl;
      }
    }
  }

  final className = student['class_name']?.toString().trim() ?? '';
  if (className.isNotEmpty) {
    for (final c in classes) {
      if (c['name']?.toString().trim() == className) {
        final lvl = c['level']?.toString().trim();
        if (lvl != null && lvl.isNotEmpty) return lvl;
      }
    }
    final match = RegExp(r'^(\d{1,2})\b').firstMatch(className);
    if (match != null) return match.group(1);
  }
  return null;
}

String? resolveStudentClassId(
  Map<String, dynamic> student, {
  List<Map<String, dynamic>> classes = const [],
}) {
  final directId = student['class_id']?.toString();
  if (directId != null && directId.isNotEmpty) return directId;

  final joined = student['classes'];
  if (joined is Map && joined['id'] != null) {
    return joined['id'].toString();
  }

  final className = student['class_name']?.toString().trim();
  if (className != null && className.isNotEmpty) {
    for (final c in classes) {
      if (c['name']?.toString().trim() == className) {
        return c['id']?.toString();
      }
    }
  }
  return null;
}

/// Mengambil daftar angkatan/tingkat unik terurut (contoh: ['10', '11', '12']).
List<String> extractAngkatanLevels({
  required List<Map<String, dynamic>> classes,
  List<Map<String, dynamic>> students = const [],
}) {
  final levels = <String>{};
  for (final c in classes) {
    final lvl = c['level']?.toString().trim();
    if (lvl != null && lvl.isNotEmpty) {
      levels.add(lvl);
    }
  }
  for (final s in students) {
    final lvl = resolveStudentLevel(s, classes: classes);
    if (lvl != null && lvl.isNotEmpty) {
      levels.add(lvl);
    }
  }
  final list = levels.toList();
  list.sort((a, b) {
    final na = int.tryParse(a);
    final nb = int.tryParse(b);
    if (na != null && nb != null) return na.compareTo(nb);
    return a.compareTo(b);
  });
  return list;
}

/// Memfilter daftar kelas berdasarkan tingkat/angkatan yang dipilih.
List<Map<String, dynamic>> filterClassesByAngkatan({
  required List<Map<String, dynamic>> classes,
  String? selectedLevel,
}) {
  if (selectedLevel == null || selectedLevel.trim().isEmpty) {
    return List<Map<String, dynamic>>.from(classes);
  }
  return classes
      .where((c) => c['level']?.toString().trim() == selectedLevel.trim())
      .toList();
}

/// Memfilter murid secara bertingkat: Angkatan -> Kelas -> Murid (+ pencarian teks).
List<Map<String, dynamic>> filterStudentsHierarchy({
  required List<Map<String, dynamic>> students,
  List<Map<String, dynamic>> classes = const [],
  String? selectedLevel,
  String? selectedClassId,
  String? selectedStudentId,
  String searchQuery = '',
}) {
  final q = searchQuery.trim().toLowerCase();

  return students.where((s) {
    if (selectedLevel != null && selectedLevel.trim().isNotEmpty) {
      final lvl = resolveStudentLevel(s, classes: classes);
      if (lvl != selectedLevel.trim()) return false;
    }

    if (selectedClassId != null && selectedClassId.trim().isNotEmpty) {
      final cid = resolveStudentClassId(s, classes: classes);
      if (cid != selectedClassId.trim()) return false;
    }

    if (selectedStudentId != null && selectedStudentId.trim().isNotEmpty) {
      if (s['id']?.toString() != selectedStudentId.trim()) return false;
    }

    if (q.isNotEmpty) {
      final name = (s['full_name'] ?? '').toString().toLowerCase();
      final email = (s['email'] ?? '').toString().toLowerCase();
      final idNum = (s['identity_number'] ?? '').toString().toLowerCase();
      final clsName = (s['class_name'] ?? '').toString().toLowerCase();
      if (!name.contains(q) &&
          !email.contains(q) &&
          !idNum.contains(q) &&
          !clsName.contains(q)) {
        return false;
      }
    }

    return true;
  }).toList();
}
