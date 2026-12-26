import '../models/models.dart';
import '../services/grade_calculator.dart';

AppState buildDemoState() {
  final state = AppState.empty();
  state.settings.docente = 'Docente de prueba';
  state.settings.asignatura = 'Química';
  state.settings.institucion = 'Institución Educativa';

  final y = state.currentYear;
  const course = Course(id: 'c_10a', name: '10-A', subject: 'Química');
  y.courses.add(course);

  final categories = const [
    GradeCategory(id: 'cat_tar', name: 'Tareas', pct: 20),
    GradeCategory(id: 'cat_tal', name: 'Talleres', pct: 20),
    GradeCategory(id: 'cat_lab', name: 'Laboratorio', pct: 25),
    GradeCategory(id: 'cat_qui', name: 'Quices', pct: 15),
    GradeCategory(id: 'cat_eva', name: 'Evaluación', pct: 20),
  ];
  y.categories[course.id] = List.of(categories);

  const nombres = [
    'Ana María Rojas',
    'Brayan Castillo',
    'Camila Duarte',
    'Daniel Escobar',
    'Valentina García',
    'Santiago Herrera',
    'Laura Jiménez',
    'Mateo Pardo',
    'Natalia Quintero',
    'Óscar Ramírez',
    'Paula Sánchez',
    'Tomás Vargas',
  ];

  final students = <Student>[];
  for (var i = 0; i < nombres.length; i++) {
    final n = nombres[i];
    students.add(Student(
      id: 's_${i + 1}',
      courseId: course.id,
      name: n,
      pref: i == 3 || i == 5,
      guardian: Guardian(
        name: 'Acudiente de ${n.split(' ').first}',
        rel: 'Madre',
        phone: '310000${1000 + i}',
      ),
    ));
  }
  y.students.addAll(students);

  final today = GradeCalculator.todayIso();
  var seed = 1;
  double nextSeed() {
    seed = (seed * 9301 + 49297) % 233280;
    return seed / 233280.0;
  }

  for (final cat in categories) {
    for (var j = 1; j <= 2; j++) {
      final act = Activity(
        id: 'a_${cat.id}_$j',
        courseId: course.id,
        catId: cat.id,
        period: state.settings.period,
        name: '${cat.name} $j',
        date: today,
      );
      y.activities.add(act);
      for (var i = 0; i < students.length; i++) {
        final bias = i == 3 ? -1.2 : 0.0;
        final raw = (3.2 + nextSeed() * 1.8 + bias).clamp(1.0, 5.0);
        y.grades['${act.id}|${students[i].id}'] = (raw * 10).round() / 10.0;
      }
    }
  }

  final now = DateTime.now();
  final courseAtt = <String, Map<String, AttendanceEntry>>{};
  for (var b = 0; b < 4; b++) {
    final dt = GradeCalculator.todayIso(now.subtract(Duration(days: b * 2)));
    final dayMap = <String, AttendanceEntry>{};
    for (var i = 0; i < students.length; i++) {
      final status = (i == 3 && b < 3) ? 'A' : ((i == 1 && b == 0) ? 'R' : 'P');
      dayMap[students[i].id] = AttendanceEntry(
        status: status,
        excuse: (i == 3 && b == 2) ? 'Cita médica' : null,
        uniform: i == 1 && b < 2,
        uniformNote: i == 1 ? 'Sin chaqueta' : '',
      );
    }
    courseAtt[dt] = dayMap;
  }
  y.att[course.id] = courseAtt;

  y.obs.addAll([
    Observation(
      id: 'o_1',
      courseId: course.id,
      studentId: students[0].id,
      date: today,
      ts: DateTime.now().millisecondsSinceEpoch - 3000,
      type: 'pos',
      cat: 'part',
      note: 'Explicó el procedimiento del laboratorio con claridad a su equipo.',
      by: state.settings.docente,
    ),
    Observation(
      id: 'o_2',
      courseId: course.id,
      studentId: students[3].id,
      date: today,
      ts: DateTime.now().millisecondsSinceEpoch - 2000,
      type: 'neg',
      cat: 'cel',
      note: 'Usó el celular durante la explicación pese al llamado previo.',
      commitment: 'Mantener el equipo guardado en la maleta durante clase.',
      by: state.settings.docente,
    ),
    Observation(
      id: 'o_3',
      courseId: course.id,
      studentId: students[1].id,
      date: today,
      ts: DateTime.now().millisecondsSinceEpoch - 1000,
      type: 'neu',
      cat: 'acuerdo',
      note: 'Se acordó entregar los talleres pendientes el próximo viernes.',
      commitment: 'Seguimiento en la siguiente clase.',
      ack: true,
      by: state.settings.docente,
    ),
  ]);

  y.groups[course.id] = CourseGroups(
    ts: DateTime.now().millisecondsSinceEpoch,
    mode: 'size',
    strat: 'bal',
    teams: [
      students.sublist(0, 4).map((s) => s.id).toList(),
      students.sublist(4, 8).map((s) => s.id).toList(),
      students.sublist(8, 12).map((s) => s.id).toList(),
    ],
  );

  y.sched.addAll([
    ScheduleBlock(
      id: 'hb_1',
      day: 1,
      start: '07:00',
      end: '08:50',
      courseId: course.id,
      subject: 'Química',
      room: 'Salón 204',
    ),
    ScheduleBlock(
      id: 'hb_2',
      day: 3,
      start: '09:15',
      end: '11:05',
      courseId: course.id,
      subject: 'Laboratorio de Química',
      room: 'Laboratorio A',
    ),
    ScheduleBlock(
      id: 'hb_3',
      day: 5,
      start: '11:10',
      end: '12:05',
      courseId: course.id,
      subject: 'Química',
      room: 'Salón 204',
    ),
  ]);

  final next2 = GradeCalculator.todayIso(now.add(const Duration(days: 2)));
  y.plan.addAll([
    PlanItem(
      id: 'pl_1',
      courseId: course.id,
      title: 'Práctica de titulación ácido-base',
      kind: 'actividad',
      date: today,
      desc: 'Trabajo en equipos por mesas en Laboratorio A.',
      created: DateTime.now().millisecondsSinceEpoch - 2000,
    ),
    PlanItem(
      id: 'pl_2',
      courseId: course.id,
      title: 'Quiz de balanceo de ecuaciones',
      kind: 'evaluacion',
      date: next2,
      desc: 'Evaluación individual de 20 minutos.',
      created: DateTime.now().millisecondsSinceEpoch - 1000,
    ),
  ]);

  return state;
}
