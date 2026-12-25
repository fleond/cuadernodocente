import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';
import 'observer_screen.dart';
import 'planner_screen.dart';
import 'reports_screen.dart';

class GlobalSearchScreen extends StatefulWidget {
  final AppController ctrl;
  final ValueChanged<int> onJumpTab;

  const GlobalSearchScreen({
    super.key,
    required this.ctrl,
    required this.onJumpTab,
  });

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _tc = TextEditingController();
  String _query = '';

  AppController get ctrl => widget.ctrl;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  static String _norm(String s) {
    const rep = {
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    };
    var out = s.toLowerCase();
    rep.forEach((k, v) => out = out.replaceAll(k, v));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final y = ctrl.yearData;
    final q = _norm(_query.trim());
    final courseMap = {for (final c in y.courses) c.id: c};

    final students = q.isEmpty
        ? const <Student>[]
        : y.students.where((s) {
            return _norm(s.name).contains(q) ||
                _norm(s.ap).contains(q) ||
                _norm(s.doc).contains(q) ||
                _norm(s.guardian.name).contains(q) ||
                _norm(s.guardian.phone).contains(q);
          }).take(25).toList();

    final activities = q.isEmpty
        ? const <Activity>[]
        : y.activities.where((a) {
            return _norm(a.name).contains(q) || a.date.contains(q);
          }).take(20).toList();

    final plans = q.isEmpty
        ? const <PlanItem>[]
        : y.plan.where((p) {
            return _norm(p.title).contains(q) ||
                _norm(p.desc).contains(q) ||
                p.date.contains(q);
          }).take(15).toList();

    final obsList = q.isEmpty
        ? const <Observation>[]
        : y.obs.where((o) {
            return _norm(o.note).contains(q) || _norm(o.commitment).contains(q);
          }).take(15).toList();

    final total =
        students.length + activities.length + plans.length + obsList.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _tc,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Buscar estudiante, actividad, planeación...',
            border: InputBorder.none,
            filled: false,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              tooltip: 'Limpiar',
              icon: const Icon(Icons.clear),
              onPressed: () {
                _tc.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: q.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search, size: 48, color: cs.primary),
                    const SizedBox(height: 12),
                    const Text(
                      'Búsqueda global en todo el año lectivo',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Encuentra estudiantes por nombre, documento o acudiente, actividades, entradas de planeación o anotaciones del observador.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          : total == 0
              ? Center(
                  child: Text(
                    'Sin coincidencias para «$_query».',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (students.isNotEmpty) ...[
                      _sectionTitle('Estudiantes (${students.length})'),
                      ...students.map((s) {
                        final c = courseMap[s.courseId];
                        final def = c == null
                            ? null
                            : GradeCalculator.finalGrade(
                                y,
                                s.id,
                                c.id,
                                ctrl.period,
                                passMark: ctrl.state.settings.pass,
                                absMin: ctrl.state.settings.absMin,
                              );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: cs.primaryContainer,
                              child: Text(
                                s.name.isNotEmpty
                                    ? s.name[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                            title: Text(
                              ctrl.displayName(s),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${c?.name ?? "Sin curso"}'
                              '${def != null ? " · P${ctrl.period}: ${GradeCalculator.formatNote(def)}" : ""}'
                              '${s.guardian.name.isNotEmpty ? " · Acud.: ${s.guardian.name}" : ""}',
                            ),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: 'Informe y avisos',
                                  icon:
                                      const Icon(Icons.picture_as_pdf_outlined),
                                  onPressed: () {
                                    if (c != null) ctrl.selectCourse(c.id);
                                    Navigator.of(context).pushReplacement(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ReportsScreen(ctrl: ctrl),
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Observador',
                                  icon: const Icon(Icons.policy_outlined),
                                  onPressed: () {
                                    if (c != null) ctrl.selectCourse(c.id);
                                    Navigator.of(context).pushReplacement(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ObserverScreen(ctrl: ctrl),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                    ],
                    if (activities.isNotEmpty) ...[
                      _sectionTitle('Actividades (${activities.length})'),
                      ...activities.map((a) {
                        final c = courseMap[a.courseId];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.grade_outlined,
                                color: cs.primary),
                            title: Text(
                              a.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${c?.name ?? "Curso"} · Periodo ${a.period} · ${a.date}',
                            ),
                            onTap: () {
                              ctrl.selectCourse(a.courseId);
                              ctrl.selectPeriod(a.period);
                              ctrl.selectCategory(a.catId);
                              ctrl.selectActivity(a.id);
                              Navigator.pop(context);
                              widget.onJumpTab(1);
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                    ],
                    if (plans.isNotEmpty) ...[
                      _sectionTitle('Planeación (${plans.length})'),
                      ...plans.map((p) {
                        final c = courseMap[p.courseId];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.event_note_outlined,
                                color: cs.primary),
                            title: Text(
                              p.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${c?.name ?? "General"} · ${p.date} · ${p.done ? "Hecha" : "Pendiente"}',
                            ),
                            onTap: () {
                              if (c != null) ctrl.selectCourse(c.id);
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => PlannerScreen(ctrl: ctrl),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                    ],
                    if (obsList.isNotEmpty) ...[
                      _sectionTitle('Observador (${obsList.length})'),
                      ...obsList.map((o) {
                        final c = courseMap[o.courseId];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.policy_outlined,
                                color: cs.primary),
                            title: Text(
                              o.note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${c?.name ?? "Curso"} · ${o.date}'),
                            onTap: () {
                              if (c != null) ctrl.selectCourse(c.id);
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => ObserverScreen(ctrl: ctrl),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                    ],
                  ],
                ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
      ),
    );
  }
}
