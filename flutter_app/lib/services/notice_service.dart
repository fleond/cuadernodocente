import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import 'grade_calculator.dart';

class NoticeService {
  static const Map<String, ({String name, String text})> reportTemplates = {
    'inasistencia': (
      name: 'Inasistencia',
      text:
          'Estimado(a) [Acudiente]: le informamos que [Estudiante], del curso [Curso], registra [Faltas] inasistencia(s), [Retardos] retardo(s) y [Evasiones] evasión(es) de clase en [Asignatura] hasta el [Fecha]. Agradecemos su apoyo y quedamos atentos a cualquier novedad. Cordialmente, [Docente].',
    ),
    'notas': (
      name: 'Notas del periodo',
      text:
          'Estimado(a) [Acudiente]: le compartimos el reporte del periodo [Periodo] de [Estudiante] ([Curso]) en [Asignatura]. Nota definitiva: [Nota]. [Detalle] Cordialmente, [Docente].',
    ),
    'rendimiento': (
      name: 'Bajo rendimiento',
      text:
          'Estimado(a) [Acudiente]: le escribimos porque [Estudiante] ([Curso]) presenta una nota definitiva de [Nota] en [Asignatura] en el periodo [Periodo], por debajo del mínimo aprobatorio. Podemos acordar un plan de nivelación y agradecemos su acompañamiento. Cordialmente, [Docente].',
    ),
    'uniforme': (
      name: 'Incumple uniforme',
      text:
          'Estimado(a) [Acudiente]: le informamos que [Estudiante] ([Curso]) ha incumplido con el uniforme en [Uniforme] ocasión(es). Le pedimos su apoyo para el cumplimiento del manual de convivencia. Cordialmente, [Docente].',
    ),
    'felicitacion': (
      name: 'Felicitación',
      text:
          'Estimado(a) [Acudiente]: queremos felicitar a [Estudiante] ([Curso]) por su excelente desempeño en [Asignatura]: nota definitiva [Nota] en el periodo [Periodo]. Cordialmente, [Docente].',
    ),
  };

  static const Map<String, ({String name, String label, String text})>
      eventTemplates = {
    'ret': (
      name: 'Retardo',
      label: 'Retardo',
      text:
          'Estimado(a) [Acudiente]: le informamos que hoy [Fecha] [Estudiante] ([Curso]) llegó tarde a la clase de [Asignatura]. Agradecemos su apoyo con la puntualidad. Cordialmente, [Docente].',
    ),
    'aus': (
      name: 'Inasistencia',
      label: 'Inasistencia',
      text:
          'Estimado(a) [Acudiente]: le informamos que hoy [Fecha] [Estudiante] ([Curso]) no asistió a la clase de [Asignatura]. Le pedimos presentar la excusa correspondiente. Cordialmente, [Docente].',
    ),
    'eva': (
      name: 'Evasión de clase',
      label: 'Evasión',
      text:
          'Estimado(a) [Acudiente]: le informamos que hoy [Fecha] [Estudiante] ([Curso]) estuvo en la institución pero no ingresó a la clase de [Asignatura]. Le pedimos conversar con él/ella y comunicarse con nosotros. Cordialmente, [Docente].',
    ),
    'uni': (
      name: 'Incumple uniforme',
      label: 'Uniforme',
      text:
          'Estimado(a) [Acudiente]: le informamos que hoy [Fecha] [Estudiante] ([Curso]) asistió sin el uniforme completo. [Observacion] Le pedimos su apoyo para el cumplimiento del manual de convivencia. Cordialmente, [Docente].',
    ),
    'nota': (
      name: 'Nota por debajo del mínimo',
      label: 'Nota baja',
      text:
          'Estimado(a) [Acudiente]: le informamos que [Estudiante] ([Curso]) obtuvo [NotaActividad] en [Actividad] de [Asignatura], por debajo del mínimo aprobatorio ([Minimo]). Agradecemos su acompañamiento. Cordialmente, [Docente].',
    ),
    'tarea': (
      name: 'Incumple tarea o actividad',
      label: 'Tarea',
      text:
          'Estimado(a) [Acudiente]: le informamos que [Estudiante] ([Curso]) no entregó la actividad [Actividad] de [Asignatura]. Le pedimos su apoyo para que se ponga al día. Cordialmente, [Docente].',
    ),
    'obs': (
      name: 'Observación de convivencia',
      label: 'Convivencia',
      text:
          'Estimado(a) [Acudiente]: le compartimos una observación registrada el [Fecha] sobre [Estudiante] ([Curso]) en [Asignatura]. [Observacion] Agradecemos su acompañamiento. Cordialmente, [Docente].',
    ),
  };

  static String templateText(AppState state, String key) {
    final custom = state.templates[key];
    if (custom != null) return custom;
    if (key.startsWith('ev_')) {
      return eventTemplates[key.substring(3)]?.text ?? '';
    }
    return reportTemplates[key]?.text ?? '';
  }

  static String fillTemplate({
    required AppState state,
    required String template,
    required Student student,
    required Course course,
    required int period,
    String? dateIso,
    String? activityId,
    String? obsId,
  }) {
    final y = state.currentYear;
    final set = state.settings;
    final dt = dateIso ?? GradeCalculator.todayIso();
    final def = GradeCalculator.finalGrade(
      y,
      student.id,
      course.id,
      period,
      passMark: set.pass,
      absMin: set.absMin,
    );
    final att = GradeCalculator.studentAttendancePeriod(
      y,
      student.id,
      course.id,
      period,
      set,
    );
    final cats = y.categories[course.id] ?? const <GradeCategory>[];
    final detail = cats
        .map((k) =>
            '${k.name} ${GradeCalculator.formatNote(GradeCalculator.categoryAverage(y, student.id, course.id, k.id, period, absMin: set.absMin))}')
        .join(' · ');

    Activity? act;
    if (activityId != null && activityId.isNotEmpty) {
      for (final a in y.activities) {
        if (a.id == activityId) {
          act = a;
          break;
        }
      }
    }
    Observation? obs;
    if (obsId != null && obsId.isNotEmpty) {
      for (final o in y.obs) {
        if (o.id == obsId) {
          obs = o;
          break;
        }
      }
    }
    final dayEntry = y.att[course.id]?[dt]?[student.id];
    final obsText = obs != null
        ? [
            if (obs.note.isNotEmpty) obs.note,
            if (obs.commitment.isNotEmpty) 'Compromiso: ${obs.commitment}',
          ].join('. ')
        : (dayEntry != null && dayEntry.uniformNote.isNotEmpty
            ? 'Observación: ${dayEntry.uniformNote}.'
            : '');

    final actNote = act != null
        ? GradeCalculator.formatNote(
            GradeCalculator.effectiveGrade(y, act, student.id,
                    absMin: set.absMin)
                .value,
          )
        : '';

    final vars = <String, String>{
      'Estudiante': student.name,
      'Acudiente':
          student.guardian.name.isEmpty ? 'acudiente' : student.guardian.name,
      'Curso': course.name,
      'Asignatura': course.subject.isNotEmpty
          ? course.subject
          : (set.asignatura.isNotEmpty ? set.asignatura : 'la asignatura'),
      'Faltas': '${att.absent}',
      'Retardos': '${att.late}',
      'Evasiones': '${att.skipped}',
      'Uniforme': '${att.uniformIssues}',
      'Nota': GradeCalculator.formatNote(def),
      'Periodo': '$period',
      'Fecha': dt,
      'Docente': set.docente.isEmpty ? 'su docente' : set.docente,
      'Detalle': detail.isEmpty ? '' : '($detail)',
      'Actividad': act?.name ?? 'la actividad',
      'NotaActividad': actNote,
      'Minimo': GradeCalculator.formatNote(set.pass),
      'Observacion': obsText,
    };

    return template.replaceAllMapped(
      RegExp(r'\[(\w+)\]'),
      (m) => vars[m.group(1)] ?? m.group(0)!,
    );
  }

  static String cleanPhone(Student s, String countryCode) {
    var digits = s.guardian.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10 && countryCode.isNotEmpty) {
      digits = '$countryCode$digits';
    }
    return digits;
  }

  static Future<bool> openWhatsApp(
    Student s,
    String countryCode,
    String message,
  ) async {
    final phone = cleanPhone(s, countryCode);
    if (phone.isEmpty) return false;
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openSms(
    Student s,
    String countryCode,
    String message,
  ) async {
    final phone = cleanPhone(s, countryCode);
    if (phone.isEmpty) return false;
    final uri = Uri.parse('sms:+$phone?body=${Uri.encodeComponent(message)}');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openEmail(
    Student s,
    String subject,
    String message,
  ) async {
    final email = s.guardian.email.trim();
    if (email.isEmpty) return false;
    final uri = Uri.parse(
      'mailto:$email?subject=${Uri.encodeComponent("$subject · ${s.name}")}&body=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
