import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/excel_export_service.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/student_avatar.dart';
import 'categories_screen.dart';
import 'criteria_screen.dart';
import 'observer_screen.dart';
import 'recoveries_screen.dart';
import 'rubrics_screen.dart';
import 'student_profile_screen.dart';

class GradesScreen extends StatefulWidget {
  final AppController ctrl;

  const GradesScreen({super.key, required this.ctrl});

  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  // La Planilla interactiva es la vista principal al entrar a Notas.
  bool _sheetMode = true;

  AppController get ctrl => widget.ctrl;

  List<double> _quickGradeButtons() {
    final maxG = ctrl.state.settings.scale.maxGrade;
    if (maxG >= 90) {
      return const [100, 90, 80, 70, 60, 50, 30, 10];
    }
    if (maxG >= 9) {
      return const [10, 9, 8, 7, 6, 5, 3, 1];
    }
    return const [5.0, 4.5, 4.0, 3.5, 3.0, 2.5, 2.0, 1.0];
  }

  @override
  Widget build(BuildContext context) {
    final course = ctrl.currentCourse;
    if (course == null) {
      return const Center(child: Text('Primero crea o importa un curso.'));
    }

    final cats = ctrl.currentCategories;
    final students = ctrl.currentStudents;
    final avg = GradeCalculator.courseAverage(
      ctrl.yearData,
      course.id,
      ctrl.period,
      passMark: ctrl.state.settings.pass,
      absMin: ctrl.state.settings.absMin,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        if (_sheetMode) {
          return Column(
            children: [
              _buildTopToolbar(
                context,
                course: course,
                cats: cats,
                avg: avg,
                isWide: isWide,
              ),
              Expanded(
                child: _buildInteractiveSheet(
                  context,
                  course: course,
                  cats: cats,
                  students: students,
                  isWide: isWide,
                  availableWidth: constraints.maxWidth,
                ),
              ),
            ],
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
          children: [
            _buildTopToolbar(
              context,
              course: course,
              cats: cats,
              avg: avg,
              isWide: isWide,
              embedded: true,
            ),
            const SizedBox(height: 8),
            ..._buildByCategoryView(context, course, cats, students),
          ],
        );
      },
    );
  }

  Widget _buildTopToolbar(
    BuildContext context, {
    required Course course,
    required List<GradeCategory> cats,
    required double? avg,
    required bool isWide,
    bool embedded = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    final pad = embedded
        ? EdgeInsets.zero
        : EdgeInsets.fromLTRB(12, isWide ? 4 : 6, 12, isWide ? 4 : 6);

    final periodChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(ctrl.state.settings.nper, (i) {
          final p = i + 1;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(isWide ? 'P$p' : 'Periodo $p'),
              selected: ctrl.period == p,
              onSelected: (_) => ctrl.selectPeriod(p),
            ),
          );
        }),
      ),
    );

    final modeSwitch = SegmentedButton<bool>(
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: const [
        ButtonSegment(value: true, label: Text('Planilla')),
        ButtonSegment(value: false, label: Text('Por categoría')),
      ],
      selected: {_sheetMode},
      onSelectionChanged: (s) => setState(() => _sheetMode = s.first),
    );

    final newNoteBtn = FilledButton.icon(
      style: FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: cats.isEmpty
          ? () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => CategoriesScreen(ctrl: ctrl)),
              )
          : () => _showActivityDialog(context),
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Nueva nota'),
    );

    final toolIcons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Categorías y porcentajes',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CategoriesScreen(ctrl: ctrl)),
          ),
          icon: const Icon(Icons.pie_chart_outline, size: 19),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Rúbricas y listas de cotejo',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RubricsScreen(ctrl: ctrl)),
          ),
          icon: const Icon(Icons.checklist_rtl, size: 19),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Nivelaciones del periodo',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RecoveriesScreen(ctrl: ctrl)),
          ),
          icon: const Icon(Icons.trending_up, size: 19),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Criterios y competencias / DBA',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CriteriaScreen(ctrl: ctrl)),
          ),
          icon: const Icon(Icons.label_important_outline, size: 19),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: ctrl.state.settings.showCriteriaRow
              ? 'Ocultar fila de criterios'
              : 'Mostrar fila de criterios',
          onPressed: () =>
              ctrl.setShowCriteriaRow(!ctrl.state.settings.showCriteriaRow),
          icon: Icon(
            ctrl.state.settings.showCriteriaRow
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 19,
          ),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Exportar libro Excel (.xlsx)',
          onPressed: () async {
            final path = await ExcelExportService.exportCourseWorkbook(
              state: ctrl.state,
              course: course,
              period: ctrl.period,
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Excel (.xlsx) guardado: $path')),
              );
            }
          },
          icon: const Icon(Icons.table_view_outlined, size: 19),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          tooltip: 'Copiar planilla (Excel / Sheets)',
          onPressed: () async {
            final tsv = GradeCalculator.notasTsv(
              ctrl.yearData,
              course.id,
              ctrl.period,
              ctrl.state.settings,
            );
            await Clipboard.setData(ClipboardData(text: tsv));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Planilla copiada: pégala en Excel o Sheets'),
                ),
              );
            }
          },
          icon: const Icon(Icons.copy_all_outlined, size: 19),
        ),
      ],
    );

    final courses = ctrl.yearData.courses;
    final courseSelector = courses.length > 1
        ? PopupMenuButton<String>(
            tooltip: 'Cambiar de curso',
            onSelected: ctrl.selectCourse,
            itemBuilder: (_) => courses
                .map((c) => PopupMenuItem(
                      value: c.id,
                      child: Text(
                        c.subject.isEmpty ? c.name : '${c.name} · ${c.subject}',
                        style: TextStyle(
                          fontWeight: c.id == course.id
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ))
                .toList(),
            child: Chip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.class_outlined, size: 15),
              label: Text(
                '${course.name} ▾',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          )
        : Chip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.class_outlined, size: 15),
            label: Text(
              course.name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          );

    if (isWide) {
      // Modo horizontal / tableta / escritorio: barra en una sola fila desplazable sin desbordes
      return Container(
        width: double.infinity,
        padding: pad,
        decoration: embedded
            ? null
            : BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: cs.outlineVariant, width: 0.8),
                ),
              ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              courseSelector,
              const SizedBox(width: 8),
              ...List.generate(ctrl.state.settings.nper, (i) {
                final p = i + 1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('P$p'),
                    selected: ctrl.period == p,
                    onSelected: (_) => ctrl.selectPeriod(p),
                  ),
                );
              }),
              const SizedBox(width: 6),
              modeSwitch,
              const SizedBox(width: 8),
              newNoteBtn,
              const SizedBox(width: 6),
              toolIcons,
              const SizedBox(width: 8),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Prom. ${GradeCalculator.formatNote(avg)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Modo vertical: dos filas limpias y cómodas
    return Container(
      padding: pad,
      decoration: embedded
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: cs.outlineVariant, width: 0.8),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: periodChips),
              const SizedBox(width: 6),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Prom. ${GradeCalculator.formatNote(avg)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: modeSwitch),
              const SizedBox(width: 8),
              newNoteBtn,
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Nombre', style: TextStyle(fontSize: 12)),
                  selected: ctrl.state.settings.orden != 'apellido',
                  onSelected: (_) => ctrl.setOrderMode('nombre'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Apellido', style: TextStyle(fontSize: 12)),
                  selected: ctrl.state.settings.orden == 'apellido',
                  onSelected: (_) => ctrl.setOrderMode('apellido'),
                ),
                const SizedBox(width: 10),
                toolIcons,
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== PLANILLA INTERACTIVA PRINCIPAL ====================

  Widget _buildInteractiveSheet(
    BuildContext context, {
    required Course course,
    required List<GradeCategory> cats,
    required List<Student> students,
    required bool isWide,
    required double availableWidth,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isInk = AppTheme.isMinimalInk(ctrl.state.settings.themeId);
    final showScale = ctrl.state.settings.scale.enabled;

    if (cats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Primero crea al menos una categoría de notas.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CategoriesScreen(ctrl: ctrl)),
                ),
                icon: const Icon(Icons.pie_chart_outline),
                label: const Text('Configurar categorías'),
              ),
            ],
          ),
        ),
      );
    }

    if (students.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Este curso aún no tiene estudiantes.'),
        ),
      );
    }

    // Actividades agrupadas por cada categoría del periodo actual
    final catGroups = cats.map((cat) {
      final acts = GradeCalculator.activitiesFor(
        ctrl.yearData,
        course.id,
        ctrl.period,
        catId: cat.id,
      );
      return (cat: cat, acts: acts);
    }).toList();

    final leftWidth = isWide ? 240.0 : 168.0;
    final actColW = isWide ? 96.0 : 78.0;
    final catAvgW = isWide ? 64.0 : 52.0;
    final defColW = isWide ? 78.0 : 64.0;
    final catHeadH = 34.0;
    final periodActs =
        catGroups.expand((g) => g.acts).toList(growable: false);
    final hasAnyCriteria = ctrl.state.settings.showCriteriaRow &&
        periodActs.any((a) => a.criteriaIds.isNotEmpty);
    final actHeadH = hasAnyCriteria ? 72.0 : 48.0;
    final headTotalH = catHeadH + actHeadH;
    final rowH = isWide ? 50.0 : 54.0;

    // Ancho dinámico de la columna Comentarios: llena el 100 % de la ventana en Windows/escritorio
    final baseCatsWidth = catGroups.fold<double>(
      0,
      (sum, g) => sum + (g.acts.isEmpty ? 1 : g.acts.length) * actColW + catAvgW,
    );
    final summaryWidth = defColW + (showScale ? defColW : 0);
    final minCommentsW = isWide ? 220.0 : 150.0;
    final remainingW = availableWidth - leftWidth - baseCatsWidth - summaryWidth;
    final commentsColW =
        remainingW > minCommentsW ? remainingW : minCommentsW;

    final dayAtt = ctrl.yearData.att[course.id]?[ctrl.selectedDate] ?? const {};
    final shortToday = ctrl.selectedDate.length >= 10
        ? ctrl.selectedDate.substring(5)
        : ctrl.selectedDate;

    Color catTint(int index) => isInk
        ? cs.primary
        : AppTheme.teamColors[index % AppTheme.teamColors.length];

    return Column(
      children: [
        // Barra sutil de pista interactiva (muy compacta)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
          child: Row(
            children: [
              Icon(Icons.touch_app_outlined,
                  size: 14, color: cs.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Toca una nota para calificar (o +1 en conteo ✓ · mantén pulsado para abrir cuadro) · Toca el nombre para ver ficha · P/A asistencia ($shortToday)',
                  maxLines: isWide ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // -------- COLUMNA FIJA IZQUIERDA (Asistencia + Estudiante) --------
                Container(
                  width: leftWidth,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(
                      right: BorderSide(color: cs.outlineVariant, width: 1.2),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Cabecera izquierda (altura = catHeadH + actHeadH)
                      InkWell(
                        onTap: () => ctrl.setOrderMode(
                          ctrl.state.settings.orden == 'apellido'
                              ? 'nombre'
                              : 'apellido',
                        ),
                        child: Container(
                          height: headTotalH,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHigh,
                            border: Border(
                              bottom: BorderSide(color: cs.outlineVariant),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                alignment: Alignment.center,
                                child: Text(
                                  'Hoy',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Estudiante',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      ctrl.state.settings.orden == 'apellido'
                                          ? 'Por apellido ⇅'
                                          : 'Por nombre ⇅',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: cs.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Filas de estudiantes con botón directo de asistencia
                      ...List.generate(students.length, (si) {
                        final s = students[si];
                        final attEntry = dayAtt[s.id];
                        final st = attEntry?.status;
                        final isAbsToday = st == 'A' || st == 'E';
                        final stripe = si.isEven
                            ? cs.surface
                            : cs.surfaceContainerLowest;

                        Color attBg;
                        Color attFg;
                        String attLabel;
                        switch (st) {
                          case 'P':
                            attBg = const Color(0xFF1EB980).withValues(alpha: 0.18);
                            attFg = const Color(0xFF0B6B55);
                            attLabel = 'P';
                            break;
                          case 'A':
                            attBg = cs.errorContainer;
                            attFg = cs.onErrorContainer;
                            attLabel = (attEntry?.excuse != null &&
                                    attEntry!.excuse!.isNotEmpty)
                                ? 'J'
                                : 'A';
                            break;
                          case 'R':
                            attBg = const Color(0xFFF59E0B).withValues(alpha: 0.22);
                            attFg = const Color(0xFF92400E);
                            attLabel = 'R';
                            break;
                          case 'E':
                            attBg = const Color(0xFF8B5CF6).withValues(alpha: 0.20);
                            attFg = const Color(0xFF5B21B6);
                            attLabel = 'E';
                            break;
                          default:
                            attBg = cs.surfaceContainerHighest;
                            attFg = cs.onSurfaceVariant;
                            attLabel = '–';
                        }

                        return Container(
                          height: rowH,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: isAbsToday
                                ? cs.errorContainer.withValues(alpha: 0.22)
                                : stripe,
                            border: Border(
                              bottom: BorderSide(
                                color: cs.outlineVariant.withValues(alpha: 0.6),
                                width: 0.7,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Tooltip(
                                message:
                                    'Toca para marcar Ausente/Presente · Mantén pulsado para P/A/R/E',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    // 1 toque: si es Ausente pasa a Presente; de lo contrario marca Ausente
                                    final next = st == 'A' ? 'P' : 'A';
                                    ctrl.setAttendanceStatus(s.id, next);
                                  },
                                  onLongPress: () =>
                                      _showQuickAttendanceSheet(context, s),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: attBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: attFg.withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Text(
                                      attLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: attFg,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (ctrl.state.settings.showAvatarsInGrid) ...[
                                StudentAvatar(
                                  student: s,
                                  radius: isWide ? 14 : 12,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => StudentProfileScreen(
                                        ctrl: ctrl,
                                        studentId: s.id,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    ctrl.displayName(s),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isWide ? 12.5 : 11.5,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isAbsToday ? cs.error : cs.onSurface,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                // -------- BLOQUE DERECHO DESPLAZABLE (Categorías + Actividades + Def.) --------
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // FILA 1 CABECERA: Categorías agrupadas con color y botón '+'
                        Row(
                          children: [
                            ...List.generate(catGroups.length, (ci) {
                              final g = catGroups[ci];
                              final count = g.acts.isEmpty ? 1 : g.acts.length;
                              final width = count * actColW + catAvgW;
                              final tint = catTint(ci);
                              return Container(
                                width: width,
                                height: catHeadH,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  color: isInk
                                      ? const Color(0xFF18181B)
                                      : tint.withValues(alpha: 0.14),
                                  border: Border(
                                    right: BorderSide(
                                      color: cs.outlineVariant,
                                      width: 1.2,
                                    ),
                                    bottom: BorderSide(
                                      color: tint.withValues(alpha: 0.45),
                                      width: 1.4,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${g.cat.name} (${g.cat.pct}%)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: isInk ? Colors.white : tint,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _showActivityDialog(
                                        context,
                                        initialCatId: g.cat.id,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.add_circle_outline,
                                          size: 17,
                                          color: isInk ? Colors.white : tint,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            // Cabecera de Resumen final
                            Container(
                              width: defColW + (showScale ? defColW : 0),
                              height: catHeadH,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                border: Border(
                                  right: BorderSide(color: cs.outlineVariant),
                                  bottom: BorderSide(color: cs.primary),
                                ),
                              ),
                              child: Text(
                                'Periodo ${ctrl.period}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            // Cabecera de Comentarios (estilo cuadernodeldocente.com)
                            Container(
                              width: commentsColW,
                              height: catHeadH,
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: isInk
                                    ? const Color(0xFF18181B)
                                    : cs.tertiaryContainer,
                                border: Border(
                                  bottom: BorderSide(
                                    color: isInk
                                        ? const Color(0xFF18181B)
                                        : cs.tertiary,
                                  ),
                                ),
                              ),
                              child: Text(
                                'Comentarios',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isInk
                                      ? Colors.white
                                      : cs.onTertiaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // FILA 2 CABECERA: Todas las actividades por categoría + Prom. + Def. + Nivel
                        Row(
                          children: [
                            ...List.generate(catGroups.length, (ci) {
                              final g = catGroups[ci];
                              final tint = catTint(ci);
                              return Row(
                                children: [
                                  if (g.acts.isEmpty)
                                    InkWell(
                                      onTap: () => _showActivityDialog(
                                        context,
                                        initialCatId: g.cat.id,
                                      ),
                                      child: Container(
                                        width: actColW,
                                        height: actHeadH,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: cs.surfaceContainerHigh,
                                          border: Border(
                                            right: BorderSide(
                                              color: cs.outlineVariant
                                                  .withValues(alpha: 0.7),
                                            ),
                                            bottom: BorderSide(
                                              color: cs.outlineVariant,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '+ Nota',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: cs.primary,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    ...g.acts.map((act) {
                                      final shortDate = act.date.length >= 10
                                          ? act.date.substring(5)
                                          : act.date;
                                      return Tooltip(
                                        message:
                                            '${act.name} (${act.date}) · Mantén pulsado o toca para «Misma nota a todos»',
                                        child: InkWell(
                                          onTap: () =>
                                              _showActivityActionsSheet(
                                            context,
                                            act,
                                            students,
                                          ),
                                          onLongPress: () =>
                                              _showActivityActionsSheet(
                                            context,
                                            act,
                                            students,
                                          ),
                                          child: Container(
                                            width: actColW,
                                            height: actHeadH,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.surfaceContainerHigh,
                                              border: Border(
                                                right: BorderSide(
                                                  color: cs.outlineVariant
                                                      .withValues(alpha: 0.7),
                                                ),
                                                bottom: BorderSide(
                                                  color: cs.outlineVariant,
                                                ),
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  act.name,
                                                  maxLines: 2,
                                                  textAlign: TextAlign.center,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    height: 1.1,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  act.isCount
                                                      ? '✓ /${act.targetCount} · $shortDate'
                                                      : shortDate,
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    color: act.isCount
                                                        ? cs.primary
                                                        : cs.onSurfaceVariant,
                                                    fontWeight: act.isCount
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                  ),
                                                ),
                                                if (hasAnyCriteria &&
                                                    act.criteriaIds.isNotEmpty) ...[
                                                  const SizedBox(height: 3),
                                                  Wrap(
                                                    spacing: 2,
                                                    runSpacing: 2,
                                                    alignment:
                                                        WrapAlignment.center,
                                                    children: act.criteriaIds
                                                        .take(2)
                                                        .map((cid) {
                                                      final cr = ctrl
                                                          .criterionById(cid);
                                                      if (cr == null) {
                                                        return const SizedBox
                                                            .shrink();
                                                      }
                                                      final col = CriteriaScreen
                                                          .parseColor(
                                                              cr.colorHex);
                                                      return Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 4,
                                                          vertical: 1,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: col.withValues(
                                                              alpha: 0.14),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          border: Border.all(
                                                            color: col
                                                                .withValues(
                                                                    alpha: 0.45),
                                                            width: 0.6,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          cr.code,
                                                          style: TextStyle(
                                                            fontSize: 8.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: col,
                                                          ),
                                                        ),
                                                      );
                                                    }).toList(),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  // Columna promedio de categoría
                                  Container(
                                    width: catAvgW,
                                    height: actHeadH,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: tint.withValues(alpha: 0.08),
                                      border: Border(
                                        right: BorderSide(
                                          color: cs.outlineVariant,
                                          width: 1.2,
                                        ),
                                        bottom: BorderSide(
                                          color: cs.outlineVariant,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Prom.',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: isInk ? cs.primary : tint,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }),
                            Container(
                              width: defColW,
                              height: actHeadH,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer.withValues(alpha: 0.6),
                                border: Border(
                                  right: BorderSide(color: cs.outlineVariant),
                                  bottom: BorderSide(color: cs.outlineVariant),
                                ),
                              ),
                              child: Text(
                                'Def. P${ctrl.period}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (showScale)
                              Container(
                                width: defColW,
                                height: actHeadH,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      cs.primaryContainer.withValues(alpha: 0.6),
                                  border: Border(
                                    right: BorderSide(color: cs.outlineVariant),
                                    bottom: BorderSide(color: cs.outlineVariant),
                                  ),
                                ),
                                child: Text(
                                  'Nivel',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            Container(
                              width: commentsColW,
                              height: actHeadH,
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHigh,
                                border: Border(
                                  bottom: BorderSide(color: cs.outlineVariant),
                                ),
                              ),
                              child: Text(
                                'Observaciones del estudiante',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // FILAS DE NOTAS POR ESTUDIANTE
                        ...List.generate(students.length, (si) {
                          final s = students[si];
                          final stripe = si.isEven
                              ? cs.surface
                              : cs.surfaceContainerLowest;
                          final defInfo = GradeCalculator.finalGradeInfo(
                            ctrl.yearData,
                            s.id,
                            course.id,
                            ctrl.period,
                            passMark: ctrl.state.settings.pass,
                            absMin: ctrl.state.settings.absMin,
                          );
                          final defLvl = GradeCalculator.levelForGrade(
                            defInfo.value,
                            ctrl.state.settings.scale,
                          );
                          final defLow = defInfo.value != null &&
                              defInfo.value! < ctrl.state.settings.pass;

                          return Row(
                            children: [
                              ...List.generate(catGroups.length, (ci) {
                                final g = catGroups[ci];
                                final tint = catTint(ci);
                                final catAvg = GradeCalculator.categoryAverage(
                                  ctrl.yearData,
                                  s.id,
                                  course.id,
                                  g.cat.id,
                                  ctrl.period,
                                  absMin: ctrl.state.settings.absMin,
                                );
                                return Row(
                                  children: [
                                    if (g.acts.isEmpty)
                                      Container(
                                        width: actColW,
                                        height: rowH,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: stripe,
                                          border: Border(
                                            right: BorderSide(
                                              color: cs.outlineVariant
                                                  .withValues(alpha: 0.5),
                                            ),
                                            bottom: BorderSide(
                                              color: cs.outlineVariant
                                                  .withValues(alpha: 0.6),
                                              width: 0.7,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '–',
                                          style: TextStyle(
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      )
                                    else
                                      ...g.acts.map((act) {
                                        return _buildGradeCell(
                                          context,
                                          act: act,
                                          students: students,
                                          studentIndex: si,
                                          width: actColW,
                                          height: rowH,
                                          stripe: stripe,
                                        );
                                      }),
                                    // Celda promedio de categoría
                                    Container(
                                      width: catAvgW,
                                      height: rowH,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: tint.withValues(alpha: 0.05),
                                        border: Border(
                                          right: BorderSide(
                                            color: cs.outlineVariant,
                                            width: 1.2,
                                          ),
                                          bottom: BorderSide(
                                            color: cs.outlineVariant
                                                .withValues(alpha: 0.6),
                                            width: 0.7,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        GradeCalculator.formatNote(catAvg),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: catAvg != null &&
                                                  catAvg <
                                                      ctrl.state.settings.pass
                                              ? cs.error
                                              : cs.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                              // Celda Definitiva del periodo
                              Container(
                                width: defColW,
                                height: rowH,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: defLow
                                      ? cs.errorContainer.withValues(alpha: 0.35)
                                      : cs.primaryContainer
                                          .withValues(alpha: 0.25),
                                  border: Border(
                                    right: BorderSide(
                                      color: cs.outlineVariant
                                          .withValues(alpha: 0.7),
                                    ),
                                    bottom: BorderSide(
                                      color: cs.outlineVariant
                                          .withValues(alpha: 0.6),
                                      width: 0.7,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '${GradeCalculator.formatNote(defInfo.value)}${defInfo.recovered ? " R" : ""}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    color: defLow ? cs.error : cs.primary,
                                  ),
                                ),
                              ),
                              if (showScale)
                                Container(
                                  width: defColW,
                                  height: rowH,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: stripe,
                                    border: Border(
                                      right: BorderSide(
                                        color: cs.outlineVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                      bottom: BorderSide(
                                        color: cs.outlineVariant
                                            .withValues(alpha: 0.6),
                                        width: 0.7,
                                      ),
                                    ),
                                  ),
                                  child: defLvl == null
                                      ? const Text('–')
                                      : Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: parseHexColor(
                                                    defLvl.colorHex, cs.primary)
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            defLvl.shortLabel,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: parseHexColor(
                                                  defLvl.colorHex, cs.primary),
                                            ),
                                          ),
                                        ),
                                ),
                              // Columna Comentarios / Observaciones del estudiante
                              Builder(
                                builder: (context) {
                                  final comment = ctrl.periodCommentFor(
                                    course.id,
                                    ctrl.period,
                                    s.id,
                                  );
                                  final noteCount = periodActs
                                      .where((a) =>
                                          ctrl.gradeNoteFor(a.id, s.id).isNotEmpty)
                                      .length;
                                  return InkWell(
                                    onTap: () => _showStudentCommentsDialog(
                                      context,
                                      course: course,
                                      student: s,
                                      periodActs: periodActs,
                                    ),
                                    child: Container(
                                      width: commentsColW,
                                      height: rowH,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      alignment: Alignment.centerLeft,
                                      decoration: BoxDecoration(
                                        color: stripe,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: cs.outlineVariant
                                                .withValues(alpha: 0.6),
                                            width: 0.7,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              comment.isNotEmpty
                                                  ? comment
                                                  : (noteCount > 0
                                                      ? '$noteCount comentario(s) en notas'
                                                      : '+ Observación'),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: comment.isNotEmpty
                                                    ? cs.onSurface
                                                    : cs.onSurfaceVariant
                                                        .withValues(alpha: 0.75),
                                                fontStyle: comment.isEmpty
                                                    ? FontStyle.italic
                                                    : FontStyle.normal,
                                              ),
                                            ),
                                          ),
                                          if (noteCount > 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cs.primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '$noteCount',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: cs.onPrimaryContainer,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGradeCell(
    BuildContext context, {
    required Activity act,
    required List<Student> students,
    required int studentIndex,
    required double width,
    required double height,
    required Color stripe,
  }) {
    final cs = Theme.of(context).colorScheme;
    final s = students[studentIndex];
    final eff = GradeCalculator.effectiveGrade(
      ctrl.yearData,
      act,
      s.id,
      absMin: ctrl.state.settings.absMin,
    );
    final miss = ctrl.yearData.grades['${act.id}|${s.id}'] == null &&
        ctrl.yearData.missing['${act.id}|${s.id}'] == true;
    final mod = ctrl.gradeModFor(act.id, s.id);
    final hasRubric = ctrl.rubricEvalFor(act.id, s.id) != null;
    final hasComment = ctrl.gradeNoteFor(act.id, s.id).isNotEmpty;
    final doneCount = act.isCount ? ctrl.countFor(act.id, s.id) : null;

    String text = '–';
    Color bg = Colors.transparent;
    Color fg = cs.onSurfaceVariant;
    if (eff.kind == 'ex') {
      text = 'EX';
      bg = cs.secondaryContainer;
      fg = cs.onSecondaryContainer;
    } else if (miss) {
      text = 'NE';
      bg = cs.errorContainer;
      fg = cs.onErrorContainer;
    } else if (eff.kind == 'min') {
      text = '${GradeCalculator.formatNote(eff.value)}*';
      bg = cs.errorContainer;
      fg = cs.onErrorContainer;
    } else if (eff.value != null) {
      text = GradeCalculator.formatNote(eff.value);
      final low = eff.value! < ctrl.state.settings.pass;
      bg = low
          ? cs.errorContainer.withValues(alpha: 0.85)
          : cs.primaryContainer.withValues(alpha: 0.72);
      fg = low ? cs.onErrorContainer : cs.onPrimaryContainer;
    }

    String? tag;
    Color tagColor = cs.primary;
    if (mod != null) {
      tag = mod.kind == 'niv' ? 'N' : 'C';
      tagColor = mod.kind == 'niv'
          ? const Color(0xFF0E7490)
          : const Color(0xFFB45309);
    } else if (hasRubric) {
      tag = 'R';
      tagColor = cs.primary;
    }

    return InkWell(
      onTap: () {
        if (act.isCount) {
          final res = ctrl.incrementActivityCount(act, s.id);
          if (res.alreadyMax) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 2),
                content: Text(
                  '${s.shortName} ya completó ${act.targetCount}/${act.targetCount} · Mantén pulsado para editar',
                ),
              ),
            );
          }
          return;
        }
        _showGradeSheet(
          context,
          act: act,
          students: students,
          initialIndex: studentIndex,
        );
      },
      onLongPress: () => _showGradeSheet(
        context,
        act: act,
        students: students,
        initialIndex: studentIndex,
      ),
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: stripe,
          border: Border(
            right: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.55),
              width: 0.7,
            ),
            bottom: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.6),
              width: 0.7,
            ),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: act.isCount
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            text,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: fg,
                              height: 1.05,
                            ),
                          ),
                          Text(
                            '✓ ${doneCount ?? 0}/${act.targetCount}',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: fg.withValues(alpha: 0.85),
                              height: 1.1,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        text,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
              ),
            ),
            if (tag != null)
              Positioned(
                right: 2,
                top: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: tagColor,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    tag,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            if (hasComment)
              Positioned(
                right: 3,
                bottom: 2,
                child: Icon(
                  Icons.comment_outlined,
                  size: 10,
                  color: fg.withValues(alpha: 0.8),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================== VISTA POR CATEGORÍA (SECUNDARIA) ====================

  List<Widget> _buildByCategoryView(
    BuildContext context,
    Course course,
    List<GradeCategory> cats,
    List<Student> students,
  ) {
    final cs = Theme.of(context).colorScheme;
    final acts = ctrl.selectedCatId != null
        ? GradeCalculator.activitiesFor(
            ctrl.yearData,
            course.id,
            ctrl.period,
            catId: ctrl.selectedCatId,
          )
        : const <Activity>[];
    final currentAct = acts.isEmpty
        ? null
        : acts.firstWhere(
            (a) => a.id == ctrl.selectedActId,
            orElse: () => acts.first,
          );

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: cats.map((cat) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text('${cat.name} (${cat.pct}%)'),
                selected: ctrl.selectedCatId == cat.id,
                onSelected: (_) => ctrl.selectCategory(cat.id),
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: acts.isEmpty
                ? const Text('Sin actividades en esta categoría')
                : DropdownButtonFormField<String>(
                    value: currentAct?.id,
                    decoration: const InputDecoration(
                      labelText: 'Actividad',
                      isDense: true,
                    ),
                    items: acts
                        .map((a) => DropdownMenuItem(
                              value: a.id,
                              child: Text(
                                '${a.name} (${a.date})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) ctrl.selectActivity(v);
                    },
                  ),
          ),
          if (currentAct != null) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Opciones de actividad',
              onPressed: () =>
                  _showActivityActionsSheet(context, currentAct, students),
              icon: const Icon(Icons.more_vert),
            ),
          ],
        ],
      ),
      if (currentAct != null) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _showGradeSheet(
                context,
                act: currentAct,
                students: students,
                initialIndex: 0,
              ),
              icon: const Icon(Icons.bolt, size: 18),
              label: const Text('Captura rápida'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showBulkGradeDialog(context, currentAct),
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Misma nota'),
            ),
            OutlinedButton.icon(
              onPressed: students.isEmpty
                  ? null
                  : () => showRubricEvalSheet(
                        context: context,
                        ctrl: ctrl,
                        activity: currentAct,
                        students: students,
                      ),
              icon: const Icon(Icons.checklist_rtl, size: 18),
              label: const Text('Con rúbrica'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 10),
      if (students.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Este curso aún no tiene estudiantes.'),
          ),
        )
      else
        ...List.generate(students.length, (si) {
          final s = students[si];
          final eff = currentAct != null
              ? GradeCalculator.effectiveGrade(
                  ctrl.yearData,
                  currentAct,
                  s.id,
                  absMin: ctrl.state.settings.absMin,
                )
              : const EffectiveGrade();
          final miss = currentAct != null &&
              ctrl.yearData.grades['${currentAct.id}|${s.id}'] == null &&
              ctrl.yearData.missing['${currentAct.id}|${s.id}'] == true;
          final mod =
              currentAct != null ? ctrl.gradeModFor(currentAct.id, s.id) : null;
          final defInfo = GradeCalculator.finalGradeInfo(
            ctrl.yearData,
            s.id,
            course.id,
            ctrl.period,
            passMark: ctrl.state.settings.pass,
            absMin: ctrl.state.settings.absMin,
          );
          final defLevel = GradeCalculator.levelForGrade(
            defInfo.value,
            ctrl.state.settings.scale,
          );
          final isRisk = defInfo.value != null &&
              defInfo.value! < ctrl.state.settings.pass;

          String badgeText = '–';
          Color badgeBg = cs.surfaceContainerHighest;
          Color badgeFg = cs.onSurfaceVariant;
          if (eff.kind == 'ex') {
            badgeText = 'EX';
            badgeBg = cs.secondaryContainer;
            badgeFg = cs.onSecondaryContainer;
          } else if (miss) {
            badgeText = 'NE';
            badgeBg = cs.errorContainer;
            badgeFg = cs.onErrorContainer;
          } else if (eff.kind == 'min') {
            badgeText = '${GradeCalculator.formatNote(eff.value)}*';
            badgeBg = cs.errorContainer;
            badgeFg = cs.onErrorContainer;
          } else if (eff.value != null) {
            badgeText = GradeCalculator.formatNote(eff.value);
            final low = eff.value! < ctrl.state.settings.pass;
            badgeBg = low ? cs.errorContainer : cs.primaryContainer;
            badgeFg = low ? cs.onErrorContainer : cs.onPrimaryContainer;
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                ctrl.displayName(s),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Def. P${ctrl.period}: ${GradeCalculator.formatNote(defInfo.value)}${defInfo.recovered ? " (Rec.)" : ""}',
                    style: TextStyle(
                      color: isRisk ? cs.error : cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (defLevel != null)
                    Text(
                      '· ${defLevel.shortLabel}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: parseHexColor(defLevel.colorHex, cs.primary),
                      ),
                    ),
                  if (mod != null)
                    Text(
                      mod.kind == 'niv' ? '· Nivelación' : '· Corrección',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: cs.secondary,
                      ),
                    ),
                ],
              ),
              trailing: currentAct == null
                  ? null
                  : InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _showGradeSheet(
                        context,
                        act: currentAct,
                        students: students,
                        initialIndex: si,
                      ),
                      child: Container(
                        width: 68,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: badgeFg,
                          ),
                        ),
                      ),
                    ),
            ),
          );
        }),
    ];
  }

  // ==================== HOJAS Y DIÁLOGOS INTERACTIVOS ====================

  /// Menú de acciones de una columna de actividad (pulsación larga o toque en título)
  Future<void> _showActivityActionsSheet(
    BuildContext context,
    Activity act,
    List<Student> students,
  ) async {
    final cs = Theme.of(context).colorScheme;
    final catName = ctrl.currentCategories
        .where((c) => c.id == act.catId)
        .map((c) => c.name)
        .join();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                act.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                '${catName.isNotEmpty ? "$catName · " : ""}${act.date}',
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.done_all, color: cs.primary),
              title: const Text(
                'Asignar la misma nota a todos',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Aplica una calificación masiva omitiendo eximidos y opcionalmente ausentes',
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showBulkGradeDialog(context, act);
              },
            ),
            ListTile(
              leading: Icon(Icons.bolt, color: cs.primary),
              title: const Text('Calificar en secuencia (uno tras otro)'),
              onTap: () {
                Navigator.pop(ctx);
                if (students.isNotEmpty) {
                  _showGradeSheet(
                    context,
                    act: act,
                    students: students,
                    initialIndex: 0,
                  );
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.checklist_rtl, color: cs.primary),
              title: const Text('Evaluar con rúbrica / lista de cotejo'),
              onTap: () {
                Navigator.pop(ctx);
                if (students.isNotEmpty) {
                  showRubricEvalSheet(
                    context: context,
                    ctrl: ctrl,
                    activity: act,
                    students: students,
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar nombre, fecha o categoría'),
              onTap: () {
                Navigator.pop(ctx);
                _showActivityDialog(context, existing: act);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: cs.error),
              title: Text(
                'Eliminar actividad',
                style: TextStyle(color: cs.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                ctrl.deleteActivity(act.id);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Selector rápido de asistencia (pulsación larga en el badge P/A/R/E de la planilla)
  Future<void> _showQuickAttendanceSheet(
    BuildContext context,
    Student s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Asistencia (${ctrl.selectedDate}) · ${ctrl.displayName(s)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () {
                      ctrl.setAttendanceStatus(s.id, 'P');
                      Navigator.pop(ctx);
                    },
                    child: const Text('Presente (P)'),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      ctrl.setAttendanceStatus(s.id, 'A');
                      Navigator.pop(ctx);
                    },
                    child: const Text('Ausente (A)'),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      ctrl.setAttendanceStatus(s.id, 'R');
                      Navigator.pop(ctx);
                    },
                    child: const Text('Retardo (R)'),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      ctrl.setAttendanceStatus(s.id, 'E');
                      Navigator.pop(ctx);
                    },
                    child: const Text('Evasión (E)'),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      ctrl.setAttendanceStatus(s.id, null);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Sin marcar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Cuadro de calificación mejorado:
  /// - Permite tocar nota rápida o escribir número
  /// - Seleccionar modo: Normal / Corrección / Nivelación (con regla institucional)
  /// - Guardar, Siguiente estudiante o Cancelar
  Future<void> _showGradeSheet(
    BuildContext context, {
    required Activity act,
    required List<Student> students,
    required int initialIndex,
  }) async {
    if (students.isEmpty) return;
    var idx = initialIndex.clamp(0, students.length - 1);
    final textCtrl = TextEditingController();
    final obsCtrl = TextEditingController();
    var mode = 'normal'; // normal | cor | niv
    var nivRule = 'replace'; // replace | avg | cap

    void loadStudent(int i) {
      final st = students[i];
      final raw = ctrl.yearData.grades['${act.id}|${st.id}'];
      final mod = ctrl.gradeModFor(act.id, st.id);
      textCtrl.text = raw != null ? GradeCalculator.formatNote(raw) : '';
      textCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: textCtrl.text.length),
      );
      obsCtrl.text = ctrl.gradeNoteFor(act.id, st.id);
      mode = mod?.kind ?? 'normal';
      nivRule = mod?.rule ?? 'replace';
    }

    loadStudent(idx);

    final quickGrades = _quickGradeButtons();
    final catName = ctrl.currentCategories
        .where((c) => c.id == act.catId)
        .map((c) => c.name)
        .join();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cs = Theme.of(ctx).colorScheme;
          final s = students[idx];
          final existingGrade = ctrl.yearData.grades['${act.id}|${s.id}'];
          final existingMod = ctrl.gradeModFor(act.id, s.id);
          final isMiss = ctrl.yearData.missing['${act.id}|${s.id}'] == true;
          final abs = GradeCalculator.absInfo(ctrl.yearData, act, s.id);
          final ex = GradeCalculator.exInfo(ctrl.yearData, act, s.id);
          final parsedNow = ctrl.parseGrade(textCtrl.text);

          // Vista previa de nota final si es Nivelación
          double? previewFinal = parsedNow;
          final prevBase = existingMod?.prev ?? existingGrade;
          if (mode == 'niv' && parsedNow != null) {
            if (nivRule == 'avg' && prevBase != null) {
              previewFinal = (((prevBase + parsedNow) / 2.0) * 10).round() / 10.0;
            } else if (nivRule == 'cap') {
              final capped = parsedNow.clamp(
                ctrl.state.settings.scale.minGrade,
                ctrl.state.settings.pass,
              );
              previewFinal = (prevBase != null && prevBase > capped)
                  ? prevBase
                  : capped;
            }
          }

          bool saveCurrent() {
            final t = textCtrl.text.trim();
            if (t.isEmpty) {
              ctrl.setGradeWithMode(
                activityId: act.id,
                studentId: s.id,
                note: null,
                obs: obsCtrl.text,
              );
              return true;
            }
            final parsed = ctrl.parseGrade(t);
            if (parsed == null) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(
                    'Nota fuera de rango (${GradeCalculator.formatNote(ctrl.state.settings.scale.minGrade)} a ${GradeCalculator.formatNote(ctrl.state.settings.scale.maxGrade)})',
                  ),
                ),
              );
              return false;
            }
            ctrl.setGradeWithMode(
              activityId: act.id,
              studentId: s.id,
              note: parsed,
              mode: mode,
              rule: nivRule,
              obs: obsCtrl.text,
            );
            return true;
          }

          void goStudent(int nextIdx) {
            setState(() {
              idx = nextIdx.clamp(0, students.length - 1);
              loadStudent(idx);
            });
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              0,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Estudiante anterior',
                        onPressed: idx > 0 ? () => goStudent(idx - 1) : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              ctrl.displayName(s),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${catName.isNotEmpty ? "$catName · " : ""}${act.name} (${idx + 1}/${students.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Estudiante siguiente (sin guardar)',
                        onPressed: idx < students.length - 1
                            ? () => goStudent(idx + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  if (existingMod != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        existingMod.kind == 'niv'
                            ? 'Nivelación registrada · Nota anterior: ${GradeCalculator.formatNote(existingMod.prev)} · Obtenida: ${GradeCalculator.formatNote(existingMod.raw)}'
                            : 'Corrección registrada · Nota anterior: ${GradeCalculator.formatNote(existingMod.prev)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),

                  if (act.isCount) ...[
                    Builder(builder: (context) {
                      final curCnt = ctrl.countFor(act.id, s.id) ?? 0;
                      return Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Conteo de entregas / sellos',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton.filledTonal(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: curCnt > 0
                                      ? () {
                                          final sc = ctrl.setActivityCount(
                                            act,
                                            s.id,
                                            curCnt - 1,
                                            obs: obsCtrl.text,
                                          );
                                          setState(() {
                                            textCtrl.text =
                                                GradeCalculator.formatNote(sc);
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  child: Text(
                                    '✓ $curCnt / ${act.targetCount}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                IconButton.filled(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: curCnt < act.targetCount
                                      ? () {
                                          final sc = ctrl.setActivityCount(
                                            act,
                                            s.id,
                                            curCnt + 1,
                                            obs: obsCtrl.text,
                                          );
                                          setState(() {
                                            textCtrl.text =
                                                GradeCalculator.formatNote(sc);
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: List.generate(
                                act.targetCount + 1,
                                (k) => ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text('$k/${act.targetCount}'),
                                  selected: curCnt == k &&
                                      ctrl.countFor(act.id, s.id) != null,
                                  onSelected: (_) {
                                    final sc = ctrl.setActivityCount(
                                      act,
                                      s.id,
                                      k,
                                      obs: obsCtrl.text,
                                    );
                                    setState(() {
                                      textCtrl.text =
                                          GradeCalculator.formatNote(sc);
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],

                  // Botones rápidos de calificación: rellenan la nota sin cerrar
                  // para poder marcar Nivelación o Corrección y elegir Guardar/Siguiente/Cancelar.
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: quickGrades.map((n) {
                      final selected = parsedNow != null &&
                          (parsedNow - n).abs() < 0.05;
                      return ChoiceChip(
                        label: Text(
                          GradeCalculator.formatNote(n),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            textCtrl.text = GradeCalculator.formatNote(n);
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: textCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText:
                          'Calificación (${GradeCalculator.formatNote(ctrl.state.settings.scale.minGrade)} a ${GradeCalculator.formatNote(ctrl.state.settings.scale.maxGrade)})',
                      suffixIcon: textCtrl.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Limpiar nota',
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () =>
                                  setState(() => textCtrl.clear()),
                            )
                          : null,
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (saveCurrent()) {
                        if (idx < students.length - 1) {
                          goStudent(idx + 1);
                        } else {
                          Navigator.pop(ctx);
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 10),

                  // Selector de tipo: Normal · Corrección · Nivelación
                  const Text(
                    'Tipo de registro',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'normal', label: Text('Normal')),
                      ButtonSegment(value: 'cor', label: Text('Corrección')),
                      ButtonSegment(value: 'niv', label: Text('Nivelación')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (sel) =>
                        setState(() => mode = sel.first),
                  ),

                  if (mode == 'niv') ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Reemplaza'),
                          selected: nivRule == 'replace',
                          onSelected: (_) =>
                              setState(() => nivRule = 'replace'),
                        ),
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Promedia'),
                          selected: nivRule == 'avg',
                          onSelected: (_) => setState(() => nivRule = 'avg'),
                        ),
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            'Tope ${GradeCalculator.formatNote(ctrl.state.settings.pass)}',
                          ),
                          selected: nivRule == 'cap',
                          onSelected: (_) => setState(() => nivRule = 'cap'),
                        ),
                      ],
                    ),
                    if (previewFinal != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Anterior: ${GradeCalculator.formatNote(prevBase)} → Nota final: ${GradeCalculator.formatNote(previewFinal)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                      ),
                  ],

                  const SizedBox(height: 10),
                  // Siempre visible: observación o comentario de esta calificación
                  TextField(
                    controller: obsCtrl,
                    maxLines: 2,
                    minLines: 1,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.comment_outlined, size: 19),
                      labelText: mode == 'niv'
                          ? 'Observación de nivelación (opcional)'
                          : (mode == 'cor'
                              ? 'Motivo de la corrección (opcional)'
                              : 'Comentario u observación de esta nota'),
                      hintText: 'Ej.: Excelente sustento, faltó punto 3...',
                      isDense: true,
                    ),
                  ),

                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('No entregó'),
                        selected: isMiss,
                        onSelected: (_) {
                          ctrl.toggleMissing(act.id, s.id);
                          setState(() {});
                        },
                      ),
                      FilterChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          abs.isAbsent ? 'No presente ✓' : 'No presente',
                        ),
                        selected: abs.isAbsent,
                        onSelected: (_) {
                          ctrl.toggleAbsent(act, s.id);
                          setState(() {});
                        },
                      ),
                      if (ex.isExempt && ex.source == 'manual')
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Quitar EX'),
                          onPressed: () {
                            ctrl.clearExemption(act.id, s.id);
                            setState(() {});
                          },
                        )
                      else
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Eximir'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showExemptionDialog(context, act, s);
                          },
                        ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.checklist_rtl, size: 16),
                        label: const Text('Rúbrica'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          showRubricEvalSheet(
                            context: context,
                            ctrl: ctrl,
                            activity: act,
                            students: students,
                            initialIndex: idx,
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Botones finales: Cancelar · Guardar · Siguiente
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      const Spacer(),
                      OutlinedButton(
                        onPressed: () {
                          if (saveCurrent()) Navigator.pop(ctx);
                        },
                        child: const Text('Guardar'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () {
                          if (!saveCurrent()) return;
                          if (idx < students.length - 1) {
                            goStudent(idx + 1);
                          } else {
                            Navigator.pop(ctx);
                          }
                        },
                        icon: Icon(
                          idx < students.length - 1
                              ? Icons.arrow_forward
                              : Icons.check,
                          size: 18,
                        ),
                        label: Text(
                          idx < students.length - 1 ? 'Siguiente' : 'Listo',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    textCtrl.dispose();
    obsCtrl.dispose();
  }

  Future<void> _showStudentCommentsDialog(
    BuildContext context, {
    required Course course,
    required Student student,
    required List<Activity> periodActs,
  }) async {
    final tc = TextEditingController(
      text: ctrl.periodCommentFor(course.id, ctrl.period, student.id),
    );
    final noteItems = <({String actName, String note})>[];
    for (final a in periodActs) {
      final n = ctrl.gradeNoteFor(a.id, student.id);
      if (n.isNotEmpty) {
        noteItems.add((actName: a.name, note: n));
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comentarios · ${ctrl.displayName(student)}'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${course.name} · Periodo ${ctrl.period}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tc,
                  maxLines: 4,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Observación general del periodo',
                    hintText:
                        'Fortalezas, recomendaciones o comentarios para el boletín / informe PDF...',
                  ),
                ),
                if (noteItems.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Comentarios en notas de este periodo',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  ...noteItems.map(
                    (it) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${it.actName}: ${it.note}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ObserverScreen(ctrl: ctrl)),
              );
            },
            icon: const Icon(Icons.policy_outlined, size: 17),
            label: const Text('Observador'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.setPeriodComment(course.id, ctrl.period, student.id, tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    tc.dispose();
  }

  Future<void> _showExemptionDialog(
    BuildContext context,
    Activity act,
    Student s,
  ) async {
    var reason = 'med';
    final noteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Justificar / eximir · ${s.shortName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...GradeCalculator.exemptionLabels.entries.map((e) {
                  return RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: e.key,
                    groupValue: reason,
                    title: Text(e.value),
                    onChanged: (v) {
                      if (v != null) setState(() => reason = v);
                    },
                  );
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Observación (opcional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                ctrl.setExemption(act.id, s.id, reason, noteCtrl.text);
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showActivityDialog(
    BuildContext context, {
    Activity? existing,
    String? initialCatId,
  }) async {
    final cats = ctrl.currentCategories;
    if (cats.isEmpty) return;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var date = existing?.date ?? GradeCalculator.todayIso();
    var catId = existing?.catId ??
        initialCatId ??
        ctrl.selectedCatId ??
        cats.first.id;
    if (!cats.any((c) => c.id == catId)) catId = cats.first.id;
    var kind = existing?.kind ?? 'num';
    var targetCount = existing?.targetCount ?? 4;
    final selectedCriteria = Set<String>.from(existing?.criteriaIds ?? const []);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva nota / actividad' : 'Editar actividad'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: catId,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: cats
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text('${c.name} (${c.pct}%)'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => catId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la nota',
                      hintText: 'Ej.: Cuaderno de clase o Taller 3',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'num', label: Text('Nota numérica')),
                      ButtonSegment(value: 'count', label: Text('Conteo ✓ (sellos)')),
                    ],
                    selected: {kind},
                    onSelectionChanged: (s) => setState(() => kind = s.first),
                  ),
                  if (kind == 'count') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Meta de entregas / sellos:',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: targetCount > 1
                              ? () => setState(() => targetCount--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '$targetCount',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        IconButton(
                          onPressed: targetCount < 30
                              ? () => setState(() => targetCount++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                    Text(
                      'Un toque en la celda suma +1 (ej. ✓ 2/$targetCount) y calcula la nota proporcional.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final initial = DateTime.tryParse(date) ?? DateTime.now();
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: initial,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setState(() => date = GradeCalculator.todayIso(picked));
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text('Fecha: $date'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Criterios / Competencias / DBA',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CriteriaScreen(ctrl: ctrl),
                            ),
                          );
                          setState(() {});
                        },
                        child: const Text('Gestionar'),
                      ),
                    ],
                  ),
                  if (ctrl.state.criteria.isEmpty)
                    Text(
                      'Aún no hay criterios. Pulsa «Gestionar» para crear etiquetas como DBA 4.2 o CEsp 4.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ctrl.state.criteria.map((cr) {
                        final sel = selectedCriteria.contains(cr.id);
                        return FilterChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(cr.code),
                          selected: sel,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                selectedCriteria.add(cr.id);
                              } else {
                                selectedCriteria.remove(cr.id);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(ctx).colorScheme.error,
                ),
                onPressed: () {
                  ctrl.deleteActivity(existing.id);
                  Navigator.pop(ctx);
                },
                child: const Text('Eliminar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isNotEmpty) {
                  if (existing == null) {
                    ctrl.selectCategory(catId);
                    ctrl.addActivity(
                      nameCtrl.text,
                      catId: catId,
                      date: date,
                      kind: kind,
                      targetCount: targetCount,
                      criteriaIds: selectedCriteria.toList(),
                    );
                  } else {
                    ctrl.updateActivity(
                      existing.id,
                      nameCtrl.text,
                      date,
                      catId: catId,
                      kind: kind,
                      targetCount: targetCount,
                      criteriaIds: selectedCriteria.toList(),
                    );
                  }
                  Navigator.pop(ctx);
                }
              },
              child: Text(existing == null ? 'Crear' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBulkGradeDialog(BuildContext context, Activity act) async {
    final maxStr = GradeCalculator.formatNote(ctrl.state.settings.scale.maxGrade);
    final noteCtrl = TextEditingController(text: maxStr);
    var onlyEmpty = true;
    var skipAbs = true;
    var skipMiss = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Misma nota a todos · ${act.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText:
                      'Nota (${GradeCalculator.formatNote(ctrl.state.settings.scale.minGrade)} a $maxStr)',
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: onlyEmpty,
                title: const Text('Solo a quienes no tienen nota'),
                onChanged: (v) => setState(() => onlyEmpty = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: skipAbs,
                title: const Text('Omitir no presentes ese día'),
                onChanged: (v) => setState(() => skipAbs = v ?? true),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: skipMiss,
                title: const Text('Omitir marcados como "No entregó"'),
                onChanged: (v) => setState(() => skipMiss = v ?? false),
              ),
              const Text(
                'Los estudiantes eximidos se omiten siempre.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final n = ctrl.parseGrade(noteCtrl.text);
                if (n != null) {
                  final applied = ctrl.applyGradeToAll(
                    act,
                    n,
                    onlyEmpty: onlyEmpty,
                    skipAbsent: skipAbs,
                    skipMissing: skipMiss,
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Nota aplicada a $applied estudiante(s)'),
                    ),
                  );
                }
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
  }
}
