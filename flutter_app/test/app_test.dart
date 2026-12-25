import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuaderno_docente_flutter/data/demo_data.dart';
import 'package:cuaderno_docente_flutter/main.dart';
import 'package:cuaderno_docente_flutter/models/models.dart';
import 'package:cuaderno_docente_flutter/services/grade_calculator.dart';
import 'package:cuaderno_docente_flutter/state/app_controller.dart';

void main() {
  test('Calcula definitiva ponderada y formato decimal con coma', () {
    final y = YearData(
      courses: [const Course(id: 'c1', name: '10-A', subject: 'Química')],
      students: [const Student(id: 's1', courseId: 'c1', name: 'Ana María')],
      categories: {
        'c1': [
          const GradeCategory(id: 'k1', name: 'Tareas', pct: 40),
          const GradeCategory(id: 'k2', name: 'Evaluación', pct: 60),
        ],
      },
      activities: [
        const Activity(
          id: 'a1',
          courseId: 'c1',
          catId: 'k1',
          period: 1,
          name: 'Tarea 1',
          date: '2026-03-01',
        ),
        const Activity(
          id: 'a2',
          courseId: 'c1',
          catId: 'k2',
          period: 1,
          name: 'Examen 1',
          date: '2026-03-10',
        ),
      ],
      grades: {'a1|s1': 5.0, 'a2|s1': 3.0},
    );

    final def = GradeCalculator.finalGrade(y, 's1', 'c1', 1);
    expect(def, 3.8);
    expect(GradeCalculator.formatNote(def), '3,8');
    expect(GradeCalculator.parseNote('4,5'), 4.5);
    expect(GradeCalculator.parseNote('6,0'), isNull);
  });

  test('Importa copias JSON reales de Cuaderno del docente v1.3.0', () {
    final legacyBackup = jsonEncode({
      'app': 'cuaderno-docente',
      'v': 2,
      'data': {
        'v': 2,
        'year': '2026',
        'settings': {
          'docente': 'Prof. Prueba',
          'pass': 3.0,
          'period': 2,
          'nper': 4,
          'tema': {'id': 'sepia'},
        },
        'years': {
          '2026': {
            'courses': [
              {'id': 'c1', 'name': '9-B', 'subject': 'Física'},
            ],
            'students': [
              {
                'id': 's1',
                'courseId': 'c1',
                'name': 'Laura Gómez',
                'pref': true,
                'g': {'name': 'Carlos Gómez', 'phone': '3101234567'},
              },
            ],
            'categories': {
              'c1': [
                {'id': 'k1', 'name': 'Talleres', 'pct': 100},
              ],
            },
            'activities': [
              {
                'id': 'a1',
                'courseId': 'c1',
                'catId': 'k1',
                'period': 2,
                'name': 'Taller 1',
                'date': '2026-05-01',
              },
            ],
            'grades': {'a1|s1': 4.6},
            'att': {
              'c1': {
                '2026-05-01': {
                  's1': {'s': 'P', 'uni': false},
                },
              },
            },
            'obs': [
              {
                'id': 'o1',
                'cid': 'c1',
                'sid': 's1',
                'date': '2026-05-01',
                'ts': 1000,
                'type': 'pos',
                'cat': 'part',
                'note': 'Excelente participación',
                'act': '',
                'ack': false,
              },
            ],
            'groups': {
              'c1': {
                'ts': 2000,
                'mode': 'size',
                'strat': 'bal',
                'teams': [
                  ['s1'],
                ],
              },
            },
          },
        },
      },
    });

    final ctrl = AppController();
    final msg = ctrl.importBackupJson(legacyBackup);
    expect(msg, contains('1 curso(s)'));
    expect(ctrl.state.year, '2026');
    expect(ctrl.currentCourse?.name, '9-B');
    expect(ctrl.currentStudents.single.pref, isTrue);
    expect(ctrl.observationsForCurrentCourse().length, 1);
    expect(ctrl.currentGroups?.teams.first, ['s1']);
  });

  test('Genera equipos equilibrados por promedio en serpentina', () {
    final demo = buildDemoState();
    final y = demo.currentYear;
    final students = GradeCalculator.activeStudents(y, 'c_10a');
    final teams = GradeCalculator.buildTeams(
      yearData: y,
      courseId: 'c_10a',
      period: demo.settings.period,
      pool: students,
      mode: 'size',
      value: 4,
      strategy: 'bal',
      random: Random(42),
    );
    expect(teams.length, 3);
    expect(teams.expand((t) => t).toSet().length, students.length);
  });

  testWidgets('Renderiza la app Flutter y permite navegar entre pestañas',
      (tester) async {
    final ctrl = AppController();
    await tester.pumpWidget(CuadernoFlutterApp(controller: ctrl));
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsWidgets);
    expect(find.textContaining('10-A'), findsWidgets);

    await tester.tap(find.text('Notas').last);
    await tester.pumpAndSettle();
    expect(find.text('Misma nota'), findsOneWidget);

    await tester.tap(find.text('Plano').last);
    await tester.pumpAndSettle();
    expect(find.text('Grupos'), findsOneWidget);
  });
}
