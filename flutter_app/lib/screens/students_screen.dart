import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../widgets/student_avatar.dart';
import 'roulette_screen.dart';
import 'student_profile_screen.dart';

class StudentsScreen extends StatefulWidget {
  final AppController ctrl;

  const StudentsScreen({super.key, required this.ctrl});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String _tab = 'est'; // est | cur
  String _query = '';
  bool _showInactive = false;
  bool _bulkMode = false;
  final Set<String> _selected = {};

  AppController get ctrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final course = ctrl.currentCourse;
        final allForCourse =
            ctrl.studentsForCurrentCourse(includeInactive: _showInactive);
        final filtered = allForCourse.where((s) {
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          return s.name.toLowerCase().contains(q) ||
              ctrl.displayName(s).toLowerCase().contains(q);
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Estudiantes y cursos',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              if (course != null && _tab == 'est')
                IconButton(
                  tooltip: 'Ruleta aleatoria',
                  icon: const Icon(Icons.casino_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RouletteScreen(ctrl: ctrl),
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: _bulkMode
              ? null
              : FloatingActionButton.extended(
                  onPressed: () {
                    if (_tab == 'cur' || course == null) {
                      _showCourseDialog(context);
                    } else {
                      _showStudentDialog(context);
                    }
                  },
                  icon: Icon(_tab == 'cur' || course == null
                      ? Icons.add
                      : Icons.person_add_alt_1),
                  label: Text(_tab == 'cur' || course == null
                      ? 'Curso'
                      : 'Estudiante'),
                ),
          bottomNavigationBar: _bulkMode
              ? SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      border: Border(top: BorderSide(color: cs.outlineVariant)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_selected.length} seleccionado(s)',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton(
                              onPressed: _selected.isEmpty ||
                                      ctrl.yearData.courses.length < 2
                                  ? null
                                  : () => _showBulkMoveDialog(context),
                              child: const Text('Cambiar curso'),
                            ),
                            OutlinedButton(
                              onPressed: _selected.isEmpty
                                  ? null
                                  : () {
                                      ctrl.bulkSetOff(_selected, true);
                                      setState(() => _selected.clear());
                                    },
                              child: const Text('Inactivar'),
                            ),
                            if (_showInactive)
                              OutlinedButton(
                                onPressed: _selected.isEmpty
                                    ? null
                                    : () {
                                        ctrl.bulkSetOff(_selected, false);
                                        setState(() => _selected.clear());
                                      },
                                child: const Text('Reactivar'),
                              ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: cs.error,
                                foregroundColor: cs.onError,
                              ),
                              onPressed: _selected.isEmpty
                                  ? null
                                  : () => _confirmBulkDelete(context),
                              child: const Text('Eliminar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'est', label: Text('Estudiantes')),
                  ButtonSegment(value: 'cur', label: Text('Cursos')),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() {
                  _tab = s.first;
                  _bulkMode = false;
                  _selected.clear();
                }),
              ),
              const SizedBox(height: 10),
              if (_tab == 'cur')
                ..._buildCoursesList(context, cs)
              else ...[
                if (ctrl.yearData.courses.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ctrl.yearData.courses.map((c) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8, bottom: 8),
                          child: ChoiceChip(
                            label: Text(c.name),
                            selected: c.id == course?.id,
                            onSelected: (_) {
                              ctrl.selectCourse(c.id);
                              setState(() => _selected.clear());
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Buscar estudiante por nombre...',
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Nombre'),
                      selected: ctrl.state.settings.orden != 'apellido',
                      onSelected: (_) => ctrl.setOrderMode('nombre'),
                    ),
                    ChoiceChip(
                      label: const Text('Apellido'),
                      selected: ctrl.state.settings.orden == 'apellido',
                      onSelected: (_) => ctrl.setOrderMode('apellido'),
                    ),
                    FilterChip(
                      label: const Text('Inactivos'),
                      selected: _showInactive,
                      onSelected: (v) => setState(() => _showInactive = v),
                    ),
                    FilterChip(
                      label: Text(_bulkMode ? 'Listo' : 'Seleccionar varios'),
                      selected: _bulkMode,
                      onSelected: (v) => setState(() {
                        _bulkMode = v;
                        _selected.clear();
                      }),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.upload_file, size: 16),
                      label: const Text('Importar lista'),
                      onPressed: () => _showImportListDialog(context),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.casino_outlined, size: 16),
                      label: const Text('Ruleta'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RouletteScreen(ctrl: ctrl),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_bulkMode && filtered.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          if (_selected.length == filtered.length) {
                            _selected.clear();
                          } else {
                            _selected
                              ..clear()
                              ..addAll(filtered.map((s) => s.id));
                          }
                        });
                      },
                      child: Text(_selected.length == filtered.length
                          ? 'Desmarcar todos'
                          : 'Seleccionar todos (${filtered.length})'),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (filtered.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No hay estudiantes que coincidan.'),
                    ),
                  )
                else
                  ...filtered.map((s) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: _bulkMode
                            ? Checkbox(
                                value: _selected.contains(s.id),
                                onChanged: (v) => setState(() {
                                  if (v == true) {
                                    _selected.add(s.id);
                                  } else {
                                    _selected.remove(s.id);
                                  }
                                }),
                              )
                            : StudentAvatar(student: s, radius: 20),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ctrl.displayName(s),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  decoration: s.off
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            if (s.off)
                              const Padding(
                                padding: EdgeInsets.only(left: 6),
                                child: Text(
                                  'Inactivo',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          s.guardian.name.isEmpty
                              ? 'Toca para ver ficha, foto y evolución'
                              : '${s.guardian.name}${s.guardian.phone.isNotEmpty ? " · ${s.guardian.phone}" : ""}',
                        ),
                        trailing: _bulkMode
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FilterChip(
                                    visualDensity: VisualDensity.compact,
                                    label: const Text('Pref.'),
                                    selected: s.pref,
                                    onSelected: (_) =>
                                        ctrl.togglePreferential(s.id),
                                  ),
                                  IconButton(
                                    tooltip: 'Editar datos',
                                    icon: const Icon(Icons.edit_outlined, size: 19),
                                    onPressed: () =>
                                        _showStudentDialog(context, existing: s),
                                  ),
                                ],
                              ),
                        onTap: () {
                          if (_bulkMode) {
                            setState(() {
                              if (_selected.contains(s.id)) {
                                _selected.remove(s.id);
                              } else {
                                _selected.add(s.id);
                              }
                            });
                          } else {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => StudentProfileScreen(
                                  ctrl: ctrl,
                                  studentId: s.id,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    );
                  }),
              ],
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildCoursesList(BuildContext context, ColorScheme cs) {
    if (ctrl.yearData.courses.isEmpty) {
      return const [
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Aún no hay cursos creados.'),
          ),
        ),
      ];
    }
    return ctrl.yearData.courses.map((c) {
      final count = ctrl.yearData.students
          .where((s) => s.courseId == c.id && !s.off)
          .length;
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          title: Text(
            c.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${c.subject.isEmpty ? "Sin asignatura" : c.subject} · $count estudiantes activos',
          ),
          trailing: IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _showCourseDialog(context, existing: c),
          ),
          onTap: () {
            ctrl.selectCourse(c.id);
            setState(() => _tab = 'est');
          },
        ),
      );
    }).toList();
  }

  Future<void> _showCourseDialog(
    BuildContext context, {
    Course? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final subjCtrl = TextEditingController(text: existing?.subject ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Nuevo curso' : 'Editar curso'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Curso (ej. 11-B)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: subjCtrl,
              decoration: const InputDecoration(labelText: 'Asignatura'),
            ),
          ],
        ),
        actions: [
          if (existing != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () {
                ctrl.deleteCourse(existing.id);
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
                  ctrl.addCourse(nameCtrl.text, subjCtrl.text);
                } else {
                  ctrl.updateCourse(existing.id, nameCtrl.text, subjCtrl.text);
                }
                Navigator.pop(ctx);
              }
            },
            child: Text(existing == null ? 'Crear' : 'Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showStudentDialog(
    BuildContext context, {
    Student? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final apCtrl = TextEditingController(text: existing?.ap ?? '');
    final docCtrl = TextEditingController(text: existing?.doc ?? '');
    final ingCtrl = TextEditingController(text: existing?.ing ?? '');
    final gNameCtrl =
        TextEditingController(text: existing?.guardian.name ?? '');
    final gRelCtrl = TextEditingController(text: existing?.guardian.rel ?? '');
    final gPhoneCtrl =
        TextEditingController(text: existing?.guardian.phone ?? '');
    final gEmailCtrl =
        TextEditingController(text: existing?.guardian.email ?? '');
    var pref = existing?.pref ?? false;
    var off = existing?.off ?? false;
    var courseId = existing?.courseId ?? ctrl.currentCourse?.id ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title:
              Text(existing == null ? 'Nuevo estudiante' : 'Editar estudiante'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: existing == null,
                    decoration:
                        const InputDecoration(labelText: 'Nombre completo'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: apCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Apellidos (opcional)',
                      hintText: 'Solo si el orden por apellido no coincide',
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (ctrl.yearData.courses.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: DropdownButtonFormField<String>(
                        value: courseId,
                        decoration: const InputDecoration(labelText: 'Curso'),
                        items: ctrl.yearData.courses
                            .map((c) => DropdownMenuItem(
                                value: c.id, child: Text(c.name)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => courseId = v);
                        },
                      ),
                    ),
                  TextField(
                    controller: docCtrl,
                    decoration: const InputDecoration(labelText: 'Documento'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: ingCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Fecha de ingreso (YYYY-MM-DD, opcional)',
                      hintText: 'Actividades anteriores quedan eximidas',
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: pref,
                    title: const Text('Ubicación preferencial en el aula'),
                    onChanged: (v) => setState(() => pref = v ?? false),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: off,
                    title: const Text('Inactivo (retirado)'),
                    onChanged: (v) => setState(() => off = v ?? false),
                  ),
                  const Divider(),
                  TextField(
                    controller: gNameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Nombre del acudiente'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: gRelCtrl,
                    decoration: const InputDecoration(labelText: 'Parentesco'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: gPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: 'Celular / WhatsApp'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: gEmailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Correo'),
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
                  ctrl.deleteStudent(existing.id);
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
                if (nameCtrl.text.trim().isEmpty) return;
                if (existing == null) {
                  ctrl.addStudent(
                    name: nameCtrl.text,
                    ap: apCtrl.text,
                    doc: docCtrl.text,
                    ing: ingCtrl.text,
                    pref: pref,
                    off: off,
                    courseId: courseId,
                    guardianName: gNameCtrl.text,
                    guardianRel: gRelCtrl.text,
                    guardianPhone: gPhoneCtrl.text,
                    guardianEmail: gEmailCtrl.text,
                  );
                } else {
                  ctrl.updateStudent(existing.copyWith(
                    courseId: courseId,
                    name: nameCtrl.text.trim(),
                    ap: apCtrl.text.trim(),
                    doc: docCtrl.text.trim(),
                    ing: ingCtrl.text.trim(),
                    pref: pref,
                    off: off,
                    guardian: Guardian(
                      name: gNameCtrl.text.trim(),
                      rel: gRelCtrl.text.trim(),
                      phone: gPhoneCtrl.text.trim(),
                      email: gEmailCtrl.text.trim(),
                    ),
                  ));
                }
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showImportListDialog(BuildContext context) async {
    final tc = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar lista de estudiantes'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Una línea por estudiante: Nombre; Acudiente; Celular; Correo (solo el nombre es obligatorio).',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final raw = await ctrl.pickStudentsTextFile();
                    if (raw != null && raw.trim().isNotEmpty) {
                      tc.text = raw;
                    }
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('No se pudo leer el archivo: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: const Text('Cargar archivo (.csv / .txt)'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: tc,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'Ana María Rojas; Marta Rojas; 3100000000; marta@correo.com',
              ),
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
              final n = ctrl.importStudentsFromText(tc.text);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$n estudiante(s) importado(s)')),
              );
            },
            child: const Text('Importar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showBulkMoveDialog(BuildContext context) async {
    final others = ctrl.yearData.courses
        .where((c) => c.id != ctrl.currentCourse?.id)
        .toList();
    if (others.isEmpty) return;
    var toId = others.first.id;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Cambiar de curso'),
          content: DropdownButtonFormField<String>(
            value: toId,
            decoration: const InputDecoration(labelText: 'Curso de destino'),
            items: others
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => toId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                ctrl.bulkMoveStudents(_selected, toId);
                setState(() => _selected.clear());
                Navigator.pop(ctx);
              },
              child: const Text('Mover'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmBulkDelete(BuildContext context) async {
    final count = _selected.length;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar seleccionados?'),
        content: Text(
          'Se eliminarán $count estudiante(s) junto con sus notas y nivelaciones.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.bulkDeleteStudents(_selected);
              setState(() => _selected.clear());
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}
