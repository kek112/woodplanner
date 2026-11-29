import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

import '../../services.dart';
import 'import_controller.dart';

class ImportScreen extends StatefulWidget {
  final String initialText;
  const ImportScreen({super.key, this.initialText = ''});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  ImportController? _c;
  late final TextEditingController _text =
      TextEditingController(text: widget.initialText);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _c ??= ImportController(AppServices.of(context).types)
      ..setText(widget.initialText);
  }

  @override
  void dispose() {
    _text.dispose();
    _c?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final c = _c!;
    final r = c.report!;
    if (r.needsConfirmation) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Trotzdem speichern?'),
          content: const Text(
              'Das Beispiel der KI stimmt nicht mit der Berechnung überein (oder fehlt). Trotzdem speichern?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Speichern')),
          ],
        ),
      );
      if (ok != true) return;
    }
    bool saved;
    try {
      saved = await c.confirmAndSave();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Speichern fehlgeschlagen')));
      }
      return;
    }
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Typ gespeichert')));
      Navigator.of(context).pop();
    }
  }

  Future<void> _copyFeedback() async {
    await Clipboard.setData(ClipboardData(text: _c!.aiFeedback()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Fehlerbericht kopiert – gib ihn deiner KI')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c!;
    return Scaffold(
      appBar: AppBar(title: const Text('Typ importieren')),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _text,
              minLines: 6,
              maxLines: 12,
              decoration: const InputDecoration(
                hintText: 'Text hier einfügen',
                border: OutlineInputBorder(),
              ),
              onChanged: c.setText,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: c.text.trim().isEmpty ? null : c.validate,
                child: const Text('Prüfen'),
              ),
            ),
            if (c.report != null) ..._report(context, c, c.report!),
          ],
        ),
      ),
    );
  }

  List<Widget> _report(BuildContext context, ImportController c, ValidationReport r) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 16),
      if (r.errors.isNotEmpty) ...[
        Text('Fehler', style: t.titleMedium?.copyWith(color: scheme.error)),
        for (final e in r.errors)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${e.path}: ${e.message}',
                style: TextStyle(color: scheme.error)),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Fehler für KI kopieren'),
            onPressed: _copyFeedback,
          ),
        ),
      ],
      if (r.warnings.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Warnungen', style: t.titleMedium),
        for (final w in r.warnings)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(w)),
      ],
      if (r.exampleMissing) ...[
        const SizedBox(height: 12),
        Text('Das Feld example fehlt.', style: t.bodyLarge),
      ],
      if (r.exampleDiffs.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Abweichungen im Beispiel', style: t.titleMedium),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Teil')),
              DataColumn(label: Text('Erwartet')),
              DataColumn(label: Text('Berechnet')),
            ],
            rows: [
              for (final d in r.exampleDiffs)
                DataRow(cells: [
                  DataCell(Text(d.name)),
                  DataCell(Text(d.expected == null
                      ? '–'
                      : '${d.expected!.count}× ${d.expected!.length}×${d.expected!.width}×${d.expected!.thickness}')),
                  DataCell(Text(d.actual == null
                      ? '–'
                      : '${d.actual!.count}× ${d.actual!.lengthMm}×${d.actual!.widthMm}×${d.actual!.thicknessMm}')),
                ]),
            ],
          ),
        ),
      ],
      if (c.preview != null) ...[
        const SizedBox(height: 16),
        Text('Vorschau (Standardwerte)', style: t.titleMedium),
        for (final p in c.preview!.parts)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                '${p.count}×  ${p.name}  ${p.lengthMm} × ${p.widthMm} × ${p.thicknessMm} mm  ${p.material}',
                style: t.bodyLarge),
          ),
      ],
      if (c.replaceInfo != null) ...[
        const SizedBox(height: 12),
        Text(c.replaceInfo!, style: t.bodyLarge),
      ],
      if (r.canSave) ...[
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('Speichern'),
            onPressed: _save,
          ),
        ),
      ],
    ];
  }
}
