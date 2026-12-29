import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_controller.dart';

class SyncScreen extends StatefulWidget {
  final AppController ctrl;

  const SyncScreen({super.key, required this.ctrl});

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  late final TextEditingController _cidCtrl;
  late final TextEditingController _secCtrl;
  late final TextEditingController _tagCtrl;

  @override
  void initState() {
    super.initState();
    _cidCtrl = TextEditingController(text: widget.ctrl.syncAuth.clientId);
    _secCtrl = TextEditingController(text: widget.ctrl.syncAuth.clientSecret);
    _tagCtrl = TextEditingController(text: widget.ctrl.syncAuth.tag);
  }

  @override
  void dispose() {
    _cidCtrl.dispose();
    _secCtrl.dispose();
    _tagCtrl.dispose();
    super.dispose();
  }

  String _fmtTs(int ms) {
    if (ms <= 0) return 'todavía no';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final mi = d.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year} $hh:$mi';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final au = ctrl.syncAuth;
        final sm = ctrl.syncMeta;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Sincronización Drive',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (au.isConnected) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.cloud_done_outlined, color: cs.primary),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Conectado a Google Drive',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(sm.dirty ? 'Pendiente' : 'Al día'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Última sincronización: ${_fmtTs(sm.lastSync)}\nArchivo: ${ctrl.syncFileName}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Sincronización automática',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'Sincroniza al abrir la app, al volver a primer plano y 25 s después de editar',
                          ),
                          value: ctrl.state.settings.autoSyncDrive,
                          onChanged: ctrl.setAutoSyncDrive,
                        ),
                        if (ctrl.syncError.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              ctrl.syncError,
                              style: TextStyle(color: cs.onErrorContainer),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: ctrl.syncBusy
                                  ? null
                                  : () async {
                                      final res = await ctrl.syncNow();
                                      if (context.mounted && res != null) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(res.status == 'noop'
                                                ? 'Ya estás al día con Google Drive'
                                                : 'Sincronizado (recibidos: ${res.adopted}${res.uploaded ? ", subido" : ""})'),
                                          ),
                                        );
                                      }
                                    },
                              icon: ctrl.syncBusy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.sync),
                              label: Text(ctrl.syncBusy
                                  ? 'Sincronizando…'
                                  : 'Sincronizar ahora'),
                            ),
                            OutlinedButton(
                              onPressed: ctrl.syncBusy
                                  ? null
                                  : () => ctrl.syncNow(force: true),
                              child: const Text('Forzar revisión'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                  foregroundColor: cs.error),
                              onPressed: ctrl.disconnectGoogleDrive,
                              child: const Text('Desconectar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.perm_media_outlined),
                    title: const Text(
                      'Fotos y adjuntos en Google Drive (opcional)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Sube tus fotos/adjuntos locales a la carpeta Adjuntos en Drive y descarga los de otros equipos',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: ctrl.syncBusy
                          ? null
                          : () async {
                              try {
                                final r = await ctrl.syncMediaWithDrive();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Archivos multimedia: ${r.uploaded} subido(s), ${r.downloaded} descargado(s)',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        e.toString().replaceFirst('Exception: ', ''),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                      child: const Text('Sincronizar'),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: const Text(
                      'Copiar código de configuración',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Compatible 100 % con CD-SYNC: de Cuaderno v1.3.0',
                    ),
                    onTap: () async {
                      final code = ctrl.exportSyncConfigCode();
                      await Clipboard.setData(ClipboardData(text: code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Código CD-SYNC: copiado'),
                          ),
                        );
                      }
                    },
                  ),
                ),
                if (sm.conflicts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: ExpansionTile(
                      title: Text(
                        'Conflictos resueltos (${sm.conflicts.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      children: [
                        ...sm.conflicts.take(10).map((c) => ListTile(
                              dense: true,
                              title: Text((c['label'] ?? '').toString()),
                              subtitle: Text(
                                '${_fmtTs((c['at'] is num) ? (c['at'] as num).toInt() : 0)} · ganó ${c['winner'] == 'remote' ? 'Google Drive' : 'este equipo'}',
                              ),
                            )),
                        TextButton(
                          onPressed: ctrl.clearSyncConflicts,
                          child: const Text('Limpiar lista'),
                        ),
                      ],
                    ),
                  ),
                ],
                if (sm.log.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: ExpansionTile(
                      title: Text(
                        'Historial reciente (${sm.log.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      children: sm.log
                          .take(10)
                          .map((x) => ListTile(
                                dense: true,
                                title: Text((x['msg'] ?? '').toString()),
                                subtitle: Text(_fmtTs(
                                    (x['at'] is num) ? (x['at'] as num).toInt() : 0)),
                              ))
                          .toList(),
                    ),
                  ),
                ],
              ] else ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Conecta tu Google Drive (OAuth 2.0 + PKCE)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Usa el mismo archivo de sincronización de Cuaderno del docente v1.3.0 (sin servidores externos ni Play Services).',
                          style: TextStyle(fontSize: 13),
                        ),
                        if (ctrl.syncError.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              ctrl.syncError,
                              style: TextStyle(color: cs.onErrorContainer),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          controller: _cidCtrl,
                          decoration: const InputDecoration(
                            labelText: 'ID de cliente OAuth',
                            hintText: '1234-abc.apps.googleusercontent.com',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _secCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Secreto de cliente',
                          ),
                        ),
                        if (ctrl.activeProfileId != 'main') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _tagCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Etiqueta del perfil en Drive',
                              hintText: 'ej. laura-gomez',
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: ctrl.syncBusy
                              ? null
                              : () async {
                                  ctrl.updateSyncCredentials(
                                    clientId: _cidCtrl.text,
                                    clientSecret: _secCtrl.text,
                                    tag: _tagCtrl.text,
                                  );
                                  final ok = await ctrl.connectGoogleDrivePkce();
                                  if (context.mounted && ok) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          '¡Conectado a Google Drive y sincronizado!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.login),
                          label: Text(ctrl.syncBusy
                              ? 'Esperando autorización en navegador…'
                              : 'Conectar con Google (PKCE)'),
                        ),
                        if (ctrl.syncBusy) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: ctrl.cancelGoogleDriveConnect,
                            icon: const Icon(Icons.close),
                            label: const Text('Cancelar espera'),
                          ),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _pasteConfigDialog(context),
                          icon: const Icon(Icons.content_paste),
                          label: const Text('Pegar código CD-SYNC: de otro equipo'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _pasteConfigDialog(BuildContext context) async {
    final tc = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pegar código CD-SYNC:'),
        content: TextField(
          controller: tc,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'CD-SYNC:...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              try {
                widget.ctrl.applySyncConfigCode(tc.text);
                _cidCtrl.text = widget.ctrl.syncAuth.clientId;
                _secCtrl.text = widget.ctrl.syncAuth.clientSecret;
                _tagCtrl.text = widget.ctrl.syncAuth.tag;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Configuración aplicada. Pulsa Conectar.'),
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$e')),
                );
              }
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }
}
