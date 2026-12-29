import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../state/app_controller.dart';

class HolidaysScreen extends StatelessWidget {
  final AppController ctrl;

  const HolidaysScreen({super.key, required this.ctrl});

  static const _kindLabels = {
    'festivo': 'Festivo',
    'receso': 'Receso / Vacaciones',
    'institucional': 'Jornada institucional',
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final list = ctrl.sortedHolidays;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Festivos e inhábiles · ${ctrl.state.year}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  final added = ctrl.preloadColombianHolidays();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        added > 0
                            ? 'Se cargaron $added festivos de Colombia (${ctrl.state.year})'
                            : 'Los festivos de ${ctrl.state.year} ya estaban cargados',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Colombia'),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showAddDialog(context),
            icon: const Icon(Icons.event_busy_outlined),
            label: const Text('Agregar día / receso'),
          ),
          body: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.event_busy, size: 48, color: cs.primary),
                        const SizedBox(height: 10),
                        const Text(
                          'Sin días festivos o inhábiles registrados',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Los días inhábiles se marcan automáticamente en Asistencia, '
                          'Planeación e Inicio para evitar ausencias o alertas falsas.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final added = ctrl.preloadColombianHolidays();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '$added festivos cargados para ${ctrl.state.year}',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.flag_outlined),
                          label: Text('Cargar festivos de Colombia ${ctrl.state.year}'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final h = list[i];
                    Color badgeColor;
                    switch (h.kind) {
                      case 'receso':
                        badgeColor = const Color(0xFF0E7490);
                        break;
                      case 'institucional':
                        badgeColor = const Color(0xFF7C3AED);
                        break;
                      default:
                        badgeColor = const Color(0xFFB45309);
                    }
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            h.date.length >= 10 ? h.date.substring(5) : h.date,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        title: Text(
                          h.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${h.date} · ${_kindLabels[h.kind] ?? h.kind}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Eliminar',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => ctrl.deleteHoliday(h.date),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _showAddDialog(BuildContext context) async {
    var rangeMode = false;
    var start = GradeCalculator.todayIso();
    var end = start;
    var kind = 'festivo';
    final nameCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Nuevo día festivo o inhábil'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Un día')),
                    ButtonSegment(value: true, label: Text('Rango / Receso')),
                  ],
                  selected: {rangeMode},
                  onSelectionChanged: (s) => setD(() {
                    rangeMode = s.first;
                    if (rangeMode) kind = 'receso';
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Motivo / nombre',
                    hintText: rangeMode
                        ? 'Ej.: Semana de receso de octubre'
                        : 'Ej.: Jornada pedagógica',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: kind,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: _kindLabels.entries
                      .map((e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => kind = v);
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final init = DateTime.tryParse(start) ?? DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: init,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setD(() {
                        start = GradeCalculator.todayIso(picked);
                        if (end.compareTo(start) < 0) end = start;
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(rangeMode ? 'Desde: $start' : 'Fecha: $start'),
                ),
                if (rangeMode) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final init = DateTime.tryParse(end) ?? DateTime.now();
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: init,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setD(() => end = GradeCalculator.todayIso(picked));
                      }
                    },
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text('Hasta: $end'),
                  ),
                ],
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
                final title = nameCtrl.text.trim().isEmpty
                    ? (_kindLabels[kind] ?? 'Día inhábil')
                    : nameCtrl.text.trim();
                if (rangeMode) {
                  final n = ctrl.addHolidayRange(start, end, title, kind);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$n día(s) agregados')),
                  );
                } else {
                  ctrl.saveHoliday(
                    HolidayEntry(date: start, name: title, kind: kind),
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
    nameCtrl.dispose();
  }
}
