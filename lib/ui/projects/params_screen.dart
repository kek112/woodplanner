import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

import '../../services.dart';
import 'mm_input.dart';
import 'params_controller.dart';
import 'result_screen.dart';

class ParamsScreen extends StatefulWidget {
  final int projectId;
  final String projectName;
  const ParamsScreen(
      {super.key, required this.projectId, required this.projectName});

  @override
  State<ParamsScreen> createState() => _ParamsScreenState();
}

class _ParamsScreenState extends State<ParamsScreen> {
  ParamsController? _c;
  Object? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || _error != null) return;
    final c = ParamsController(AppServices.of(context).projects, widget.projectId);
    _c = c;
    c.load().then((_) {
      if (mounted) setState(() {});
    }, onError: (Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    Widget body;
    if (_error != null) {
      final e = _error;
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            e is ProjectLoadError && e.typeMissing
                ? 'Der Projekttyp dieses Projekts fehlt oder ist beschädigt.'
                : 'Projekt nicht gefunden',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else if (c == null || !c.isLoaded) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 900;
        if (wide) {
          return Row(
            children: [
              Expanded(
                  child: _Form(controller: c, showSummary: false)),
              const VerticalDivider(width: 1),
              Expanded(
                child: ListenableBuilder(
                  listenable: c,
                  builder: (_, _) => ResultView(result: c.result),
                ),
              ),
            ],
          );
        }
        return _Form(controller: c, showSummary: true);
      });
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.projectName)),
      body: body,
    );
  }
}

class _Form extends StatelessWidget {
  final ParamsController controller;
  final bool showSummary;
  const _Form({required this.controller, required this.showSummary});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final r = c.result;
        final form = ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final p in c.def.parameters)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _field(context, p),
              ),
            if (c.def.joinTypes.isNotEmpty) _joinTypes(context),
          ],
        );
        if (!showSummary) return form;
        final t = Theme.of(context).textTheme;
        return Column(
          children: [
            Expanded(child: form),
            Material(
              elevation: 3,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                            '${r.parts.length} Bauteile · ${r.warnings.length} Warnungen',
                            style: t.titleMedium),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => ResultScreen(controller: c)),
                        ),
                        child: const Text('Ergebnis'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _field(BuildContext context, ParamDef p) {
    final c = controller;
    final v = c.input.values[p.key];
    switch (p) {
      case LengthParam():
        return NumberField(
          label: p.label,
          suffix: 'mm',
          initialText: c.texts[p.key] ?? '',
          errorText: c.fieldErrors[p.key],
          onChanged: (s) => c.onText(p.key, s),
        );
      case IntParam():
        return NumberField(
          label: p.label,
          initialText: c.texts[p.key] ?? '',
          errorText: c.fieldErrors[p.key],
          onChanged: (s) => c.onText(p.key, s),
        );
      case BoolParam():
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(p.label, style: Theme.of(context).textTheme.bodyLarge),
          value: v is NumValue && v.value == 1,
          onChanged: (b) => c.onNumber(p.key, b ? 1 : 0),
        );
      case ChoiceParam():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final o in p.options)
                  ButtonSegment(value: o, label: Text('$o')),
              ],
              selected: {if (v is NumValue) v.value},
              onSelectionChanged: (s) => c.onNumber(p.key, s.first),
            ),
          ],
        );
      case MaterialParam():
        return _MaterialField(controller: c, param: p);
    }
  }

  Widget _joinTypes(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Verbindungsart', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final j in c.def.joinTypes)
              ButtonSegment(value: j, label: Text(Catalog.joinTypes[j] ?? j)),
          ],
          selected: {c.input.joinType},
          onSelectionChanged: (s) => c.onJoinType(s.first),
        ),
      ],
    );
  }
}

const _customId = '_custom';

class _MaterialField extends StatelessWidget {
  final ParamsController controller;
  final MaterialParam param;
  const _MaterialField({required this.controller, required this.param});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = param;
    final v = c.input.values[p.key];
    final mat = v is MatValue ? v : null;
    final isCustom = mat != null && mat.materialId == null;
    final items = [
      for (final m in Catalog.materials.where((m) => m.kind == p.kind))
        DropdownMenuItem(value: m.id, child: Text(m.name)),
      const DropdownMenuItem(value: _customId, child: Text('Eigene Stärke…')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          initialValue: isCustom ? _customId : mat?.materialId,
          items: items,
          decoration: InputDecoration(
              labelText: p.label, border: const OutlineInputBorder()),
          onChanged: (id) {
            if (id == null) return;
            if (id == _customId) {
              final base = mat?.materialId == null
                  ? mat?.customMm
                  : Catalog.material(mat!.materialId!)?.thicknessMm;
              c.onMaterial(p.key, MatValue(null, base ?? 18, p.kind));
            } else {
              c.onMaterial(p.key, MatValue(id, null, p.kind));
            }
          },
        ),
        if (isCustom) ...[
          const SizedBox(height: 12),
          NumberField(
            label: '${p.label}: Stärke',
            suffix: 'mm',
            initialText: c.texts[p.key] ?? '',
            errorText: c.fieldErrors[p.key],
            onChanged: (s) => c.onText(p.key, s),
          ),
        ],
      ],
    );
  }
}
