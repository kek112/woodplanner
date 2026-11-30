import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

import 'face_painter.dart';
import 'grouping.dart';

/// Tab „Bohrplan“: je Teil maßstäbliche Flächenansichten und Tabelle.
class DrillPlanView extends StatelessWidget {
  final CalcResult result;
  final AssemblyResult assembly;
  const DrillPlanView(
      {super.key, required this.result, required this.assembly});

  @override
  Widget build(BuildContext context) {
    final sections = groupHoles(assembly, result);
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (sections.isEmpty) Text('Keine Bohrungen.', style: t.bodyLarge),
        for (final s in sections) _SectionCard(section: s),
        if (assembly.unlocated.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Ohne Lage: ${assembly.unlocated.join(', ')}',
                style: t.bodyMedium),
          ),
      ],
    );
  }
}

const _faceOrder = Face.values;

String _kind(FastenerKind k) => switch (k) {
      FastenerKind.schraube => 'Schraube',
      FastenerKind.duebel => 'Dübel',
      FastenerKind.taschenloch => 'Taschenloch',
      FastenerKind.topfband => 'Topfband',
      FastenerKind.montageplatte => 'Montageplatte',
    };

bool _isMark(Hole h) =>
    h.kind == FastenerKind.taschenloch || h.kind == FastenerKind.montageplatte;

class _SectionCard extends StatelessWidget {
  final DrillSection section;
  const _SectionCard({required this.section});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final box = section.box;
    final faces = [
      for (final f in _faceOrder)
        if (section.faces[f]?.isNotEmpty ?? false) f
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(section.title, style: t.titleMedium),
            if (section.dims.isNotEmpty) Text(section.dims, style: t.bodyMedium),
            for (final f in faces) ...[
              const SizedBox(height: 12),
              Text('Fläche ${f.label}',
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (box != null)
                _FaceView(face: f, box: box, holes: section.faces[f]!),
              const SizedBox(height: 4),
              _HoleTable(holes: section.faces[f]!),
            ],
          ],
        ),
      ),
    );
  }
}

class _FaceView extends StatelessWidget {
  /// Kleinste gezeichnete Seite in px.
  static const minSide = 60.0;
  final Face face;
  final PartBox box;
  final List<Hole> holes;
  const _FaceView({required this.face, required this.box, required this.holes});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (w, h) = faceDims(box, face);
    if (w <= 0 || h <= 0) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final maxW = (c.maxWidth - FacePainter.margin.horizontal)
          .clamp(50.0, 2000.0);
      const maxH = 340.0;
      final scale = [maxW / w, maxH / h, 1.0].reduce((a, b) => a < b ? a : b);
      // Schmale Flächen: kurze Seite mindestens [minSide] px, dann nicht
      // maßstäblich.
      final sx = w * scale < minSide ? minSide / w : scale;
      final sy = h * scale < minSide ? minSide / h : scale;
      final distorted = sx != scale || sy != scale;
      final p = FacePainter(
        face: face,
        wMm: w,
        hMm: h,
        holes: holes,
        scaleX: sx,
        scaleY: sy,
        line: scheme.onSurface,
        hole: scheme.primary,
        dim: scheme.onSurfaceVariant,
        fill: scheme.surfaceContainerHighest.withValues(alpha: .5),
      );
      final t = Theme.of(context).textTheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Blick von ${face.label} (außen)', style: t.bodySmall),
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              label:
                  'Ansicht Fläche ${face.label}, ${fmtMm(w)} × ${fmtMm(h)} mm',
              child: CustomPaint(size: p.total, painter: p),
            ),
          ),
          if (distorted) Text('nicht maßstäblich', style: t.bodySmall),
          if (!p.showDims) Text('Maße siehe Tabelle', style: t.bodySmall),
        ],
      );
    });
  }
}

class _HoleTable extends StatelessWidget {
  final List<Hole> holes;
  const _HoleTable({required this.holes});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 16,
        headingRowHeight: 36,
        dataRowMinHeight: 36,
        dataRowMaxHeight: 52,
        columns: const [
          DataColumn(label: Text('Art')),
          DataColumn(label: Text('Ø')),
          DataColumn(label: Text('Tiefe')),
          DataColumn(label: Text('Senkung')),
          DataColumn(label: Text('Lage')),
          DataColumn(label: Text('Hinweis')),
        ],
        rows: [
          for (final h in holes)
            DataRow(cells: [
              DataCell(Text(_kind(h.kind))),
              DataCell(Text(_isMark(h) ? '–' : 'Ø ${fmtMm(h.diameter)}',
                  style: t.bodyMedium)),
              DataCell(Text(_isMark(h)
                  ? '–'
                  : h.depth == null
                      ? 'durch'
                      : '${h.depth} mm')),
              DataCell(Text(h.countersink ? 'ja' : '–')),
              DataCell(Text('${fmtMm(h.distA)} mm von ${h.edgeA.label}, '
                  '${fmtMm(h.distB)} mm von ${h.edgeB.label}')),
              DataCell(Text([
                if (h.visible) 'sichtbar',
                if (h.note != null) h.note!,
              ].join('; '))),
            ]),
        ],
      ),
    );
  }
}
