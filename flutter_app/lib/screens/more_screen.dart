import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_controller.dart';
import 'observer_screen.dart';
import 'students_screen.dart';

class MoreScreen extends StatelessWidget {
  final AppController ctrl;

  const MoreScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final themes = const [
      ('sepia', 'Papel sepia', 'Cálido, como un cuaderno'),
      ('claro', 'Claro', 'Verde docente clásico'),
      ('oscuro', 'Oscuro', 'Descanso visual nocturno'),
      ('contraste', 'Alto contraste', 'Amarillo sobre negro'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.policy_outlined),
                title: const Text(
                  'Observador de convivencia',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Anotaciones positivas, llamados y compromisos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ObserverScreen(ctrl: ctrl)),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: const Text(
                  'Estudiantes y cursos',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Gestionar cursos, acudientes y puestos preferenciales'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => StudentsScreen(ctrl: ctrl)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Apariencia (Material 3)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: themes.map((t) {
            return ChoiceChip(
              label: Text(t.$2),
              selected: ctrl.state.settings.themeId == t.$1,
              onSelected: (_) => ctrl.setTheme(t.$1),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'Compatibilidad con Cuaderno del docente v1.3.0',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Puedes probar este prototipo con tus datos reales: en tu app actual abre Más › Copias de seguridad › Copiar texto, y pégalo aquí.',
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => _showImportDialog(context),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Importar copia JSON de v1.3.0'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: ctrl.exportBackupJson()),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copia JSON copiada al portapapeles'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Copiar respaldo JSON'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    ctrl.loadDemo();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Datos de ejemplo cargados')),
                    );
                  },
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Restaurar datos de ejemplo (10-A)'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Prototipo Flutter — Fase 1',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'Arquitectura modular en Dart (models/, services/, state/, screens/, theme/). Se instala aparte de Cuaderno del docente actual para comparar fluidez, peso y diseño sin afectar tus datos.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showImportDialog(BuildContext context) async {
    final textCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar copia JSON'),
        content: TextField(
          controller: textCtrl,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Pega aquí el contenido de tu copia .json...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              try {
                final msg = ctrl.importBackupJson(textCtrl.text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(msg)),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error al importar: $e')),
                );
              }
            },
            child: const Text('Importar'),
          ),
        ],
      ),
    );
  }
}
