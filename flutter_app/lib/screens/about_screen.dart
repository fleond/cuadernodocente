import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_controller.dart';
import 'backups_screen.dart';
import 'sync_screen.dart';

class AboutScreen extends StatelessWidget {
  final AppController ctrl;

  const AboutScreen({super.key, required this.ctrl});

  static const appVersion = '2.0.0';
  static const repoUrl = 'https://github.com/fleond/cuadernodocente';
  static const privacyUrl =
      'https://github.com/fleond/cuadernodocente/blob/main/PRIVACIDAD.md';

  String _platformName() {
    if (Platform.isAndroid) return 'Android';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isLinux) return 'Linux';
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isIOS) return 'iOS';
    return 'Escritorio';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final y = ctrl.yearData;
    final approxKb = (ctrl.exportBackupJson().length / 1024).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Acerca de y diagnóstico',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Card(
            color: cs.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    child: const Icon(Icons.menu_book_rounded, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cuaderno del docente',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Versión $appVersion (Flutter · ${_platformName()})',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          'Software libre GPL-3.0 · 100 % sin conexión',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ],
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
                    'Resumen de datos locales',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  _row('Perfil activo', ctrl.activeProfile.name),
                  _row('Año lectivo abierto',
                      '${ctrl.state.year} (${ctrl.yearList.length} año/s)'),
                  _row('Cursos y estudiantes',
                      '${y.courses.length} curso(s) · ${y.students.length} estudiante(s)'),
                  _row('Actividades y notas',
                      '${y.activities.length} actividad(es) · ${y.grades.length} nota(s)'),
                  _row('Observador y planeación',
                      '${y.obs.length} anotación(es) · ${y.plan.length} entrada(s)'),
                  _row('Tamaño aproximado', '$approxKb KB'),
                  _row('Copias locales guardadas', '${ctrl.snapshots.length}'),
                  _row(
                    'Google Drive',
                    ctrl.syncAuth.isConnected
                        ? (ctrl.syncMeta.dirty
                            ? 'Conectado (cambios pendientes)'
                            : 'Conectado y al día')
                        : 'Sin conectar',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.backup_outlined, color: cs.primary),
                  title: const Text('Ir a copias de seguridad',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Exportar o importar archivos .json compatibles con v1.3.0'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => BackupsScreen(ctrl: ctrl)),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.cloud_sync_outlined, color: cs.primary),
                  title: const Text('Estado de sincronización Drive',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'OAuth 2.0 + PKCE sin servicios propietarios'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => SyncScreen(ctrl: ctrl)),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.code_outlined, color: cs.primary),
                  title: const Text('Código fuente en GitHub',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(repoUrl),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => launchUrl(
                    Uri.parse(repoUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.privacy_tip_outlined, color: cs.primary),
                  title: const Text('Política de privacidad',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Sin rastreadores ni servidores propios; tus datos son tuyos'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => launchUrl(
                    Uri.parse(privacyUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
