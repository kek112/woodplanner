import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import '../../data/type_store.dart';
import '../../platform/file_export.dart';
import '../../services.dart';
import 'import_screen.dart';

class TypesScreen extends StatelessWidget {
  const TypesScreen({super.key});

  void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _copyPrompt(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: PromptGenerator.generate()));
    if (context.mounted) {
      _snack(context, 'Prompt kopiert – füge ihn bei deiner KI ein');
    }
  }

  void _openImport(BuildContext context, String text) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ImportScreen(initialText: text)));
  }

  Future<void> _paste(BuildContext context) async {
    var text = '';
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    } catch (_) {
      text = '';
    }
    if (context.mounted) _openImport(context, text);
  }

  Future<void> _importFile(BuildContext context) async {
    String text;
    try {
      final f = await FilePicker.pickFile(
          type: FileType.custom, allowedExtensions: ['json', 'txt']);
      if (f == null) return;
      text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
    } catch (_) {
      if (context.mounted) _snack(context, 'Datei konnte nicht gelesen werden');
      return;
    }
    if (context.mounted) _openImport(context, text);
  }

  Future<void> _export(BuildContext context, TypeEntry e) async {
    try {
      await exportTextFile('${e.def.id}.woodtype.json', e.def.sourceJson);
    } catch (_) {
      if (context.mounted) _snack(context, 'Export fehlgeschlagen');
    }
  }

  Future<void> _delete(BuildContext context, TypeEntry e) async {
    final store = AppServices.of(context).types;
    final n = await store.projectCount(e.def.id);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('„${e.def.name}“ löschen?'),
        content: Text(n > 0
            ? 'Zu diesem Typ gibt es $n Projekte. Sie werden mitgelöscht.'
            : 'Der Typ wird unwiderruflich gelöscht.'),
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
      await store.delete(e.def.id);
    } catch (_) {
      if (context.mounted) _snack(context, 'Löschen fehlgeschlagen');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppServices.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Projekttypen')),
      body: StreamBuilder<List<TypeEntry>>(
        stream: s.types.watchTypes(),
        builder: (context, snap) {
          final list = snap.data;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Prompt kopieren'),
                    onPressed: () => _copyPrompt(context),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.content_paste),
                    label: const Text('Einfügen'),
                    onPressed: () => _paste(context),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.file_open),
                    label: const Text('Datei importieren'),
                    onPressed: () => _importFile(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (list == null)
                const Center(child: CircularProgressIndicator())
              else
                for (final e in list)
                  Card(
                    child: ListTile(
                      title: Row(children: [
                        Flexible(child: Text(e.def.name, style: t.titleLarge)),
                        const SizedBox(width: 8),
                        Chip(
                            label:
                                Text(e.builtin ? 'Eingebaut' : 'Eigener Typ')),
                      ]),
                      subtitle: Text(e.def.description),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Exportieren',
                          icon: const Icon(Icons.ios_share),
                          onPressed: () => _export(context, e),
                        ),
                        if (!e.builtin)
                          IconButton(
                            tooltip: 'Löschen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context, e),
                          ),
                      ]),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
