import 'package:flutter/material.dart';
import '../state/app_controller.dart';

class StudentsScreen extends StatefulWidget {
  final AppController ctrl;

  const StudentsScreen({super.key, required this.ctrl});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final course = ctrl.currentCourse;
        final students = ctrl.currentStudents.where((s) {
          if (_query.trim().isEmpty) return true;
          return s.name.toLowerCase().contains(_query.trim().toLowerCase());
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Estudiantes · ${course?.name ?? ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.class_outlined),
                tooltip: 'Nuevo curso',
                onPressed: () => _showAddCourse(context),
              ),
            ],
          ),
          floatingActionButton: course == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showAddStudent(context),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Estudiante'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar estudiante por nombre...',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              ...students.map((s) {
                final initials = s.name
                    .trim()
                    .split(RegExp(r'\s+'))
                    .where((w) => w.isNotEmpty)
                    .take(2)
                    .map((w) => w[0].toUpperCase())
                    .join();
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(child: Text(initials)),
                    title: Text(
                      s.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      s.guardian.name.isEmpty
                          ? 'Sin acudiente registrado'
                          : '${s.guardian.name}${s.guardian.phone.isNotEmpty ? " · ${s.guardian.phone}" : ""}',
                    ),
                    trailing: FilterChip(
                      label: const Text('Pref.'),
                      selected: s.pref,
                      onSelected: (_) => ctrl.togglePreferential(s.id),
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

  Future<void> _showAddCourse(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final subjCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo curso'),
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
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                widget.ctrl.addCourse(nameCtrl.text, subjCtrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddStudent(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final gNameCtrl = TextEditingController();
    final gPhoneCtrl = TextEditingController();
    var pref = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nuevo estudiante'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nombre completo'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: gNameCtrl,
                  decoration: const InputDecoration(labelText: 'Acudiente'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: gPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Celular / WhatsApp'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: pref,
                  title: const Text('Ubicación preferencial'),
                  onChanged: (v) => setState(() => pref = v ?? false),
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
                if (nameCtrl.text.trim().isNotEmpty) {
                  widget.ctrl.addStudent(
                    name: nameCtrl.text,
                    pref: pref,
                    guardianName: gNameCtrl.text,
                    guardianPhone: gPhoneCtrl.text,
                  );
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
