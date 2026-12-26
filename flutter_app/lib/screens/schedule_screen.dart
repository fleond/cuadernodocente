import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import 'planner_screen.dart';

class ScheduleScreen extends StatefulWidget {
  final AppController ctrl;
  final ValueChanged<int>? onJumpTab;

  const ScheduleScreen({super.key, required this.ctrl, this.onJumpTab});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const _dayShort = {
    1: 'Lun',
    2: 'Mar',
    3: 'Mié',
    4: 'Jue',
    5: 'Vie',
    6: 'Sáb',
  };
  static const _dayLong = {
    1: 'Lunes',
    2: 'Martes',
    3: 'Miércoles',
    4: 'Jueves',
    5: 'Viernes',
    6: 'Sábado',
  };

  late int _day;

  @override
  void initState() {
    super.initState();
    final w = DateTime.now().weekday;
    _day = (w >= 1 && w <= 6) ? w : 1;
  }

  String _fmtDur(int mins) {
    final h = mins ~/ 60;
    final r = mins % 60;
    if (h > 0 && r > 0) return '$h h $r min';
    if (h > 0) return '$h h';
    return '$r min';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final courseMap = {for (final c in ctrl.yearData.courses) c.id: c};
        final totalMin = ctrl.weeklyScheduleMinutes();
        final cur = ctrl.currentOrNextClass();
        final dayList = ctrl.blocksForDay(_day);

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Horario docente',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          floatingActionButton: ctrl.yearData.courses.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showBlockDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Clase'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CARGA ACADÉMICA SEMANAL',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurfaceVariant,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _fmtDur(totalMin),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${ctrl.yearData.sched.length} clase(s) por semana',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (cur != null) ...[
                const SizedBox(height: 10),
                Card(
                  color: cs.primaryContainer,
                  child: ListTile(
                    title: Text(
                      '${cur.isNow ? "Ahora" : "Sigue"}: ${courseMap[cur.block.courseId]?.name ?? "Curso"}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    subtitle: Text(
                      '${cur.block.start}–${cur.block.end}${cur.block.room.isNotEmpty ? " · ${cur.block.room}" : ""} · ${cur.isNow ? "termina" : "empieza"} en ${_fmtDur(cur.minutes)}',
                      style: TextStyle(color: cs.onPrimaryContainer),
                    ),
                    trailing: FilledButton(
                      onPressed: () => _openBlockActions(context, cur.block),
                      child: const Text('Abrir'),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [1, 2, 3, 4, 5, 6].map((d) {
                    final n = ctrl.blocksForDay(d).length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${_dayShort[d]} ($n)'),
                        selected: _day == d,
                        onSelected: (_) => setState(() => _day = d),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _dayLong[_day] ?? '',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (dayList.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Sin clases programadas este día.'),
                  ),
                )
              else
                ...dayList.map((b) {
                  final c = courseMap[b.courseId];
                  final subj = b.subject.isNotEmpty
                      ? b.subject
                      : (c?.subject ?? ctrl.state.settings.asignatura);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            b.start,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                          Text(
                            b.end,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      title: Text(
                        c?.name ?? 'Curso eliminado',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '$subj${b.room.isNotEmpty ? " · ${b.room}" : ""}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _showBlockDialog(context, existing: b),
                      ),
                      onTap: () => _openBlockActions(context, b),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openBlockActions(BuildContext context, ScheduleBlock b) async {
    final ctrl = widget.ctrl;
    final courseName = ctrl.yearData.courses
            .where((c) => c.id == b.courseId)
            .map((c) => c.name)
            .join();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              courseName.isEmpty ? 'Clase' : courseName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text('${_dayLong[b.day]} · ${b.start}–${b.end}'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                ctrl.selectCourse(b.courseId);
                Navigator.pop(ctx);
                Navigator.pop(context);
                widget.onJumpTab?.call(2);
              },
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Pasar lista'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () {
                ctrl.selectCourse(b.courseId);
                Navigator.pop(ctx);
                Navigator.pop(context);
                widget.onJumpTab?.call(1);
              },
              icon: const Icon(Icons.grade_outlined),
              label: const Text('Ver notas'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                ctrl.selectCourse(b.courseId);
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PlannerScreen(ctrl: ctrl, initialCourseId: b.courseId),
                  ),
                );
              },
              icon: const Icon(Icons.event_note_outlined),
              label: const Text('Planeación del grupo'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBlockDialog(
    BuildContext context, {
    ScheduleBlock? existing,
  }) async {
    final ctrl = widget.ctrl;
    final courses = ctrl.yearData.courses;
    if (courses.isEmpty) return;

    var courseId = existing?.courseId ?? ctrl.currentCourse?.id ?? courses.first.id;
    if (!courses.any((c) => c.id == courseId)) courseId = courses.first.id;
    final selectedDays = <int>{existing?.day ?? _day};
    final startCtrl = TextEditingController(text: existing?.start ?? '07:00');
    final endCtrl = TextEditingController(text: existing?.end ?? '07:55');
    final subjCtrl = TextEditingController(text: existing?.subject ?? '');
    final roomCtrl = TextEditingController(text: existing?.room ?? '');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva clase' : 'Editar clase'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: courseId,
                    decoration: const InputDecoration(labelText: 'Curso'),
                    items: courses
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => courseId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [1, 2, 3, 4, 5, 6].map((d) {
                      return FilterChip(
                        label: Text(_dayShort[d]!),
                        selected: selectedDays.contains(d),
                        onSelected: (on) {
                          setState(() {
                            if (existing != null) {
                              selectedDays
                                ..clear()
                                ..add(d);
                            } else if (on) {
                              selectedDays.add(d);
                            } else if (selectedDays.length > 1) {
                              selectedDays.remove(d);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: startCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Inicio (HH:mm)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: endCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Fin (HH:mm)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: subjCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Asignatura (opcional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: roomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Aula o laboratorio (opcional)',
                    ),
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
                  ctrl.deleteScheduleBlock(existing.id);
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
                final err = ctrl.saveScheduleBlocks(
                  existingId: existing?.id,
                  days: selectedDays.toList()..sort(),
                  start: startCtrl.text.trim(),
                  end: endCtrl.text.trim(),
                  courseId: courseId,
                  subject: subjCtrl.text,
                  room: roomCtrl.text,
                );
                if (err != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err)),
                  );
                } else {
                  setState(() {});
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
