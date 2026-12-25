import 'package:flutter/material.dart';
import '../state/app_controller.dart';

class YearsScreen extends StatelessWidget {
  final AppController ctrl;

  const YearsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final years = ctrl.yearList;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Años lectivos',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showNewYearDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo año'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              const Text(
                'Cada año lectivo guarda por separado sus cursos, estudiantes, notas, asistencia, observador, horario y planeación.',
              ),
              const SizedBox(height: 12),
              ...years.map((y) {
                final data = ctrl.state.years[y]!;
                final active = y == ctrl.state.year;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: active ? cs.primaryContainer : null,
                  child: ListTile(
                    title: Row(
                      children: [
                        Text(
                          y,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (active) ...[
                          const SizedBox(width: 8),
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('En uso'),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      '${data.courses.length} curso(s) · ${data.students.length} estudiante(s) · ${data.activities.length} actividad(es)',
                    ),
                    trailing: years.length > 1
                        ? IconButton(
                            icon: Icon(Icons.delete_outline, color: cs.error),
                            onPressed: () => _confirmDelete(context, y),
                          )
                        : null,
                    onTap: () {
                      ctrl.selectYear(y);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Año $y abierto')),
                      );
                    },
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showNewYearDialog(BuildContext context) async {
    final nextNum = (int.tryParse(ctrl.state.year) ?? DateTime.now().year) + 1;
    final nameCtrl = TextEditingController(text: '$nextNum');
    var fromYear = ctrl.state.year;
    var copyCourses = true;
    var copyCats = true;
    var copySched = true;
    var copyStudents = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nuevo año lectivo'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del año (ej. 2027)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: fromYear,
                  decoration: const InputDecoration(labelText: 'Copiar desde'),
                  items: ctrl.yearList
                      .map((y) => DropdownMenuItem(value: y, child: Text(y)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => fromYear = v);
                  },
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: copyCourses,
                  title: const Text('Copiar cursos'),
                  onChanged: (v) => setState(() => copyCourses = v ?? true),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: copyCats,
                  title: const Text('Copiar categorías y porcentajes'),
                  onChanged: copyCourses
                      ? (v) => setState(() => copyCats = v ?? true)
                      : null,
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: copySched,
                  title: const Text('Copiar horario'),
                  onChanged: copyCourses
                      ? (v) => setState(() => copySched = v ?? true)
                      : null,
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: copyStudents,
                  title: const Text('Copiar estudiantes activos (sin notas)'),
                  onChanged: copyCourses
                      ? (v) => setState(() => copyStudents = v ?? false)
                      : null,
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
                final created = ctrl.createYear(
                  nameCtrl.text,
                  copyFromYear: fromYear,
                  copyCourses: copyCourses,
                  copyCats: copyCats,
                  copySched: copySched,
                  copyStudents: copyStudents,
                );
                if (created == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Ese año ya existe o no es válido'),
                    ),
                  );
                } else {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Año $created creado')),
                  );
                }
              },
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, String y) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar el año $y?'),
        content: const Text(
          'Se guardará una copia local antes de eliminarlo. Esta acción borra los cursos, notas y asistencia de ese año.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.deleteYear(y);
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}
