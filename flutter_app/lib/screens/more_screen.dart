import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';
import 'appearance_screen.dart';
import 'backups_screen.dart';
import 'categories_screen.dart';
import 'criteria_screen.dart';
import 'holidays_screen.dart';
import 'journal_screen.dart';
import 'observer_screen.dart';
import 'planner_screen.dart';
import 'recoveries_screen.dart';
import 'reports_screen.dart';
import 'roulette_screen.dart';
import 'rubrics_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'students_screen.dart';
import 'sync_screen.dart';
import 'users_screen.dart';
import 'years_screen.dart';

class MoreScreen extends StatelessWidget {
  final AppController ctrl;

  const MoreScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final themeName = AppTheme.allThemes
        .firstWhere(
          (t) => t.id == ctrl.state.settings.themeId,
          orElse: () => AppTheme.allThemes.first,
        )
        .name;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const Text(
          'Gestión de clase',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Card(
          child: Column(
            children: [
              _item(
                context,
                Icons.schedule_outlined,
                'Horario docente',
                'Clases por día, carga semanal y accesos directos',
                () => ScheduleScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.event_note_outlined,
                'Planeación',
                'Lista, semana, mes, vínculo a notas y PDF',
                () => PlannerScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.menu_book_outlined,
                'Diario de clase',
                '${ctrl.yearData.journal.length} entrada(s) · bitácora diaria de sesiones y PDF',
                () => JournalScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.event_busy_outlined,
                'Festivos y días inhábiles',
                '${ctrl.yearData.holidays.length} día(s) en ${ctrl.state.year} · Colombia, recesos y jornadas',
                () => HolidaysScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.label_important_outline,
                'Criterios y competencias / DBA',
                '${ctrl.state.criteria.length} etiqueta(s) · seguimiento por competencias',
                () => CriteriaScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.picture_as_pdf_outlined,
                'Informes PDF y avisos',
                ctrl.pendingNotices.isEmpty
                    ? 'Informes PDF, plantillas, WhatsApp, SMS y correo'
                    : '${ctrl.pendingNotices.length} aviso(s) pendientes',
                () => ReportsScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.policy_outlined,
                'Observador de convivencia',
                'Anotaciones positivas, llamados, compromisos y PDF',
                () => ObserverScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.people_outline,
                'Estudiantes y cursos',
                'Importar listas, selección múltiple y cursos',
                () => StudentsScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.casino_outlined,
                'Ruleta de participación',
                'Sorteo animado y calificación directa',
                () => RouletteScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.trending_up,
                'Nivelaciones y recuperaciones',
                'Reglas institucionales e historial por periodo',
                () => RecoveriesScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.pie_chart_outline,
                'Categorías y porcentajes',
                'Editar pesos y copiar entre cursos',
                () => CategoriesScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.checklist_rtl,
                'Rúbricas y listas de cotejo',
                '${ctrl.state.rubrics.length} rúbrica(s) · evaluación por criterios y niveles',
                () => RubricsScreen(ctrl: ctrl),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Nube, datos y personalización',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Card(
          child: Column(
            children: [
              _item(
                context,
                ctrl.syncAuth.isConnected
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_sync_outlined,
                'Sincronización Google Drive',
                ctrl.syncAuth.isConnected
                    ? (ctrl.syncMeta.dirty
                        ? 'Conectado · cambios pendientes'
                        : 'Conectado · al día (compatible con v1.3.0)')
                    : 'Conectar con OAuth 2.0 + PKCE o código CD-SYNC:',
                () => SyncScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.calendar_month_outlined,
                'Años lectivos',
                'Año abierto: ${ctrl.state.year} · ${ctrl.yearList.length} año(s)',
                () => YearsScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.manage_accounts_outlined,
                'Usuarios y PIN',
                'En uso: ${ctrl.activeProfile.name} · ${ctrl.profiles.length} perfil(es)',
                () => UsersScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.backup_outlined,
                'Copias de seguridad',
                '${ctrl.snapshots.length} copia(s) local(es) · exportar e importar JSON',
                () => BackupsScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.palette_outlined,
                'Apariencia y estilos',
                'Activo: $themeName · Moderno, Cuaderno Tinta y 8 temas más',
                () => AppearanceScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.tune_outlined,
                'Ajustes',
                'Docente, nota mínima, periodos, prefijo y reglas',
                () => SettingsScreen(ctrl: ctrl),
              ),
              const Divider(height: 1),
              _item(
                context,
                Icons.info_outline,
                'Acerca de y diagnóstico',
                'Versión ${AboutScreen.appVersion} · GPL-3.0 · Resumen de datos',
                () => AboutScreen(ctrl: ctrl),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget Function() builder,
  ) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => builder()),
      ),
    );
  }
}
