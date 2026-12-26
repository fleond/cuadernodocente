import 'package:flutter/material.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class SettingsScreen extends StatefulWidget {
  final AppController ctrl;

  const SettingsScreen({super.key, required this.ctrl});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _docCtrl;
  late final TextEditingController _asigCtrl;
  late final TextEditingController _instCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _absMinCtrl;
  late final TextEditingController _umbralCtrl;
  late final TextEditingController _paisCtrl;
  late final TextEditingController _keepCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.ctrl.state.settings;
    _docCtrl = TextEditingController(text: s.docente);
    _asigCtrl = TextEditingController(text: s.asignatura);
    _instCtrl = TextEditingController(text: s.institucion);
    _passCtrl = TextEditingController(text: GradeCalculator.formatNote(s.pass));
    _absMinCtrl =
        TextEditingController(text: GradeCalculator.formatNote(s.absMin));
    _umbralCtrl = TextEditingController(text: '${s.umbral}');
    _paisCtrl = TextEditingController(text: s.pais);
    _keepCtrl = TextEditingController(text: '${s.keepSnaps}');
  }

  @override
  void dispose() {
    _docCtrl.dispose();
    _asigCtrl.dispose();
    _instCtrl.dispose();
    _passCtrl.dispose();
    _absMinCtrl.dispose();
    _umbralCtrl.dispose();
    _paisCtrl.dispose();
    _keepCtrl.dispose();
    super.dispose();
  }

  void _save() {
    widget.ctrl.updateSettings(
      docente: _docCtrl.text,
      asignatura: _asigCtrl.text,
      institucion: _instCtrl.text,
      pass: GradeCalculator.parseNote(_passCtrl.text),
      absMin: GradeCalculator.parseNote(_absMinCtrl.text),
      umbral: int.tryParse(_umbralCtrl.text.trim()),
      pais: _paisCtrl.text,
      keepSnaps: int.tryParse(_keepCtrl.text.trim()),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ajustes guardados')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final s = ctrl.state.settings;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Ajustes',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              TextButton(onPressed: _save, child: const Text('Guardar')),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      TextField(
                        controller: _docCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tu nombre (firma de informes)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _asigCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Asignatura por defecto',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _instCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Institución'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _passCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Nota aprobatoria',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _absMinCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Nota por ausencia',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _umbralCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Faltas para alertar',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _paisCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Prefijo WhatsApp',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: s.nper,
                              decoration: const InputDecoration(
                                labelText: 'Periodos del año',
                              ),
                              items: [1, 2, 3, 4, 5, 6]
                                  .map((n) => DropdownMenuItem(
                                        value: n,
                                        child: Text('$n periodos'),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) ctrl.updateSettings(nper: v);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _keepCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Copias a conservar',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: s.fmtn,
                        decoration: const InputDecoration(
                          labelText: 'Cómo escribes los nombres',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'na',
                            child: Text('Nombres y luego apellidos'),
                          ),
                          DropdownMenuItem(
                            value: 'an',
                            child: Text('Apellidos y luego nombres'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) ctrl.updateSettings(fmtn: v);
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: s.nap,
                        decoration: const InputDecoration(
                          labelText: 'Apellidos por estudiante',
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 2, child: Text('Dos apellidos')),
                          DropdownMenuItem(value: 1, child: Text('Un apellido')),
                        ],
                        onChanged: (v) {
                          if (v != null) ctrl.updateSettings(nap: v);
                        },
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _save,
                          child: const Text('Guardar ajustes'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  ctrl.loadDemo();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Datos de ejemplo cargados')),
                  );
                },
                icon: const Icon(Icons.science_outlined),
                label: const Text('Cargar datos de ejemplo (10-A)'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => _confirmWipe(context),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Borrar todos los datos locales'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmWipe(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar todos los datos?'),
        content: const Text(
          'Se guardará una copia local antes de vaciar el cuaderno.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              widget.ctrl.wipeAllData();
              Navigator.pop(ctx);
            },
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
  }
}
