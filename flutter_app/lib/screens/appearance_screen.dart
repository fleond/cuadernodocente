import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class AppearanceScreen extends StatelessWidget {
  final AppController ctrl;

  const AppearanceScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final s = ctrl.state.settings;
        final supportsAccent =
            s.themeId == 'moderno' || s.themeId == 'claro' || s.themeId == 'oscuro';

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Apariencia y estilos',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const Text(
                'Estilos destacados',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...AppTheme.allThemes.take(2).map((t) => _themeCard(context, t, s.themeId == t.id)),
              if (supportsAccent) ...[
                const SizedBox(height: 14),
                const Text(
                  'Color de acento',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppTheme.accents.entries.map((e) {
                    final active = s.accentKey == e.key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => ctrl.setAccent(e.key),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: e.value.color,
                              shape: BoxShape.circle,
                              border: active
                                  ? Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      width: 3,
                                    )
                                  : null,
                            ),
                            child: active
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 20)
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(e.value.name, style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Tamaño de letra',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Slider(
                value: s.textScale.clamp(0.85, 1.25),
                min: 0.85,
                max: 1.25,
                divisions: 8,
                label: '${(s.textScale * 100).round()} %',
                onChanged: ctrl.setTextScale,
              ),
              const SizedBox(height: 12),
              const Text(
                'Todos los temas clásicos y especiales',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...AppTheme.allThemes
                  .skip(2)
                  .map((t) => _themeCard(context, t, s.themeId == t.id)),
            ],
          ),
        );
      },
    );
  }

  Widget _themeCard(BuildContext context, AppThemeMeta t, bool selected) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 2.2 : 1,
        ),
      ),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: t.previewBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.previewAccent, width: 2),
          ),
          child: Center(
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: t.previewAccent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        title: Text(
          t.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(t.subtitle),
        trailing: selected
            ? Icon(Icons.check_circle, color: cs.primary)
            : const Icon(Icons.circle_outlined),
        onTap: () => ctrl.setTheme(t.id),
      ),
    );
  }
}
