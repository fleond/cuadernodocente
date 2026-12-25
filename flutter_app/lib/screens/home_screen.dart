import 'package:flutter/material.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import 'observer_screen.dart';
import 'planner_screen.dart';
import 'recoveries_screen.dart';
import 'reports_screen.dart';
import 'roulette_screen.dart';
import 'schedule_screen.dart';
import 'students_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppController ctrl;
  final ValueChanged<int> onNavigateTab;

  const HomeScreen({
    super.key,
    required this.ctrl,
    required this.onNavigateTab,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final course = ctrl.currentCourse;

    if (course == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Aún no hay cursos',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Carga los datos de ejemplo o importa tu copia JSON desde Más.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: ctrl.loadDemo,
                    child: const Text('Cargar datos de ejemplo (10-A)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final students = ctrl.currentStudents;
    final avg =
        GradeCalculator.courseAverage(ctrl.yearData, course.id, ctrl.period);
    final risk = GradeCalculator.atRiskStudents(
      ctrl.yearData,
      course.id,
      ctrl.period,
      ctrl.state.settings.pass,
    );
    final att = GradeCalculator.attendanceForDate(
      ctrl.yearData,
      course.id,
      ctrl.selectedDate,
    );
    final obsCount = ctrl.observationsForCurrentCourse().length;
    final pendingNotices = ctrl.pendingNotices;
    final curClass = ctrl.currentOrNextClass();
    final courseNames = {for (final c in ctrl.yearData.courses) c.id: c.name};

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (pendingNotices.isNotEmpty)
          Card(
            color: const Color(0xFFFEF3C7),
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              dense: true,
              leading: const Icon(
                Icons.notifications_active_outlined,
                color: Color(0xFF8A4B00),
              ),
              title: Text(
                '${pendingNotices.length} aviso(s) listos para enviar a acudientes',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF8A4B00),
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: Color(0xFF8A4B00)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReportsScreen(ctrl: ctrl, initialTab: 'av'),
                ),
              ),
            ),
          ),
        if (curClass != null)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              dense: true,
              leading: Icon(Icons.schedule, color: cs.primary),
              title: Text(
                '${curClass.isNow ? "Clase en curso" : "Siguiente clase"}: ${courseNames[curClass.block.courseId] ?? "Curso"}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${curClass.block.start}–${curClass.block.end}${curClass.block.room.isNotEmpty ? " · ${curClass.block.room}" : ""}',
              ),
              trailing: TextButton(
                onPressed: () {
                  ctrl.selectCourse(curClass.block.courseId);
                  onNavigateTab(2);
                },
                child: const Text('Lista'),
              ),
            ),
          ),
        Text(
          'Año ${ctrl.state.year} · Periodo ${ctrl.period}',
          style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
        ),
        if (ctrl.state.settings.docente.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            'Hola, ${ctrl.state.settings.docente}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ctrl.yearData.courses.map((c) {
              final selected = c.id == course.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(c.name),
                  selected: selected,
                  onSelected: (_) => ctrl.selectCourse(c.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cs.primary,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CURSO SELECCIONADO',
                style: TextStyle(
                  color: cs.onPrimary.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${course.subject.isEmpty ? "Asignatura" : course.subject} · ${course.name}',
                style: TextStyle(
                  color: cs.onPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${students.length} estudiantes · Promedio P${ctrl.period}: ${GradeCalculator.formatNote(avg)}',
                style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.9)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.surface,
                        foregroundColor: cs.primary,
                      ),
                      onPressed: () => onNavigateTab(2),
                      child: const Text('Tomar asistencia'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: cs.onPrimary,
                        side: BorderSide(color: cs.onPrimary, width: 1.5),
                      ),
                      onPressed: () => onNavigateTab(1),
                      child: const Text('Ver notas'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Promedio',
                value: GradeCalculator.formatNote(avg),
                color: cs.primaryContainer,
                textColor: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiTile(
                label: 'En riesgo',
                value: '${risk.length}',
                color: risk.isEmpty
                    ? cs.secondaryContainer
                    : cs.errorContainer,
                textColor: risk.isEmpty
                    ? cs.onSecondaryContainer
                    : cs.onErrorContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiTile(
                label: 'Presentes',
                value: '${att.present}/${students.length}',
                color: cs.tertiaryContainer,
                textColor: cs.onTertiaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiTile(
                label: 'Observador',
                value: '$obsCount',
                color: cs.surfaceContainerHighest,
                textColor: cs.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'Accesos rápidos',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.3,
          children: [
            _QuickCard(
              icon: Icons.schedule_outlined,
              label: 'Horario',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ScheduleScreen(ctrl: ctrl, onJumpTab: onNavigateTab),
                ),
              ),
            ),
            _QuickCard(
              icon: Icons.event_note_outlined,
              label: 'Planeación',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => PlannerScreen(ctrl: ctrl)),
              ),
            ),
            _QuickCard(
              icon: Icons.picture_as_pdf_outlined,
              label: 'Informes PDF',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ReportsScreen(ctrl: ctrl)),
              ),
            ),
            _QuickCard(
              icon: Icons.event_seat_outlined,
              label: 'Plano y lab.',
              onTap: () => onNavigateTab(3),
            ),
            _QuickCard(
              icon: Icons.policy_outlined,
              label: 'Observador',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ObserverScreen(ctrl: ctrl),
                ),
              ),
            ),
            _QuickCard(
              icon: Icons.people_outline,
              label: 'Estudiantes',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StudentsScreen(ctrl: ctrl),
                ),
              ),
            ),
            _QuickCard(
              icon: Icons.casino_outlined,
              label: 'Ruleta',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RouletteScreen(ctrl: ctrl),
                ),
              ),
            ),
            _QuickCard(
              icon: Icons.trending_up,
              label: 'Nivelaciones',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RecoveriesScreen(ctrl: ctrl),
                ),
              ),
            ),
            _QuickCard(
              icon: Icons.palette_outlined,
              label: 'Temas e importar',
              onTap: () => onNavigateTab(4),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color textColor;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
