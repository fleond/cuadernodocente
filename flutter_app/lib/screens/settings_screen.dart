import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/reminder_service.dart';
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
      pass: widget.ctrl.parseGrade(_passCtrl.text),
      absMin: widget.ctrl.parseGrade(_absMinCtrl.text),
      umbral: int.tryParse(_umbralCtrl.text.trim()),
      pais: _paisCtrl.text,
      keepSnaps: int.tryParse(_keepCtrl.text.trim()),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ajustes guardados')),
    );
  }

  Future<void> _editScaleLevelsDialog(BuildContext context) async {
    final s = widget.ctrl.state.settings.scale;
    final levels = List<ScaleLevel>.from(s.levels);
    final lblCtrls =
        levels.map((l) => TextEditingController(text: l.label)).toList();
    final minCtrls = levels
        .map((l) =>
            TextEditingController(text: GradeCalculator.formatNote(l.minScore)))
        .toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Personalizar niveles SIEE'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(levels.length, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: lblCtrls[i],
                          decoration: InputDecoration(
                            labelText: 'Nivel ${i + 1}',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: minCtrls[i],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Desde',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final next = <ScaleLevel>[];
              for (var i = 0; i < levels.length; i++) {
                final raw = minCtrls[i].text.trim().replaceAll(',', '.');
                final parsed = double.tryParse(raw) ?? levels[i].minScore;
                final lbl = lblCtrls[i].text.trim().isEmpty
                    ? levels[i].label
                    : lblCtrls[i].text.trim();
                next.add(levels[i].copyWith(
                  label: lbl,
                  shortLabel: lbl.length > 5 ? '${lbl.substring(0, 4)}.' : lbl,
                  minScore: parsed,
                ));
              }
              widget.ctrl.updateScale(s.copyWith(
                presetId: 'custom',
                levels: next,
              ));
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    for (final c in lblCtrls) {
      c.dispose();
    }
    for (final c in minCtrls) {
      c.dispose();
    }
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Escala de valoración (SIEE / desempeños)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mostrar niveles de desempeño'),
                        subtitle: const Text(
                          'Se muestran en Inicio, Notas, Planilla e Informe PDF',
                        ),
                        value: s.scale.enabled,
                        onChanged: ctrl.setScaleEnabled,
                      ),
                      if (s.scale.enabled) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ('col_siee', 'Colombia SIEE (1–5)'),
                            ('latam_10', 'Escala 0–10'),
                            ('pct_100', 'Escala 0–100'),
                            ('letras', 'Letras (A–F)'),
                          ].map((p) {
                            return ChoiceChip(
                              label: Text(p.$2),
                              selected: s.scale.presetId == p.$1,
                              onSelected: (_) {
                                ctrl.setScalePreset(p.$1);
                                _passCtrl.text = GradeCalculator.formatNote(
                                  ctrl.state.settings.pass,
                                );
                                _absMinCtrl.text = GradeCalculator.formatNote(
                                  ctrl.state.settings.absMin,
                                );
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.scale.levels
                              .map((l) =>
                                  '${l.label} ≥ ${GradeCalculator.formatNote(l.minScore)}')
                              .join(' · '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _editScaleLevelsDialog(context),
                          icon: const Icon(Icons.tune, size: 18),
                          label: const Text('Personalizar niveles y rangos'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recordatorios locales',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Avisar antes de cada clase'),
                        subtitle: Text(
                          ReminderService.supportsNativeReminders
                              ? 'Notificación en Android según tu Horario docente'
                              : 'Disponible como notificación nativa en Android',
                        ),
                        value: s.classReminders,
                        onChanged: (v) async {
                          final n =
                              await ctrl.updateReminders(classReminders: v);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(v
                                    ? 'Recordatorios activos ($n programados)'
                                    : 'Recordatorios de clase desactivados'),
                              ),
                            );
                          }
                        },
                      ),
                      if (s.classReminders) ...[
                        Wrap(
                          spacing: 8,
                          children: [5, 10, 15, 30].map((m) {
                            return ChoiceChip(
                              label: Text('$m min antes'),
                              selected: s.reminderMinutes == m,
                              onSelected: (_) =>
                                  ctrl.updateReminders(reminderMinutes: m),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                      ],
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Recordatorio semanal de copia'),
                        subtitle: const Text(
                          'Cada viernes a las 17:00 para respaldar tus datos',
                        ),
                        value: s.weeklyBackupReminder,
                        onChanged: (v) =>
                            ctrl.updateReminders(weeklyBackupReminder: v),
                      ),
                      if (ReminderService.supportsNativeReminders)
                        OutlinedButton.icon(
                          onPressed: () async {
                            await ctrl.sendTestReminder();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Notificación de prueba enviada'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                          ),
                          label: const Text('Probar notificación ahora'),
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
