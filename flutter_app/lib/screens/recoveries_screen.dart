import 'package:flutter/material.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class RecoveriesScreen extends StatefulWidget {
  final AppController ctrl;

  const RecoveriesScreen({super.key, required this.ctrl});

  @override
  State<RecoveriesScreen> createState() => _RecoveriesScreenState();
}

class _RecoveriesScreenState extends State<RecoveriesScreen> {
  String? _studentId;
  String _type = 'Recuperación';
  String _rule = 'cap';
  final _newCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  @override
  void dispose() {
    _newCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final course = ctrl.currentCourse;
        final students = ctrl.currentStudents;
        if (course == null || students.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Nivelaciones y recuperaciones')),
            body: const Center(child: Text('No hay estudiantes en este curso.')),
          );
        }

        if (_studentId == null || !students.any((s) => s.id == _studentId)) {
          final risk = GradeCalculator.atRiskStudents(
            ctrl.yearData,
            course.id,
            ctrl.period,
            ctrl.state.settings.pass,
            absMin: ctrl.state.settings.absMin,
            settings: ctrl.state.settings,
          );
          _studentId = (risk.isNotEmpty ? risk.first : students.first).id;
        }

        final base = GradeCalculator.baseNote(
          ctrl.yearData,
          _studentId!,
          course.id,
          ctrl.period,
          absMin: ctrl.state.settings.absMin,
        );
        final parsedNew = GradeCalculator.parseNote(_newCtrl.text);
        final preview = (base != null && parsedNew != null)
            ? GradeCalculator.applyRecoveryRule(
                base,
                parsedNew,
                _rule,
                ctrl.state.settings.pass,
              )
            : null;

        final studentsById = {for (final s in ctrl.yearData.students) s.id: s};
        final history = ctrl.yearData.recoveries
            .where((r) =>
                r.period == ctrl.period &&
                studentsById[r.studentId]?.courseId == course.id)
            .toList()
            .reversed
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Nivelaciones · ${course.name}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(ctrl.state.settings.nper, (i) {
                    final p = i + 1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Periodo $p'),
                        selected: ctrl.period == p,
                        onSelected: (_) => ctrl.selectPeriod(p),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'Nivelación', label: Text('Nivelación')),
                  ButtonSegment(value: 'Validación', label: Text('Validación')),
                  ButtonSegment(
                      value: 'Recuperación', label: Text('Recuperación')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _studentId,
                        decoration:
                            const InputDecoration(labelText: 'Estudiante'),
                        items: students.map((s) {
                          final d = GradeCalculator.finalGrade(
                            ctrl.yearData,
                            s.id,
                            course.id,
                            ctrl.period,
                            passMark: ctrl.state.settings.pass,
                            absMin: ctrl.state.settings.absMin,
                          );
                          final suffix =
                              d != null ? ' (${GradeCalculator.formatNote(d)})' : '';
                          return DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              '${ctrl.displayName(s)}$suffix',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _studentId = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Nota base',
                              ),
                              child: Text(
                                GradeCalculator.formatNote(base),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _newCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Nota nueva',
                                hintText: '3,5',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: 'replace',
                        groupValue: _rule,
                        title: const Text('Reemplaza la definitiva'),
                        onChanged: (v) => setState(() => _rule = v!),
                      ),
                      RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: 'avg',
                        groupValue: _rule,
                        title: const Text('Promedia con la nota anterior'),
                        onChanged: (v) => setState(() => _rule = v!),
                      ),
                      RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: 'cap',
                        groupValue: _rule,
                        title: Text(
                          'Tope en nota mínima (${GradeCalculator.formatNote(ctrl.state.settings.pass)})',
                        ),
                        onChanged: (v) => setState(() => _rule = v!),
                      ),
                      TextField(
                        controller: _obsCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Observación',
                          hintText: 'Ej.: presentó taller y sustentación',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          preview != null
                              ? 'Definitiva resultante: ${GradeCalculator.formatNote(preview)} · se conserva la nota original'
                              : 'Escribe la nota nueva para previsualizar la definitiva.',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () {
                          if (base == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Este estudiante aún no tiene notas en el periodo'),
                              ),
                            );
                            return;
                          }
                          final nw = GradeCalculator.parseNote(_newCtrl.text);
                          if (nw == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Escribe una nota entre 1,0 y 5,0'),
                              ),
                            );
                            return;
                          }
                          ctrl.addRecovery(
                            studentId: _studentId!,
                            type: _type,
                            prev: (base * 10).round() / 10.0,
                            nueva: nw,
                            rule: _rule,
                            obs: _obsCtrl.text,
                          );
                          _newCtrl.clear();
                          _obsCtrl.clear();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Registro guardado')),
                          );
                        },
                        child: Text('Guardar ${_type.toLowerCase()}'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Registradas en Periodo ${ctrl.period} (${history.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (history.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Aún no hay registros en este periodo.'),
                  ),
                )
              else
                ...history.map((r) {
                  final st = studentsById[r.studentId];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        st != null ? ctrl.displayName(st) : 'Estudiante',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${r.type} · ${GradeCalculator.formatNote(r.prev)} → ${GradeCalculator.formatNote(r.nueva)} · ${r.date}${r.obs.isNotEmpty ? " · ${r.obs}" : ""}',
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline, color: cs.error),
                        onPressed: () => ctrl.deleteRecovery(r.id),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
