import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/services/classroom_list.dart';
import 'package:smart_prof/features/classrooms/services/classroom_validator.dart';

Classroom _classroom(int id, String name, String year, [int? capacity]) =>
    Classroom(
      id: id,
      name: name,
      level: '7ème année',
      schoolYear: year,
      capacity: capacity,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  final all = [
    _classroom(1, '7ème A', '2026-2027', 40),
    _classroom(2, '7ème B', '2026-2027'),
    _classroom(3, '7ème A', '2025-2026', 30),
  ];

  test('recherche sans accents et filtre par année', () {
    expect(filterClassrooms(all, query: '7EME a').length, 2);
    expect(
      filterClassrooms(all, query: 'a', schoolYear: '2025-2026').single.id,
      3,
    );
    expect(filterClassrooms(all, query: 'zzz').length, 0);
    expect(filterClassrooms(all, query: 'annee').length, 3);
  });

  test('la lettre de la classe n’est pas confondue avec « année »', () {
    final ids = filterClassrooms(all, query: '7ème A').map((c) => c.id);
    expect(ids.toList(), [1, 3]);
    expect(filterClassrooms(all, query: '7ème B').single.id, 2);
    expect(filterClassrooms(all, query: '7ème an').length, 3);
    expect(filterClassrooms(all, query: '7è').length, 3);
  });

  test('additionne seulement les effectifs renseignés', () {
    expect(totalCapacity(all), 70);
    expect(totalCapacity([all[1]]), isNull);
  });

  test('le champ effectif est facultatif mais contrôlé', () {
    expect(ClassroomValidator.capacityText(''), isNull);
    expect(ClassroomValidator.capacityText('45'), isNull);
    expect(ClassroomValidator.capacityText('0'), isNotNull);
    expect(ClassroomValidator.capacityText('abc'), isNotNull);
    expect(ClassroomValidator.capacityText('9999'), isNotNull);
  });
}
