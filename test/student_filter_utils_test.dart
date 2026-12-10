import 'package:edupresence/utils/student_filter_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final classes = [
    {'id': 'c11', 'name': '11 RPL 1', 'level': '11'},
    {'id': 'c12a', 'name': '12 IPA 1', 'level': '12'},
    {'id': 'c12b', 'name': '12 IPS 1', 'level': '12'},
  ];

  final students = [
    {
      'id': 's1',
      'full_name': 'Andi Pratama',
      'email': 'andi@email.com',
      'identity_number': '1001',
      'class_id': 'c12a',
      'class_name': '12 IPA 1',
      'classes': {'id': 'c12a', 'name': '12 IPA 1', 'level': '12'},
    },
    {
      'id': 's2',
      'full_name': 'Budi Santoso',
      'email': 'budi@email.com',
      'identity_number': '1002',
      'class_id': 'c12b',
      'class_name': '12 IPS 1',
      'classes': {'id': 'c12b', 'name': '12 IPS 1', 'level': '12'},
    },
    {
      'id': 's3',
      'full_name': 'Rani Sari',
      'email': 'rani@email.com',
      'identity_number': '1003',
      'class_id': 'c11',
      'class_name': '11 RPL 1',
      'classes': {'id': 'c11', 'name': '11 RPL 1', 'level': '11'},
    },
  ];

  group('extractAngkatanLevels', () {
    test('extracts sorted unique grade levels', () {
      expect(
        extractAngkatanLevels(classes: classes, students: students),
        ['11', '12'],
      );
    });
  });

  group('filterClassesByAngkatan', () {
    test('returns only classes belonging to selected level', () {
      final res = filterClassesByAngkatan(classes: classes, selectedLevel: '12');
      expect(res.map((c) => c['id']), ['c12a', 'c12b']);
    });
  });

  group('filterStudentsHierarchy', () {
    test('cascades Angkatan -> Kelas -> Murid and text search', () {
      final level12 = filterStudentsHierarchy(
        students: students,
        classes: classes,
        selectedLevel: '12',
      );
      expect(level12.map((s) => s['id']), ['s1', 's2']);

      final class12Ipa1 = filterStudentsHierarchy(
        students: students,
        classes: classes,
        selectedLevel: '12',
        selectedClassId: 'c12a',
      );
      expect(class12Ipa1.map((s) => s['id']), ['s1']);

      final specificStudent = filterStudentsHierarchy(
        students: students,
        classes: classes,
        selectedLevel: '12',
        selectedClassId: 'c12b',
        selectedStudentId: 's2',
      );
      expect(specificStudent.map((s) => s['full_name']), ['Budi Santoso']);

      final searched = filterStudentsHierarchy(
        students: students,
        classes: classes,
        searchQuery: 'rani',
      );
      expect(searched.map((s) => s['id']), ['s3']);
    });
  });
}
