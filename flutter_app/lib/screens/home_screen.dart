import 'package:flutter/material.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/analytics_widgets.dart';
import 'holidays_screen.dart';
import 'journal_screen.dart';
import 'observer_screen.dart';
import 'planner_screen.dart';
import 'recoveries_screen.dart';
import 'reports_screen.dart';
import 'roulette_screen.dart';
import 'rubrics_screen.dart';
import 'schedule_screen.dart';
import 'students_screen.dart';
import 'users_screen.dart';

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
    final themeId = ctrl.state.settings.themeId;
    final isInk = AppTheme.isMinimalInk(themeId);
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
    final avg = GradeCalculator.courseAverage(
      ctrl.yearData,
      course.id,
      ctrl.period,
      passMark: ctrl.state.settings.pass,
      absMin: ctrl.state.settings.absMin,
    );
    final risk = GradeCalculator.atRiskStudents(
      ctrl.yearData,
      course.id,
      ctrl.period,
      ctrl.state.settings.pass,
      absMin: ctrl.state.settings.absMin,
      settings: ctrl.state.settings,
    );
    final gradedCount = students.where((s) {
      return GradeCalculator.finalGrade(
            ctrl.yearData,
            s.id,
            course.id,
            ctrl.period,
            passMark: ctrl.state.settings.pass,
            absMin: ctrl.state.settings.absMin,
          ) !=
          null;
    }).length;
    final passedCount = (gradedCount - risk.length).clamp(0, gradedCount);
    final passRatio = gradedCount > 0 ? passedCount / gradedCount : 0.0;

    final att = GradeCalculator.attendanceForDate(
      ctrl.yearData,
      course.id,
      ctrl.selectedDate,
    );
    final attRatio =
        students.isNotEmpty ? (att.present + att.late) / students.length : 0.0;

    final pendingNotices = ctrl.pendingNotices;
    final curClass = ctrl.currentOrNextClass();
    final courseNames = {for (final c in ctrl.yearData.courses) c.id: c.name};
    final cats = ctrl.currentCategories;
    final docente = ctrl.state.settings.docente.isEmpty
        ? ctrl.activeProfile.name
        : ctrl.state.settings.docente;
    final todayHoliday = ctrl.holidayForDate(GradeCalculator.todayIso());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        // Cabecera estilo Imagen 1 (avatar + saludo + campana de avisos)
        Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => UsersScreen(ctrl: ctrl)),
              ),
              child: CircleAvatar(
                radius: 21,
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                child: Text(
                  ctrl.activeProfile.initials,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Año ${ctrl.state.year} · Periodo ${ctrl.period}',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    docente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Avisos pendientes',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ReportsScreen(ctrl: ctrl, initialTab: 'av'),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_outlined),
                ),
                if (pendingNotices.isNotEmpty)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEC6B56),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${pendingNotices.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (todayHoliday != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: cs.tertiaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.event_busy, size: 18, color: cs.onTertiaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hoy es día inhábil: ${todayHoliday.name}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: cs.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        // Selector de cursos en chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ctrl.yearData.courses.map((c) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(c.name),
                  selected: c.id == course.id,
                  onSelected: (_) => ctrl.selectCourse(c.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        // Tarjeta Hero principal (Gradiente Fintech Imagen 1 / Tinta sólida Imagen 3)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: AppTheme.heroGradient(themeId, cs),
            borderRadius: BorderRadius.circular(22),
            boxShadow: isInk
                ? null
                : [
                    BoxShadow(
                      color: cs.primary.withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${course.subject.isEmpty ? "Asignatura" : course.subject} · ${course.name}',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${students.length} est.',
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    GradeCalculator.formatNote(avg),
                    style: TextStyle(
                      color: cs.onPrimary,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      'Promedio P${ctrl.period}',
                      style: TextStyle(
                        color: cs.onPrimary.withValues(alpha: 0.82),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _HeroStatPill(
                      label: 'Aprobados',
                      value: '$passedCount / $gradedCount',
                      accent: isInk ? Colors.white : const Color(0xFF4ADE80),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeroStatPill(
                      label: 'En riesgo',
                      value: '${risk.length}',
                      accent: isInk ? Colors.white : const Color(0xFFFCA5A5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HeroStatPill(
                      label: 'Hoy pres.',
                      value: '${att.present}/${students.length}',
                      accent: isInk ? Colors.white : const Color(0xFF93C5FD),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: passRatio,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation(
                    isInk ? Colors.white : const Color(0xFF34D399),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${(passRatio * 100).round()} % del curso aprobando el periodo ${ctrl.period}',
                style: TextStyle(
                  color: cs.onPrimary.withValues(alpha: 0.85),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4 acciones rápidas (Círculos Fintech Imagen 1 / Cuadrados minimalistas Imagen 3)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _CircleAction(
              icon: Icons.fact_check_outlined,
              label: 'Asistencia',
              color: isInk ? cs.primary : const Color(0xFF1EB980),
              outlined: isInk,
              onTap: () => onNavigateTab(2),
            ),
            _CircleAction(
              icon: Icons.grade_outlined,
              label: 'Notas',
              color: isInk ? cs.primary : cs.primary,
              outlined: isInk,
              onTap: () => onNavigateTab(1),
            ),
            _CircleAction(
              icon: Icons.event_seat_outlined,
              label: 'Plano',
              color: isInk ? cs.primary : const Color(0xFFEC6B56),
              outlined: isInk,
              onTap: () => onNavigateTab(3),
            ),
            _CircleAction(
              icon: Icons.casino_outlined,
              label: 'Ruleta',
              color: isInk ? cs.primary : const Color(0xFFE5B54F),
              outlined: isInk,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RouletteScreen(ctrl: ctrl)),
              ),
            ),
          ],
        ),

        if (curClass != null) ...[
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: cs.primaryContainer,
                child: Icon(Icons.schedule, color: cs.onPrimaryContainer),
              ),
              title: Text(
                '${curClass.isNow ? "Clase en curso" : "Siguiente clase"}: ${courseNames[curClass.block.courseId] ?? "Curso"}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${curClass.block.start}–${curClass.block.end}${curClass.block.room.isNotEmpty ? " · ${curClass.block.room}" : ""}',
              ),
              trailing: FilledButton.tonal(
                onPressed: () {
                  ctrl.selectCourse(curClass.block.courseId);
                  onNavigateTab(2);
                },
                child: const Text('Lista'),
              ),
            ),
          ),
        ],

        // Analíticas visuales adaptadas al tema (Imagen 1 & Imagen 3)
        const SizedBox(height: 16),
        const Text(
          'Analítica del curso',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),

        if (isInk)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  MinimalProgressCircle(
                    title: 'Aprobación',
                    centerText: '$passedCount/$gradedCount',
                    progress: passRatio,
                    color: cs.primary,
                  ),
                  MinimalProgressCircle(
                    title: 'Asistencia hoy',
                    centerText: '${att.present}/${students.length}',
                    progress: attRatio,
                    color: cs.primary,
                  ),
                  MinimalProgressCircle(
                    title: 'Observador',
                    centerText: '${ctrl.observationsForCurrentCourse().length}',
                    progress: (ctrl.observationsForCurrentCourse().length / 10)
                        .clamp(0.0, 1.0),
                    color: cs.primary,
                  ),
                ],
              ),
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Meta de aprobación',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  SemiCircleGauge(
                    progress: passRatio,
                    centerValue: '${(passRatio * 100).round()}%',
                    caption: '$passedCount de $gradedCount aprobando',
                    color: cs.primary,
                    trackColor: cs.surfaceContainerHighest,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          DonutStatsCard(
            title: 'Asistencia de hoy (${ctrl.selectedDate})',
            centerLabel: '${(attRatio * 100).round()}%',
            centerSub: 'Presentes',
            segments: [
              DonutSegment(
                label: 'Presentes',
                value: att.present.toDouble(),
                color: const Color(0xFF1EB980),
              ),
              DonutSegment(
                label: 'Faltas',
                value: att.absent.toDouble(),
                color: const Color(0xFFEC6B56),
              ),
              DonutSegment(
                label: 'Retardos',
                value: att.late.toDouble(),
                color: const Color(0xFFE5B54F),
              ),
              DonutSegment(
                label: 'Evasiones',
                value: att.skipped.toDouble(),
                color: cs.primary,
              ),
            ],
          ),
        ],

        if (ctrl.state.settings.scale.enabled) ...[
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Desempeños (Escala SIEE)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: GradeCalculator.scaleDistribution(
                      ctrl.yearData,
                      course.id,
                      ctrl.period,
                      ctrl.state.settings,
                    ).map((entry) {
                      final col = isInk
                          ? cs.primary
                          : parseHexColor(entry.level.colorHex, cs.primary);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isInk
                              ? Colors.transparent
                              : col.withValues(alpha: 0.12),
                          border: Border.all(
                            color: isInk ? cs.primary : col.withValues(alpha: 0.35),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${entry.level.label}: ${entry.count}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: col,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (cats.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Desempeño por categoría',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(cats.length, (i) {
                    final k = cats[i];
                    final vals = students
                        .map((s) => GradeCalculator.categoryAverage(
                              ctrl.yearData,
                              s.id,
                              course.id,
                              k.id,
                              ctrl.period,
                              absMin: ctrl.state.settings.absMin,
                            ))
                        .whereType<double>()
                        .toList();
                    final cAvg = vals.isEmpty
                        ? null
                        : vals.reduce((a, b) => a + b) / vals.length;
                    return CategoryBarRow(
                      label: k.name,
                      average: cAvg,
                      color: isInk
                          ? cs.primary
                          : AppTheme.teamColors[i % AppTheme.teamColors.length],
                      segmented: isInk,
                    );
                  }),
                ],
              ),
            ),
          ),
        ],

        if (ctrl.state.settings.nper > 1) ...[
          const SizedBox(height: 8),
          PeriodEvolutionChart(
            title: 'Evolución del promedio · ${course.name}',
            points: GradeCalculator.coursePeriodEvolution(
              ctrl.yearData,
              course.id,
              ctrl.state.settings,
            ).map((e) => (label: 'P${e.period}', value: e.average)).toList(),
            minGrade: ctrl.state.settings.scale.minGrade,
            maxGrade: ctrl.state.settings.scale.maxGrade,
            passGrade: ctrl.state.settings.pass,
            accentColor: cs.primary,
          ),
        ],

        const SizedBox(height: 16),
        const Text(
          'Módulos',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 700 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.4,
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
              icon: Icons.menu_book_outlined,
              label: 'Diario de clase',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => JournalScreen(ctrl: ctrl)),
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
              icon: Icons.event_busy_outlined,
              label: 'Festivos',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => HolidaysScreen(ctrl: ctrl)),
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
              icon: Icons.policy_outlined,
              label: 'Observador',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ObserverScreen(ctrl: ctrl)),
              ),
            ),
            _QuickCard(
              icon: Icons.people_outline,
              label: 'Estudiantes',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => StudentsScreen(ctrl: ctrl)),
              ),
            ),
            _QuickCard(
              icon: Icons.trending_up,
              label: 'Nivelaciones',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RecoveriesScreen(ctrl: ctrl)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _HeroStatPill({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool outlined;
  final VoidCallback onTap;

  const _CircleAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.outlined,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 74,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: outlined ? Colors.white : color,
                borderRadius: BorderRadius.circular(outlined ? 16 : 28),
                border: outlined ? Border.all(color: color, width: 1.4) : null,
              ),
              child: Icon(
                icon,
                color: outlined ? color : Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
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
        borderRadius: BorderRadius.circular(16),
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
