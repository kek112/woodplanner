import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

import 'drawing/drawing_view.dart';
import 'drilling/drill_plan_view.dart';
import 'params_controller.dart';

/// Ergebnis als eigener Screen (schmale Layouts); aktualisiert sich live.
class ResultScreen extends StatelessWidget {
  final ParamsController controller;
  const ResultScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ergebnis')),
      body: ResultView(controller: controller),
    );
  }
}

/// Tabs Zeichnung, Bohrplan, Bauteile, Werkzeug, Material. Auswahl und aktiver Tab
/// liegen hier, damit Zeichnung und Stückliste synchron bleiben.
class ResultView extends StatefulWidget {
  final ParamsController controller;
  const ResultView({super.key, required this.controller});

  @override
  State<ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends State<ResultView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  /// Auswahl als Nummer und Name, damit sie verfällt, wenn die Nummer nach
  /// einer Eingabe ein anderes Teil meint.
  (int, String)? _selected;

  /// Ausgeblendete Teile (Nummer, Name); nur für diese Ansicht.
  final Set<(int, String)> _hidden = {};

  List<PartLine> get _parts => widget.controller.result.parts;

  (int, String)? _key(int? n) =>
      (n != null && n >= 1 && n <= _parts.length) ? (n, _parts[n - 1].name) : null;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this)..addListener(_onTab);
  }

  void _onTab() {
    // Auf dem Zeichnen-Tab gehört die Wischgeste dem Zoom/Verschieben.
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _select(int? n) => setState(() => _selected = _key(n));

  void _selectFromList(int n) {
    setState(() {
      _selected = _key(n);
      _hidden.remove(_selected);
    });
    _tabs.animateTo(0);
  }

  void _toggleHidden(int n) {
    final k = _key(n);
    if (k == null) return;
    setState(() {
      if (!_hidden.remove(k)) {
        _hidden.add(k);
        if (_selected == k) _selected = null;
      }
    });
  }

  /// Nur Einträge, deren Nummer noch dasselbe Teil meint.
  bool _valid((int, String) k) =>
      k.$1 >= 1 && k.$1 <= _parts.length && _parts[k.$1 - 1].name == k.$2;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final result = widget.controller.result;
        final assembly = widget.controller.assembly;
        if (_selected != null && !_valid(_selected!)) _selected = null;
        final sel = _selected?.$1;
        final hidden = {
          for (final k in _hidden)
            if (_valid(k)) k.$1,
        };
        String? caption;
        if (sel != null) {
          final p = result.parts[sel - 1];
          caption = '$sel ${p.name} · ${p.count}× '
              '${p.lengthMm} × ${p.widthMm} × ${p.thicknessMm} mm';
        }
        return Column(
          children: [
            TabBar(controller: _tabs, tabs: const [
              Tab(text: 'Zeichnung'),
              Tab(text: 'Bohrplan'),
              Tab(text: 'Bauteile'),
              Tab(text: 'Werkzeug'),
              Tab(text: 'Material'),
            ]),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                physics: _tabs.index == 0
                    ? const NeverScrollableScrollPhysics()
                    : null,
                children: [
                  DrawingView(
                    assembly: assembly,
                    selected: sel,
                    onSelect: _select,
                    caption: caption,
                    hidden: hidden,
                    onToggleHidden: _toggleHidden,
                  ),
                  DrillPlanView(result: result, assembly: assembly),
                  _PartsTab(
                    result: result,
                    selected: sel,
                    onSelect: _selectFromList,
                  ),
                  _ToolsTab(result: result),
                  _ConsumablesTab(result: result),
                ],
              ),
            ),
          ],
        );
      },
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
  final int? selected;
  final ValueChanged<int> onSelect;
  const _PartsTab(
      {required this.result, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Messages(result),
        for (var i = 0; i < result.parts.length; i++)
          _partRow(context, i + 1, result.parts[i], t, muted),
      ],
    );
  }

  Widget _partRow(BuildContext context, int n, PartLine p, TextTheme t,
      Color muted) {
    final scheme = Theme.of(context).colorScheme;
    final isSel = n == selected;
    return Material(
      color: isSel ? scheme.secondaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onSelect(n),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(right: 12, top: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: scheme.primary, shape: BoxShape.circle),
                child: Text('$n',
                    style: TextStyle(
                        color: scheme.onPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: t.titleLarge),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '${p.count}×',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(
                            text:
                                '  ${p.lengthMm} × ${p.widthMm} × ${p.thicknessMm} mm'
                                '   ${p.material}'),
                      ]),
                      style: t.bodyLarge,
                    ),
                    if (p.note != null)
                      Text(p.note!,
                          style: t.bodySmall?.copyWith(color: muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
