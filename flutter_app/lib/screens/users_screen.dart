import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';

class UsersScreen extends StatelessWidget {
  final AppController ctrl;

  const UsersScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Usuarios y PIN',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showProfileDialog(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Usuario'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              const Text(
                'Cada docente tiene sus propios cursos, estudiantes, notas, horario, copias y cuenta de Google Drive completamente separados.',
              ),
              const SizedBox(height: 12),
              ...ctrl.profiles.map((p) {
                final me = p.id == ctrl.activeProfileId;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: me ? cs.primaryContainer : null,
                  child: ListTile(
                    leading: CircleAvatar(child: Text(p.initials)),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (me)
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('En uso'),
                          ),
                      ],
                    ),
                    subtitle: Text(p.hasPin ? 'Protegido con PIN' : 'Sin PIN'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!me)
                          FilledButton.tonal(
                            onPressed: () => _switchTo(context, p),
                            child: const Text('Cambiar'),
                          ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              _showProfileDialog(context, existing: p),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              if (ctrl.profiles.length > 1)
                SwitchListTile(
                  value: ctrl.askProfileOnStart,
                  title: const Text('Preguntar quién usa la app al abrir'),
                  onChanged: ctrl.setAskProfileOnStart,
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _switchTo(BuildContext context, UserProfile p) async {
    if (!p.hasPin) {
      await ctrl.enterProfile(p.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Perfil activo: ${p.name}')),
        );
      }
      return;
    }
    final tc = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('PIN de ${p.name}'),
        content: TextField(
          controller: tc,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 8,
          decoration: const InputDecoration(labelText: 'PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await ctrl.enterProfile(p.id, pin: tc.text);
              if (ctx.mounted) {
                if (ok) {
                  Navigator.pop(ctx);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PIN incorrecto')),
                  );
                }
              }
            },
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showProfileDialog(
    BuildContext context, {
    UserProfile? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final pinCtrl = TextEditingController();
    var removePin = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nuevo usuario' : 'Editar usuario'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nombre del docente',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                decoration: InputDecoration(
                  labelText: 'PIN (4 a 8 dígitos, opcional)',
                  hintText: existing?.hasPin == true
                      ? 'Déjalo vacío para conservar'
                      : 'Sin PIN',
                ),
              ),
              if (existing?.hasPin == true)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: removePin,
                  title: const Text('Quitar PIN'),
                  onChanged: (v) => setState(() => removePin = v ?? false),
                ),
            ],
          ),
          actions: [
            if (existing != null &&
                existing.id != ctrl.activeProfileId &&
                ctrl.profiles.length > 1)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(ctx).colorScheme.error,
                ),
                onPressed: () async {
                  await ctrl.deleteProfile(existing.id);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Eliminar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final pin = pinCtrl.text.trim();
                if (pin.isNotEmpty && !RegExp(r'^\d{4,8}$').hasMatch(pin)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('El PIN debe tener entre 4 y 8 números'),
                    ),
                  );
                  return;
                }
                await ctrl.saveProfile(
                  id: existing?.id,
                  name: nameCtrl.text,
                  pin: pin,
                  removePin: removePin,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileGateScreen extends StatefulWidget {
  final AppController ctrl;

  const ProfileGateScreen({super.key, required this.ctrl});

  @override
  State<ProfileGateScreen> createState() => _ProfileGateScreenState();
}

class _ProfileGateScreenState extends State<ProfileGateScreen> {
  UserProfile? _selected;
  final _pinCtrl = TextEditingController();
  String _error = '';

  @override
  void initState() {
    super.initState();
    if (widget.ctrl.profiles.length == 1) {
      _selected = widget.ctrl.activeProfile;
    }
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPin() async {
    final p = _selected;
    if (p == null) return;
    final ok = await widget.ctrl.enterProfile(p.id, pin: _pinCtrl.text);
    if (!ok) {
      setState(() => _error = 'PIN incorrecto');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Cuaderno del docente',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 16),
                if (_selected != null) ...[
                  Text(
                    'Hola, ${_selected!.name}. Escribe tu PIN para entrar.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 6,
                    ),
                    onSubmitted: (_) => _submitPin(),
                  ),
                  if (_error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _submitPin,
                    child: const Text('Entrar'),
                  ),
                  if (ctrl.profiles.length > 1)
                    TextButton(
                      onPressed: () => setState(() {
                        _selected = null;
                        _pinCtrl.clear();
                        _error = '';
                      }),
                      child: const Text('Elegir otro usuario'),
                    ),
                ] else ...[
                  const Text(
                    '¿Quién va a usar la app?',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  ...ctrl.profiles.map((p) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(child: Text(p.initials)),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle:
                              Text(p.hasPin ? 'Protegido con PIN' : 'Sin PIN'),
                          onTap: () {
                            if (p.hasPin) {
                              setState(() {
                                _selected = p;
                                _error = '';
                              });
                            } else {
                              ctrl.enterProfile(p.id);
                            }
                          },
                        ),
                      )),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
