import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_controller.dart';

class BackupsScreen extends StatelessWidget {
  final AppController ctrl;

  const BackupsScreen({super.key, required this.ctrl});

  String _fmtTs(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mi = d.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year} $hh:$mi';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final snaps = ctrl.snapshots;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Copias de seguridad',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Card(
                color: cs.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        snaps.isEmpty
                            ? 'Sin copias guardadas aún'
                            : 'Última copia: ${_fmtTs(snaps.first.ts)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        '${snaps.length} copia(s) local(es) en este dispositivo',
                        style: TextStyle(color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () {
                          ctrl.takeSnapshot('Manual');
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copia local creada')),
                          );
                        },
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Crear copia ahora'),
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Exportar e importar (100 % compatible con v1.3.0)',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          try {
                            final path = await ctrl.shareOrSaveBackupFile();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Copia lista: $path')),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Enviar / guardar archivo .json'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () async {
                          try {
                            final msg = await ctrl.pickAndImportBackupFile();
                            if (msg != null && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg)),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error al importar: $e'),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('Importar archivo .json'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: ctrl.exportBackupJson()),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Copia JSON copiada'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Copiar texto'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showImportDialog(context),
                              icon: const Icon(Icons.restore, size: 16),
                              label: const Text('Pegar y restaurar'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Historial de copias locales (${snaps.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (snaps.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Usa «Crear copia ahora» para guardar tu primer respaldo.'),
                  ),
                )
              else
                ...snaps.map((s) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          s.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${_fmtTs(s.ts)} · ${(s.size / 1024).toStringAsFixed(1)} KB',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () {
                                ctrl.restoreSnapshot(s.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Copia restaurada')),
                                );
                              },
                              child: const Text('Restaurar'),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: cs.error),
                              onPressed: () => ctrl.deleteSnapshot(s.id),
                            ),
                          ],
                        ),
                      ),
                    )),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showImportDialog(BuildContext context) async {
    final tc = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar desde texto JSON'),
        content: TextField(
          controller: tc,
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
                ctrl.takeSnapshot('Antes de restaurar');
                final msg = ctrl.importBackupJson(tc.text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(msg)),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error al restaurar: $e')),
                );
              }
            },
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
  }
}
