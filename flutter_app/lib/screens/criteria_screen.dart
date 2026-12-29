import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';

class CriteriaScreen extends StatelessWidget {
  final AppController ctrl;

  const CriteriaScreen({super.key, required this.ctrl});

  static const _groups = {
    'criterio': 'Criterio / DBA',
    'especifica': 'Comp. específica',
    'clave': 'Comp. clave',
  };

  static const _colors = [
    '#1F4E8C',
    '#0B6B55',
    '#7C3AED',
    '#B45309',
    '#0E7490',
    '#BE185D',
    '#A12A2A',
    '#4338CA',
  ];

  static Color parseColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final v = int.tryParse('FF$cleaned', radix: 16);
      if (v != null) return Color(v);
    }
    return const Color(0xFF1F4E8C);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final criteria = ctrl.state.criteria;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Criterios y competencias',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  ctrl.loadSampleCriteria();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Criterios de ejemplo agregados'),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Ejemplos'),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo criterio'),
          ),
          body: criteria.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.label_important_outline,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Sin criterios o DBA creados',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Crea códigos cortos (ej. DBA 4.2, CEsp 4, CTEM) para '
                          'etiquetar actividades en la planilla y ver el dominio '
                          'por competencia de cada estudiante.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.tonalIcon(
                          onPressed: ctrl.loadSampleCriteria,
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('Cargar criterios de ejemplo'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: criteria.length,
                  itemBuilder: (context, i) {
                    final cr = criteria[i];
                    final col = parseColor(cr.colorHex);
                    final linkedCount = ctrl.yearData.activities
                        .where((a) => a.criteriaIds.contains(cr.id))
                        .length;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: col.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: col.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            cr.code,
                            style: TextStyle(
                              color: col,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        title: Text(
                          cr.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${_groups[cr.group] ?? cr.group} · $linkedCount actividad(es) en ${ctrl.state.year}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Editar',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _showEditor(context, existing: cr),
                            ),
                            IconButton(
                              tooltip: 'Eliminar',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _confirmDelete(context, cr),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  void _showEditor(BuildContext context, {EvalCriterion? existing}) {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var group = existing?.group ?? 'criterio';
    var colorHex = existing?.colorHex ?? _colors.first;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(
            existing == null
                ? 'Nuevo criterio / competencia'
                : 'Editar criterio',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: codeCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Código corto (ej. DBA 4.2, CEsp 4, CTEM)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Descripción del criterio o competencia',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _groups.containsKey(group) ? group : 'criterio',
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: _groups.entries
                      .map((e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => group = v);
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'Color de etiqueta',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _colors.map((hex) {
                    final c = parseColor(hex);
                    final sel = colorHex == hex;
                    return InkWell(
                      onTap: () => setD(() => colorHex = hex),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: sel
                              ? Border.all(
                                  color: Theme.of(ctx).colorScheme.onSurface,
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: sel
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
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
                final code = codeCtrl.text.trim();
                final name = nameCtrl.text.trim();
                if (code.isEmpty) return;
                ctrl.saveCriterion(
                  EvalCriterion(
                    id: existing?.id ?? genUid(),
                    code: code,
                    name: name.isEmpty ? code : name,
                    group: group,
                    colorHex: colorHex,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, EvalCriterion cr) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar ${cr.code}?'),
        content: const Text(
          'Se quitará esta etiqueta de las actividades que la tengan asignada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.deleteCriterion(cr.id);
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}
