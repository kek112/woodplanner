import 'package:material_ui/material_ui.dart';

import '../../data/project_store.dart';
import '../../data/type_store.dart';
import '../../services.dart';
import '../types/types_screen.dart';
import 'params_screen.dart';
import 'type_picker_screen.dart';

String _date(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

class ProjectListScreen extends StatelessWidget {
  const ProjectListScreen({super.key});

  void _snack(BuildContext context, String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  Future<String?> _askName(BuildContext context, String initial,
      {String title = 'Projektname'}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: initial, title: title),
    );
  }

  Future<void> _create(BuildContext context) async {
    final s = AppServices.of(context);
    final nav = Navigator.of(context);
    final typeId = await nav.push<String>(
        MaterialPageRoute(builder: (_) => const TypePickerScreen()));
    if (typeId == null || !context.mounted) return;
    final entry = await s.types.get(typeId);
    if (entry == null || !context.mounted) return;
    final name = await _askName(context, entry.def.name);
    if (name == null || !context.mounted) return;
    final int id;
    try {
      id = await s.projects.create(name, typeId);
    } catch (_) {
      if (context.mounted) _snack(context, 'Speichern fehlgeschlagen');
      return;
    }
    if (!context.mounted) return;
    await nav.push(MaterialPageRoute<void>(
        builder: (_) => ParamsScreen(projectId: id, projectName: name)));
  }

  Future<void> _rename(BuildContext context, StoredProject p) async {
    final store = AppServices.of(context).projects;
    final name = await _askName(context, p.name, title: 'Umbenennen');
    if (name == null) return;
    try {
      await store.rename(p.id, name);
    } catch (_) {
      if (context.mounted) _snack(context, 'Speichern fehlgeschlagen');
    }
  }

  Future<void> _delete(BuildContext context, StoredProject p) async {
    final store = AppServices.of(context).projects;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projekt löschen?'),
        content: Text('„${p.name}“ wird unwiderruflich gelöscht.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await store.delete(p.id);
    } catch (_) {
      if (context.mounted) _snack(context, 'Löschen fehlgeschlagen');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppServices.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Projekte'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.category_outlined),
            label: const Text('Projekttypen'),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TypesScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Neues Projekt'),
      ),
      body: StreamBuilder<List<TypeEntry>>(
        stream: s.types.watchTypes(),
        builder: (context, typeSnap) {
          final typesLoaded = typeSnap.hasData;
          final names = {
            for (final e in typeSnap.data ?? const <TypeEntry>[])
              e.def.id: e.def.name,
          };
          return StreamBuilder<List<StoredProject>>(
            stream: s.projects.watchProjects(),
            builder: (context, snap) {
              final list = snap.data;
              if (list == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (list.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Noch keine Projekte.\nTippe auf „Neues Projekt“.',
                        textAlign: TextAlign.center,
                        style: t.titleMedium),
                  ),
                );
              }
              return ListView(
                padding: const EdgeInsets.only(bottom: 96, top: 8),
                children: [
                  for (final p in list)
                    ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      title: Text(p.name, style: t.titleLarge),
                      subtitle: Text(
                          '${typesLoaded ? names[p.typeId] ?? 'Typ fehlt' : '…'} · ${_date(p.updatedAt)}'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => ParamsScreen(
                                projectId: p.id, projectName: p.name)),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) => v == 'rename'
                            ? _rename(context, p)
                            : _delete(context, p),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'rename', child: Text('Umbenennen')),
                          PopupMenuItem(
                              value: 'delete', child: Text('Löschen')),
                        ],
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  final String initial;
  final String title;
  const _NameDialog({required this.initial, required this.title});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final n = _c.text.trim();
    if (n.isNotEmpty) Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen')),
        FilledButton(onPressed: _submit, child: const Text('OK')),
      ],
    );
  }
}
