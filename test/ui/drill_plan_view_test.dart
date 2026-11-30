import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:woodplanner/ui/projects/drilling/drill_plan_view.dart';
import 'package:woodplanner/ui/projects/drilling/face_painter.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  final def = BuiltinTypes.get('sideboard')!;
  final run = Calculator.calculateRun(def, defaults(def));
  final a = Assembly.layoutFromRun(def, run);

  final dRun = Calculator.calculateRun(def, defaults(def).copyWith(joinType: 'duebel'));
  final dA = Assembly.layoutFromRun(def, dRun);
  int partNo(String name) => run.result.parts.indexWhere((p) => p.name == name) + 1;

  AssemblyResult only(AssemblyResult x, bool Function(Hole h) keep) =>
      AssemblyResult(x.boxes, x.unplaced, x.warnings,
          fasteners: x.fasteners, holes: [for (final h in x.holes) if (keep(h)) h]);

  List<FacePainter> painters(WidgetTester t) => t
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((c) => c.painter)
      .whereType<FacePainter>()
      .toList();

  Future<void> pump(WidgetTester t, AssemblyResult asm) async {
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DrillPlanView(result: run.result, assembly: asm))));
    await t.pumpAndSettle();
  }

  testWidgets('Bohrplan zeigt Lage und Durchmesser', (t) async {
    await pump(t, a);
    expect(find.text('9 mm von unten, 50 mm von hinten'), findsWidgets);
    expect(find.text('1 Seitenwand – 2× (spiegelbildlich)'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('Tür –'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Ø 35'), findsWidgets);
    expect(find.textContaining('22,5 mm von '), findsWidgets);
  });

  testWidgets('Ohne Lage und ohne Bohrungen', (t) async {
    await pump(
        t,
        const AssemblyResult([], [], [],
            unlocated: ['Boden/Deckel an Seitenwand']));
    expect(find.text('Keine Bohrungen.'), findsOneWidget);
    expect(find.text('Ohne Lage: Boden/Deckel an Seitenwand'), findsOneWidget);
  });

  testWidgets('Schmale Stirnfläche: mindestens 60 px, Hinweis nicht maßstäblich', (t) async {
    final boden = partNo('Boden/Deckel');
    await pump(t, only(dA, (h) => h.partNumber == boden && h.instance == 0 && h.face == Face.links));
    final p = painters(t).single;
    expect((p.face, p.wMm, p.hMm), (Face.links, 400.0, 18.0));
    expect(p.rectSize.height, greaterThanOrEqualTo(60));
    expect(p.rectSize.width, lessThan(400));
    expect(find.text('nicht maßstäblich'), findsOneWidget);
    expect(find.text('Blick von links (außen)'), findsOneWidget);
  });

  testWidgets('Maßstäbliche Fläche ohne Hinweis', (t) async {
    await pump(t, only(a, (h) => h.partNumber == 1 && h.instance == 0));
    expect(find.text('nicht maßstäblich'), findsNothing);
  });

  testWidgets('Mehr als 12 Bohrungen: Maße siehe Tabelle', (t) async {
    final rw = partNo('Rückwand');
    await pump(t, only(a, (h) => h.partNumber == rw));
    expect(find.text('Maße siehe Tabelle'), findsOneWidget);
    final ps = painters(t);
    expect(ps, isNotEmpty);
    final p = ps.firstWhere((e) => e.holes.length > 12);
    expect(p.showDims, isFalse);
  });

  test('Fläche rechts: von außen gesehen, Kanten passend', () {
    final p = FacePainter(
        face: Face.rechts,
        wMm: 400,
        hMm: 800,
        holes: const [
          Hole(
              partNumber: 1,
              instance: 1,
              face: Face.rechts,
              diameter: 3,
              depth: null,
              countersink: false,
              visible: true,
              kind: FastenerKind.schraube,
              edgeA: Face.unten,
              distA: 9,
              edgeB: Face.vorne,
              distB: 50,
              joint: 'J')
        ],
        scaleX: .5,
        scaleY: .5,
        line: const Color(0xff000000),
        hole: const Color(0xff000000),
        dim: const Color(0xff000000),
        fill: const Color(0xff000000));
    final e = p.edgeLabels;
    expect(e.left, 'vorne');
    expect(e.right, 'hinten');
    expect(e.top, 'oben');
    expect(e.bottom, 'unten');
    // 50 mm von vorne → nahe am linken Rand; 9 mm von unten → unten.
    final pt = p.pointOf(p.holes.single);
    expect(pt.dx, closeTo(25, 1e-9));
    expect(pt.dy, closeTo((800 - 9) * .5, 1e-9));
  });
}
