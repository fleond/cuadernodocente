import 'package:flutter/material.dart';
import 'screens/attendance_screen.dart';
import 'screens/grades_screen.dart';
import 'screens/home_screen.dart';
import 'screens/more_screen.dart';
import 'screens/seating_screen.dart';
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

class _CuadernoFlutterAppState extends State<CuadernoFlutterApp> {
  late final AppController _ctrl;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = widget.controller ?? AppController();
    if (widget.controller == null) {
      _ctrl.init();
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
        return MaterialApp(
          title: 'Cuaderno del docente (Flutter)',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(_ctrl.state.settings.themeId),
          home: LayoutBuilder(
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
                          onDestinationSelected: (i) => setState(() => _tab = i),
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
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 920),
                              child: pages[_tab],
                            ),
                          ),
                        ),
                      ],
                    )
                  : pages[_tab];

              return Scaffold(
                appBar: AppBar(
                  title: Text(
                    _titles[_tab],
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  actions: [
                    if (_ctrl.currentCourse != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Chip(
                          label: Text(
                            '${_ctrl.currentCourse!.name} · ${_ctrl.state.year}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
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
                        onDestinationSelected: (i) => setState(() => _tab = i),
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
