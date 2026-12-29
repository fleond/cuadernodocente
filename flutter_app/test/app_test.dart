import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cuaderno_docente_flutter/data/demo_data.dart';
import 'package:cuaderno_docente_flutter/main.dart';
import 'package:cuaderno_docente_flutter/models/models.dart';
import 'package:cuaderno_docente_flutter/services/drive_sync_service.dart';
import 'package:cuaderno_docente_flutter/services/excel_export_service.dart';
import 'package:cuaderno_docente_flutter/services/grade_calculator.dart';
import 'package:cuaderno_docente_flutter/services/notice_service.dart';
import 'package:cuaderno_docente_flutter/services/pdf_service.dart';
import 'package:cuaderno_docente_flutter/services/reminder_service.dart';
import 'package:cuaderno_docente_flutter/state/app_controller.dart';

void main() {
  test('Calcula definitiva ponderada, no presentes (1,0*), exenciones y recuperaciones',
      () {
    final y = YearData(
      courses: [const Course(id: 'c1', name: '10-A', subject: 'Química')],
      students: [
        const Student(
          id: 's1',
          courseId: 'c1',
          name: 'Ana María Rojas',
          ing: '2026-02-01',
        ),
      ],
      categories: {
        'c1': [
          const GradeCategory(id: 'k1', name: 'Tareas', pct: 40),
          const GradeCategory(id: 'k2', name: 'Evaluación', pct: 60),
        ],
      },
      activities: [
        const Activity(
          id: 'a0',
          courseId: 'c1',
          catId: 'k1',
          period: 1,
          name: 'Diagnóstico',
          date: '2026-01-20', // anterior a fecha de ingreso -> EX automático
        ),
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
      grades: {'a1|s1': 4.0},
      att: {
        'c1': {
          '2026-03-10': {
            's1': const AttendanceEntry(status: 'A'), // sin justificar -> 1,0*
          },
        },
      },
    );

    expect(GradeCalculator.effectiveGrade(y, y.activities[0], 's1').kind, 'ex');
    final efAbs = GradeCalculator.effectiveGrade(y, y.activities[2], 's1');
    expect(efAbs.kind, 'min');
    expect(efAbs.value, 1.0);

    // 4.0 * 0.4 + 1.0 * 0.6 = 2.2
    expect(GradeCalculator.finalGrade(y, 's1', 'c1', 1), 2.2);

    // Recuperación con regla cap (tope 3,0)
    y.recoveries.add(const Recovery(
      id: 'r1',
      studentId: 's1',
      period: 1,
      type: 'Recuperación',
      prev: 2.2,
      nueva: 4.2,
      rule: 'cap',
      date: '2026-03-20',
    ));
    final info = GradeCalculator.finalGradeInfo(y, 's1', 'c1', 1, passMark: 3.0);
    expect(info.recovered, isTrue);
    expect(info.base, 2.2);
    expect(info.value, 3.0);

    // Justificar la falta en asistencia exime automáticamente Examen 1
    y.att['c1']!['2026-03-10']!['s1'] =
        const AttendanceEntry(status: 'A', excuse: 'Incapacidad médica');
    expect(GradeCalculator.effectiveGrade(y, y.activities[2], 's1').kind, 'ex');
  });

  test('Orden por apellido respeta partículas e importa listas masivas', () {
    final ctrl = AppController();
    ctrl.addCourse('11-A', 'Física');
    final n = ctrl.importStudentsFromText(
      'Juan de la Cruz Gómez; Ana Gómez; 3100001111; ana@test.com\n'
      'Sofía Álvarez Pérez; Luis Álvarez; 3100002222',
    );
    expect(n, 2);

    ctrl.setOrderMode('apellido');
    final ordered = ctrl.currentStudents;
    expect(ctrl.displayName(ordered.first), startsWith('Álvarez'));
  });

  test('Importa copias JSON reales de Cuaderno del docente v1.3.0 con labs y recuperaciones',
      () {
    final legacyBackup = jsonEncode({
      'app': 'cuaderno-docente',
      'v': 2,
      'data': {
        'v': 2,
        'year': '2026',
        'labs': [
          {
            'id': 'lab1',
            'name': 'Lab Química',
            'mesas': 3,
            'puestos': 4,
            'sillas': [4, 4, 4],
          },
        ],
        'settings': {
          'docente': 'Prof. Prueba',
          'pass': 3.0,
          'absMin': 1.0,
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
            'missing': {'a1|s2': 1},
            'exempt': {
              'a1|s3': {'r': 'med', 'n': 'Grip', 'd': '2026-05-01'},
            },
            'recoveries': [
              {
                'id': 'r1',
                'sid': 's1',
                'period': 2,
                'type': 'Nivelación',
                'prev': 2.5,
                'nueva': 3.8,
                'rule': 'avg',
                'date': '2026-05-10',
              },
            ],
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
    expect(ctrl.state.labs.first.name, 'Lab Química');
    expect(ctrl.yearData.recoveries.length, 1);
    expect(ctrl.yearData.exempt['a1|s3']?.reason, 'med');
  });

  test('Genera equipos equilibrados y equipos por mesas del laboratorio', () {
    final ctrl = AppController();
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

    final lab = ctrl.currentLab!;
    ctrl.generateTeams(
      mode: 'lab',
      value: 4,
      strategy: 'lab',
      onlyPresentToday: false,
      lab: lab,
    );
    expect(ctrl.currentGroups, isNotNull);
    expect(ctrl.currentGroups!.teams.length, 2); // 12 estudiantes en mesas de 6
  });

  test('Horario sin cruces, planeación vinculada a notas, avisos y PDFs nativos',
      () async {
    final ctrl = AppController();
    final course = ctrl.currentCourse!;
    final stu = ctrl.currentStudents.first;

    // Horario: detectar cruce con bloque de lunes 07:00-08:50
    final overlapErr = ctrl.saveScheduleBlocks(
      days: [1],
      start: '08:00',
      end: '09:00',
      courseId: course.id,
    );
    expect(overlapErr, isNotNull);
    expect(ctrl.weeklyScheduleMinutes(), greaterThan(0));

    // Planeación vinculada a Notas
    final beforeActs = ctrl.yearData.activities.length;
    ctrl.addPlanItems(
      courseIds: [course.id],
      title: 'Taller de estequiometría',
      kind: 'actividad',
      date: '2026-10-15',
      createGradedActivity: true,
    );
    expect(ctrl.yearData.activities.length, beforeActs + 1);

    // Avisos automáticos y plantilla rellenada
    ctrl.setAttendanceStatus(stu.id, 'A', dateIso: '2026-10-15');
    expect(ctrl.pendingNotices, isNotEmpty);
    final msg = NoticeService.fillTemplate(
      state: ctrl.state,
      template: NoticeService.templateText(ctrl.state, 'notas'),
      student: stu,
      course: course,
      period: ctrl.period,
    );
    expect(msg, contains(stu.name));
    expect(msg, contains(course.name));

    // Generación real de los 5 PDFs nativos (cabecera %PDF-)
    final pdf1 = await PdfService.buildStudentReportPdf(
      state: ctrl.state,
      student: stu,
      course: course,
      period: ctrl.period,
    );
    final pdf2 = await PdfService.buildObserverPdf(
      state: ctrl.state,
      course: course,
      student: stu,
    );
    final pdf3 = await PdfService.buildSeatingPdf(
      state: ctrl.state,
      course: course,
      layout: ctrl.salonLayout(),
      flipped: true,
    );
    final pdf4 = await PdfService.buildGroupsPdf(
      state: ctrl.state,
      course: course,
      groups: ctrl.currentGroups!,
      period: ctrl.period,
    );
    final pdf5 = await PdfService.buildPlannerPdf(
      state: ctrl.state,
      title: 'Planeación 2026',
      items: ctrl.yearData.plan,
    );
    for (final bytes in [pdf1, pdf2, pdf3, pdf4, pdf5]) {
      expect(bytes.length, greaterThan(500));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    }
  });

  test('DriveSyncService: PKCE S256, CD-SYNC, HLC merge y detección de conflictos',
      () {
    final pk = DriveSyncService.pkcePair();
    expect(pk.method, 'S256');
    expect(pk.verifier.length, greaterThanOrEqualTo(43));
    expect(pk.challenge.isNotEmpty, isTrue);

    final code = DriveSyncService.encodeConfig(SyncAuth(
      clientId: '123.apps.googleusercontent.com',
      clientSecret: 'sec_abc',
      mode: 'pkce',
      tag: 'Laura Gómez',
    ));
    expect(code, startsWith('CD-SYNC:'));
    final dec = DriveSyncService.decodeConfig(code);
    expect(dec.clientId, '123.apps.googleusercontent.com');
    expect(dec.clientSecret, 'sec_abc');
    expect(dec.tag, 'laura-gomez');

    // Round-trip flattenState / computeMerge + conflicto concurrente
    final sA = buildDemoState();
    final smA = SyncMeta();
    final firstMerge = DriveSyncService.computeMerge(sA, smA, null, 1000000);
    expect(firstMerge.needUpload, isTrue);
    smA.items.forEach((k, v) {
      if (v.length >= 4) v[3] = v[1];
    });

    final sB = AppState.empty();
    final smB = SyncMeta();
    final syncB =
        DriveSyncService.computeMerge(sB, smB, firstMerge.payload, 1001000);
    expect(syncB.adopted, greaterThan(5));
    expect(sB.currentYear.courses.first.name, '10-A');
    expect(sB.currentYear.groups['c_10a']?.teams.length, 3);
  });

  test('DriveSyncService: loopback PKCE responde /callback e ignora /favicon.ico',
      () async {
    final mockClient = MockClient((req) async {
      expect(req.url.toString(), 'https://oauth2.googleapis.com/token');
      expect(req.bodyFields['code'], 'demo_auth_code');
      expect(req.bodyFields['redirect_uri'], endsWith('/callback'));
      return http.Response(
        jsonEncode({
          'access_token': 'acc_123',
          'refresh_token': 'ref_456',
          'expires_in': 3600,
        }),
        200,
      );
    });

    final auth = SyncAuth(
      clientId: 'demo-client.apps.googleusercontent.com',
      clientSecret: 'demo-secret',
    );

    Future<void>? browserSim;
    final connected = await DriveSyncService.connectPkceLoopback(
      auth,
      client: mockClient,
      onLaunchUrl: (authUri) async {
        final redir = Uri.parse(authUri.queryParameters['redirect_uri']!);
        final st = authUri.queryParameters['state']!;
        expect(redir.path, '/callback');

        browserSim = Future<void>(() async {
          Future<String> rawGet(String pathAndQuery) async {
            final sock = await Socket.connect('127.0.0.1', redir.port);
            try {
              sock.write(
                'GET $pathAndQuery HTTP/1.1\r\n'
                'Host: 127.0.0.1:${redir.port}\r\n'
                'Connection: close\r\n\r\n',
              );
              await sock.flush();
              return await utf8.decoder.bind(sock).join();
            } finally {
              sock.destroy();
            }
          }

          // 1. Petición de favicon debe recibir 404 sin romper la espera
          final favRaw = await rawGet('/favicon.ico');
          expect(favRaw, startsWith('HTTP/1.1 404'));

          // 2. Callback real de Google debe responder 200 HTML verificado tras canje de token
          final cbRaw = await rawGet('${redir.path}?code=demo_auth_code&state=$st');
          expect(cbRaw, startsWith('HTTP/1.1 200'));
          expect(cbRaw, contains('Cuenta conectada con éxito'));
        });
      },
    );
    await browserSim;

    expect(connected.isConnected, isTrue);
    expect(connected.refreshToken, 'ref_456');
    expect(connected.accessToken, 'acc_123');
  });

  test('Años lectivos, multiusuario con PIN y snapshots locales', () async {
    final ctrl = AppController();
    final created = ctrl.createYear(
      '2027',
      copyFromYear: ctrl.state.year,
      copyCourses: true,
      copyCats: true,
      copySched: true,
      copyStudents: false,
    );
    expect(created, '2027');
    expect(ctrl.yearData.courses.length, 1);
    expect(ctrl.yearData.students, isEmpty);

    ctrl.takeSnapshot('Respaldo prueba');
    expect(ctrl.snapshots, isNotEmpty);

    await ctrl.saveProfile(name: 'Prof. Laura', pin: '1234');
    final laura = ctrl.profiles.last;
    expect(laura.hasPin, isTrue);
    expect(AppController.verifyPin(laura, '1234'), isTrue);
    expect(AppController.verifyPin(laura, '9999'), isFalse);
  });

  test('Escala SIEE, rúbricas ponderadas, sincronización de rúbricas y recordatorios',
      () {
    final ctrl = AppController();
    final scale = ctrl.state.settings.scale;
    expect(GradeCalculator.levelForGrade(4.8, scale)?.label, 'Superior');
    expect(GradeCalculator.levelForGrade(4.2, scale)?.label, 'Alto');
    expect(GradeCalculator.levelForGrade(3.2, scale)?.label, 'Básico');
    expect(GradeCalculator.levelForGrade(2.5, scale)?.label, 'Bajo');

    final dist = GradeCalculator.scaleDistribution(
      ctrl.yearData,
      ctrl.currentCourse!.id,
      ctrl.period,
      ctrl.state.settings,
    );
    expect(dist.length, 4);

    // Rúbrica ponderada y guardado de evaluación
    final rub = Rubric.sampleRubric();
    ctrl.addRubric(rub);
    final sel = {
      rub.criteria[0].id: 'sup', // 5.0 * 40
      rub.criteria[1].id: 'alt', // 4.2 * 35
      rub.criteria[2].id: 'bas', // 3.3 * 25
    };
    final score = GradeCalculator.scoreRubric(rub, sel);
    // (200 + 147 + 82.5) / 100 = 4.295 -> 4.3
    expect(score, 4.3);

    final act = ctrl.yearData.activities.first;
    final stu = ctrl.currentStudents.first;
    ctrl.saveRubricEval(
      act.id,
      stu.id,
      RubricEval(
        rubricId: rub.id,
        selections: sel,
        note: 'Buen dominio del tema',
        score: score!,
      ),
    );
    expect(ctrl.yearData.grades['${act.id}|${stu.id}'], 4.3);

    final fb = GradeCalculator.formatRubricFeedback(
      rub,
      ctrl.rubricEvalFor(act.id, stu.id)!,
      studentName: stu.name,
      activityName: act.name,
      scale: scale,
    );
    expect(fb, contains('Alto'));
    expect(fb, contains('Dominio conceptual'));

    // Round-trip de sincronización Drive incluyendo rúbrica y evaluación
    final smA = SyncMeta();
    final mergedA = DriveSyncService.computeMerge(ctrl.state, smA, null, 2000000);
    final sB = AppState.empty();
    final smB = SyncMeta();
    DriveSyncService.computeMerge(sB, smB, mergedA.payload, 2001000);
    expect(sB.rubrics.length, 1);
    expect(sB.currentYear.rubricEvals['${act.id}|${stu.id}']?.score, 4.3);

    // Cálculo de próxima notificación semanal (lunes 07:00 con 10 min antes -> 06:50)
    final mondayMorning = DateTime(2026, 3, 2, 6, 30); // Lunes 06:30
    final next = ReminderService.computeNextWeeklyTrigger(
      weekday: DateTime.monday,
      hhmm: '07:00',
      minutesBefore: 10,
      now: mondayMorning,
    );
    expect(next, DateTime(2026, 3, 2, 6, 50));

    // Nivelación y corrección por nota (GradeMod) + sincronización Drive
    ctrl.setGrade(act.id, stu.id, 2.2);
    final nivScore = ctrl.setGradeWithMode(
      activityId: act.id,
      studentId: stu.id,
      note: 4.5,
      mode: 'niv',
      rule: 'cap',
      obs: 'Sustentación',
    );
    expect(nivScore, 3.0);
    expect(ctrl.gradeModFor(act.id, stu.id)?.kind, 'niv');
    expect(ctrl.gradeModFor(act.id, stu.id)?.prev, 2.2);

    final corScore = ctrl.setGradeWithMode(
      activityId: act.id,
      studentId: stu.id,
      note: 4.1,
      mode: 'cor',
      obs: 'Revisión de punto 3',
    );
    expect(corScore, 4.1);
    expect(ctrl.gradeModFor(act.id, stu.id)?.kind, 'cor');

    // Comentarios por nota y comentario del periodo por estudiante + Drive sync
    ctrl.setGradeNote(act.id, stu.id, 'Excelente presentación oral');
    ctrl.setPeriodComment(
      ctrl.currentCourse!.id,
      ctrl.period,
      stu.id,
      'Mantiene gran progreso y constancia',
    );
    expect(ctrl.gradeNoteFor(act.id, stu.id), 'Excelente presentación oral');
    expect(
      ctrl.periodCommentFor(ctrl.currentCourse!.id, ctrl.period, stu.id),
      'Mantiene gran progreso y constancia',
    );

    final smC = SyncMeta();
    final mergedC = DriveSyncService.computeMerge(ctrl.state, smC, null, 2002000);
    final sC = AppState.empty();
    DriveSyncService.computeMerge(sC, SyncMeta(), mergedC.payload, 2003000);
    expect(sC.currentYear.gradeMods['${act.id}|${stu.id}']?.kind, 'cor');
    expect(sC.currentYear.gradeMods['${act.id}|${stu.id}']?.prev, 2.2);
    expect(
      sC.currentYear.gradeNotes['${act.id}|${stu.id}'],
      'Excelente presentación oral',
    );
    expect(
      sC.currentYear.periodComments['${ctrl.currentCourse!.id}|${ctrl.period}|${stu.id}'],
      'Mantiene gran progreso y constancia',
    );
  });

  test('Conteo 1-toque, Criterios/DBA, Diario, Festivos, Evolución y Excel .xlsx',
      () {
    final ctrl = AppController();
    final course = ctrl.currentCourse!;
    final stu = ctrl.currentStudents.first;

    // 1. Criterios / Competencias / DBA
    ctrl.loadSampleCriteria();
    expect(ctrl.state.criteria.length, greaterThanOrEqualTo(4));
    final critA = ctrl.state.criteria.first;

    // 2. Actividad tipo conteo (✓ 0/4) + 1 toque suma +1
    final cntAct = ctrl.addActivity(
      'Cuaderno de clase',
      kind: 'count',
      targetCount: 4,
      criteriaIds: [critA.id],
    )!;
    expect(cntAct.isCount, isTrue);
    final r1 = ctrl.incrementActivityCount(cntAct, stu.id);
    expect(r1.count, 1);
    expect(r1.score, 2.0); // 1.0 + (1/4)*4.0
    final r2 = ctrl.incrementActivityCount(cntAct, stu.id);
    expect(r2.count, 2);
    expect(r2.score, 3.0);
    ctrl.setActivityCount(cntAct, stu.id, 4);
    final rMax = ctrl.incrementActivityCount(cntAct, stu.id);
    expect(rMax.alreadyMax, isTrue);
    expect(rMax.score, 5.0);

    // Promedio por criterio
    final critAvgs = GradeCalculator.studentCriteriaAverages(
      ctrl.yearData,
      ctrl.state.criteria,
      stu.id,
      course.id,
      ctrl.period,
      absMin: ctrl.state.settings.absMin,
    );
    expect(critAvgs.length, 1);
    expect(critAvgs.first.criterion.id, critA.id);
    expect(critAvgs.first.average, 5.0);

    // 3. Diario de clase
    ctrl.saveJournalEntry(ClassJournalEntry(
      id: genUid(),
      courseId: course.id,
      date: '2026-04-15',
      period: 2,
      topic: 'Fracciones equivalentes y taller práctico',
      pending: 'Revisar ejercicios 4 y 5',
      notes: 'Buen ritmo del grupo',
      status: 'hecha',
      ts: 123456,
    ));
    expect(ctrl.journalEntries(courseId: course.id).length, 1);

    // 4. Festivos de Colombia + rango de receso
    final loadedHol = ctrl.preloadColombianHolidays();
    expect(loadedHol, greaterThanOrEqualTo(17));
    expect(ctrl.holidayForDate('${ctrl.state.year}-07-20')?.name,
        contains('Independencia'));
    final recAdded = ctrl.addHolidayRange(
      '${ctrl.state.year}-10-05',
      '${ctrl.state.year}-10-09',
      'Semana de receso',
      'receso',
    );
    expect(recAdded, 5);

    // 5. Evolución por periodo
    final evo = GradeCalculator.studentPeriodEvolution(
      ctrl.yearData,
      stu.id,
      course.id,
      ctrl.state.settings,
    );
    expect(evo.length, ctrl.state.settings.nper);

    // 6. Exportación nativa Excel (.xlsx) válida (firma PKZIP + OOXML)
    final xlsxBytes = ExcelExportService.buildCourseWorkbookBytes(
      state: ctrl.state,
      course: course,
      period: ctrl.period,
    );
    expect(xlsxBytes.length, greaterThan(1000));
    expect(xlsxBytes[0], 0x50); // 'P'
    expect(xlsxBytes[1], 0x4B); // 'K'

    // 7. Round-trip Drive sync con conteos, criterios, diario y festivos
    final merged =
        DriveSyncService.computeMerge(ctrl.state, SyncMeta(), null, 3000000);
    final remote = AppState.empty();
    DriveSyncService.computeMerge(remote, SyncMeta(), merged.payload, 3001000);
    expect(remote.criteria.length, ctrl.state.criteria.length);
    expect(remote.currentYear.activityCounts['${cntAct.id}|${stu.id}'], 4);
    expect(remote.currentYear.journal.length, 1);
    expect(remote.currentYear.holidays.length, ctrl.yearData.holidays.length);
  });

  testWidgets('Renderiza estilos Moderno y Cuaderno Tinta y navega pestañas',
      (tester) async {
    final ctrl = AppController();
    await tester.pumpWidget(CuadernoFlutterApp(controller: ctrl));
    await tester.pumpAndSettle();

    expect(find.textContaining('Promedio P'), findsOneWidget);
    expect(find.text('Analítica del curso'), findsOneWidget);

    // Cambiar al estilo Cuaderno Tinta (Imagen 3)
    ctrl.setTheme('tinta');
    await tester.pumpAndSettle();
    expect(find.text('INICIO'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Desempeños (Escala SIEE)'), findsOneWidget);

    await tester.tap(find.text('Notas').last);
    await tester.pumpAndSettle();
    // La Planilla interactiva es ahora la pantalla principal de Notas
    expect(find.text('Nueva nota'), findsOneWidget);
    expect(find.text('Estudiante'), findsOneWidget);
    expect(find.textContaining('Tareas ('), findsOneWidget);
    expect(find.text('Comentarios'), findsOneWidget);

    await tester.tap(find.text('Plano').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laboratorio'));
    await tester.pumpAndSettle();
    expect(find.text('Mesa 1'), findsOneWidget);

    // Búsqueda global desde el AppBar
    await tester.tap(find.byTooltip('Buscar en todo el año'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ana');
    await tester.pumpAndSettle();
    expect(find.textContaining('Estudiantes ('), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Pantalla Acerca de desde Más
    await tester.tap(find.text('Más').last);
    await tester.pumpAndSettle();
    expect(find.text('Diario de clase'), findsOneWidget);
    expect(find.text('Festivos y días inhábiles'), findsOneWidget);
    expect(find.text('Criterios y competencias / DBA'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Acerca de y diagnóstico'),
      200,
    );
    await tester.tap(find.text('Acerca de y diagnóstico'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Versión 2.4.0'), findsOneWidget);
  });
}
