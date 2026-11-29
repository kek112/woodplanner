import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'drawing_painter.dart';
import 'iso_projection.dart';

/// Explosionszeichnung mit Zoom, Auswahl per Tippen und Regler „Abstand“.
/// [selected] ist die Teilnummer (Stücklisten-Zeile + 1) oder null.
class DrawingView extends StatefulWidget {
  final AssemblyResult assembly;
  final int? selected;
  final ValueChanged<int?> onSelect;

  /// Zeile unter der Zeichnung (Name und Maße des gewählten Teils).
  final String? caption;

  /// Ausgeblendete Teilnummern.
  final Set<int> hidden;

  /// Schalter je Teil über der Zeichnung; ohne Rückruf keine Schalter.
  final ValueChanged<int>? onToggleHidden;

  const DrawingView({
    super.key,
    required this.assembly,
    required this.selected,
    required this.onSelect,
    this.caption,
    this.hidden = const {},
    this.onToggleHidden,
  });

  @override
  State<DrawingView> createState() => _DrawingViewState();
}

class _DrawingViewState extends State<DrawingView>
    with AutomaticKeepAliveClientMixin {
  double _factor = 0.4;
  bool _showJoints = true;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final a = widget.assembly;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (a.boxes.isEmpty) {
      final String msg;
      if (a.warnings.contains(Assembly.tooManyBoxesWarning)) {
        msg = Assembly.tooManyBoxesWarning;
      } else if (a.unplaced.isEmpty) {
        msg = 'Keine Bauteile.';
      } else {
        msg = 'Für diesen Projekttyp sind keine Positionen hinterlegt.';
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(msg, style: t.bodyLarge, textAlign: TextAlign.center),
        ),
      );
    }
    final exploded = explode(a.boxes, _factor);
    final toggle = widget.onToggleHidden;
    final chips = <int, String>{};
    for (final b in a.boxes) {
      chips.putIfAbsent(b.partNumber, () => b.name);
    }
    final chipNumbers = chips.keys.toList()..sort();
    return Column(
      children: [
        if (toggle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final n in chipNumbers)
                  FilterChip(
                    label: Text('$n ${chips[n]}'),
                    selected: !widget.hidden.contains(n),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => toggle(n),
                  ),
                if (a.fasteners.isNotEmpty)
                  FilterChip(
                    label: const Text('Verbindungen'),
                    selected: _showJoints,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (v) => setState(() => _showJoints = v),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ClipRect(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 5,
              child: LayoutBuilder(builder: (context, box) {
                final size = Size(box.maxWidth, box.maxHeight);
                final geo = DrawingGeometry.build(exploded, size,
                    hidden: widget.hidden,
                    base: a.boxes,
                    fasteners: _showJoints ? a.fasteners : const []);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => widget.onSelect(geo.hit(d.localPosition)),
                  child: CustomPaint(
                    size: size,
                    painter: DrawingPainter(geo, scheme, widget.selected),
                  ),
                );
              }),
            ),
          ),
        ),
        if (widget.caption != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(widget.caption!,
                style: t.titleMedium, textAlign: TextAlign.center),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text('Abstand', style: t.bodyLarge),
              Expanded(
                child: Slider(
                  value: _factor,
                  min: 0,
                  max: 1,
                  onChanged: (v) => setState(() => _factor = v),
                ),
              ),
            ],
          ),
        ),
        if (a.unplaced.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Nicht in der Zeichnung: ${a.unplaced.join(', ')}',
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}
