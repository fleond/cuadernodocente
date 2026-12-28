import 'package:flutter/material.dart';
import 'screens/attendance_screen.dart';
import 'screens/global_search_screen.dart';
import 'screens/grades_screen.dart';
import 'screens/home_screen.dart';
import 'screens/more_screen.dart';
import 'screens/seating_screen.dart';
import 'screens/sync_screen.dart';
import 'screens/users_screen.dart';
import 'screens/years_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CuadernoFlutterApp());
}

class CuadernoFlutterApp extends StatefulWidget {
  final AppController? controller;

  const CuadernoFlutterApp({super.key, this.controller});

  @override
  State<CuadernoFlutterApp> createState() => _CuadernoFlutterAppState();
}

class _CuadernoFlutterAppState extends State<CuadernoFlutterApp>
    with WidgetsBindingObserver {
  late final AppController _ctrl;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = widget.controller ?? AppController();
    if (widget.controller == null) {
      _ctrl.init();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ctrl.onAppResumed();
    }
  }

  static const _titles = [
    'Inicio',
    'Notas',
    'Asistencia',
    'Plano del aula',
    'Más',
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final s = _ctrl.state.settings;
        final isInk = AppTheme.isMinimalInk(s.themeId);

        return MaterialApp(
          title: 'Cuaderno del docente',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(s.themeId, accentKey: s.accentKey),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(s.textScale.clamp(0.85, 1.25)),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _ctrl.needsProfileGate
              ? ProfileGateScreen(ctrl: _ctrl)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 720;
                    final pages = [
                      HomeScreen(
                        ctrl: _ctrl,
                        onNavigateTab: (i) => setState(() => _tab = i),
                      ),
                      GradesScreen(ctrl: _ctrl),
                      AttendanceScreen(ctrl: _ctrl),
                      SeatingScreen(ctrl: _ctrl),
                      MoreScreen(ctrl: _ctrl),
                    ];

                    final body = wide
                        ? Row(
                            children: [
                              NavigationRail(
                                selectedIndex: _tab,
                                labelType: NavigationRailLabelType.all,
                                onDestinationSelected: (i) =>
                                    setState(() => _tab = i),
                                destinations: const [
                                  NavigationRailDestination(
                                    icon: Icon(Icons.home_outlined),
                                    selectedIcon: Icon(Icons.home),
                                    label: Text('Inicio'),
                                  ),
                                  NavigationRailDestination(
                                    icon: Icon(Icons.grade_outlined),
                                    selectedIcon: Icon(Icons.grade),
                                    label: Text('Notas'),
                                  ),
                                  NavigationRailDestination(
                                    icon: Icon(Icons.fact_check_outlined),
                                    selectedIcon: Icon(Icons.fact_check),
                                    label: Text('Asistencia'),
                                  ),
                                  NavigationRailDestination(
                                    icon: Icon(Icons.event_seat_outlined),
                                    selectedIcon: Icon(Icons.event_seat),
                                    label: Text('Plano'),
                                  ),
                                  NavigationRailDestination(
                                    icon: Icon(Icons.more_horiz),
                                    selectedIcon: Icon(Icons.more_horiz),
                                    label: Text('Más'),
                                  ),
                                ],
                              ),
                              const VerticalDivider(width: 1),
                              Expanded(
                                child: (_tab == 1 || _tab == 2 || _tab == 3)
                                    ? pages[_tab]
                                    : Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 1280,
                                          ),
                                          child: pages[_tab],
                                        ),
                                      ),
                              ),
                            ],
                          )
                        : pages[_tab];

                    return Scaffold(
                      appBar: AppBar(
                        centerTitle: isInk,
                        title: isInk
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF18181B),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _titles[_tab].toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              )
                            : Text(
                                _titles[_tab],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                        actions: [
                          IconButton(
                            tooltip: 'Buscar en todo el año',
                            icon: const Icon(Icons.search),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => GlobalSearchScreen(
                                  ctrl: _ctrl,
                                  onJumpTab: (i) => setState(() => _tab = i),
                                ),
                              ),
                            ),
                          ),
                          if (_ctrl.syncAuth.isConnected)
                            IconButton(
                              tooltip: _ctrl.syncMeta.dirty
                                  ? 'Cambios pendientes en Drive'
                                  : 'Drive al día',
                              icon: Icon(
                                _ctrl.syncBusy
                                    ? Icons.sync
                                    : (_ctrl.syncMeta.dirty
                                        ? Icons.cloud_upload_outlined
                                        : Icons.cloud_done_outlined),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SyncScreen(ctrl: _ctrl),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: ActionChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                _ctrl.state.year,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => YearsScreen(ctrl: _ctrl),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      body: body,
                      bottomNavigationBar: wide
                          ? null
                          : NavigationBar(
                              selectedIndex: _tab,
                              onDestinationSelected: (i) =>
                                  setState(() => _tab = i),
                              destinations: const [
                                NavigationDestination(
                                  icon: Icon(Icons.home_outlined),
                                  selectedIcon: Icon(Icons.home),
                                  label: 'Inicio',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.grade_outlined),
                                  selectedIcon: Icon(Icons.grade),
                                  label: 'Notas',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.fact_check_outlined),
                                  selectedIcon: Icon(Icons.fact_check),
                                  label: 'Asistencia',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.event_seat_outlined),
                                  selectedIcon: Icon(Icons.event_seat),
                                  label: 'Plano',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.more_horiz),
                                  selectedIcon: Icon(Icons.more_horiz),
                                  label: 'Más',
                                ),
                              ],
                            ),
                    );
                  },
                ),
        );
      },
    );
  }
}
