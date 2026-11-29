import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

import 'params_controller.dart';

/// Ergebnis als eigener Screen (schmale Layouts); aktualisiert sich live.
class ResultScreen extends StatelessWidget {
  final ParamsController controller;
  const ResultScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ergebnis')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (_, _) => ResultView(result: controller.result),
      ),
    );
  }
}

class ResultView extends StatelessWidget {
  final CalcResult result;
  const ResultView({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(tabs: [
            Tab(text: 'Bauteile'),
            Tab(text: 'Werkzeug'),
            Tab(text: 'Material'),
          ]),
          Expanded(
            child: TabBarView(children: [
              _PartsTab(result: result),
              _ToolsTab(result: result),
              _ConsumablesTab(result: result),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  final CalcResult result;
  const _Messages(this.result);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodyLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final w in result.warnings)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: scheme.error),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(w, style: style?.copyWith(color: scheme.error))),
              ],
            ),
          ),
        for (final n in result.notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: scheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(child: Text(n, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}

class _PartsTab extends StatelessWidget {
  final CalcResult result;
  const _PartsTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Messages(result),
        for (final p in result.parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: t.titleLarge),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '${p.count}×',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    TextSpan(
                        text:
                            '  ${p.lengthMm} × ${p.widthMm} × ${p.thicknessMm} mm'
                            '   ${p.material}'),
                  ]),
                  style: t.bodyLarge,
                ),
                if (p.note != null)
                  Text(p.note!, style: t.bodySmall?.copyWith(color: muted)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ToolsTab extends StatelessWidget {
  final CalcResult result;
  const _ToolsTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final tool in result.tools)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    tool.inCatalog
                        ? tool.name
                        : '${tool.name} (nicht im Katalog)',
                    style: t.bodyLarge),
                if (tool.note != null)
                  Text(tool.note!, style: t.bodySmall?.copyWith(color: muted)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ConsumablesTab extends StatelessWidget {
  final CalcResult result;
  const _ConsumablesTab({required this.result});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final c in result.consumables)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${c.count} ${c.unit}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                TextSpan(text: '   ${c.name}'),
              ]),
              style: t.bodyLarge,
            ),
          ),
      ],
    );
  }
}
