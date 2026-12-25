import 'package:flutter/material.dart';
import '../state/app_controller.dart';

class CategoriesScreen extends StatelessWidget {
  final AppController ctrl;

  const CategoriesScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final course = ctrl.currentCourse;
        final cats = ctrl.currentCategories;
        final sum = cats.fold<int>(0, (acc, c) => acc + c.pct);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Categorías · ${course?.name ?? ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: sum == 100 ? cs.primaryContainer : cs.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sum == 100
                      ? 'Suma de porcentajes: 100 % ✓'
                      : 'Suma actual: $sum % (se recomienda ajustar a 100 %)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: sum == 100
                        ? cs.onPrimaryContainer
                        : cs.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...cats.map((k) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                k.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Renombrar',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _renameCategory(context, k.id, k.name),
                            ),
                            IconButton(
                              tooltip: 'Eliminar categoría',
                              icon: Icon(Icons.delete_outline, color: cs.error),
                              onPressed: () => ctrl.deleteCategory(k.id),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Text('Peso porcentual'),
                            const Spacer(),
                            IconButton.filledTonal(
                              onPressed: () => ctrl.changeCategoryPct(k.id, -5),
                              icon: const Icon(Icons.remove),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                '${k.pct} %',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton.filledTonal(
                              onPressed: () => ctrl.changeCategoryPct(k.id, 5),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: ctrl.addCategory,
                icon: const Icon(Icons.add),
                label: const Text('Agregar categoría'),
              ),
              if (ctrl.yearData.courses.length > 1) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    final n = ctrl.copyCategoriesToOtherCourses();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Estructura copiada a $n curso(s)'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Copiar estructura a los demás cursos'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _renameCategory(
    BuildContext context,
    String catId,
    String current,
  ) async {
    final tc = TextEditingController(text: current);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renombrar categoría'),
        content: TextField(controller: tc, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ctrl.updateCategoryName(catId, tc.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
