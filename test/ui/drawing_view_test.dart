import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/ui/projects/drawing/drawing_painter.dart';
import 'package:woodplanner/ui/projects/drawing/drawing_view.dart';
import 'package:woodplanner/ui/projects/drawing/iso_projection.dart';
import 'package:woodplanner/ui/projects/params_controller.dart';
import 'package:woodplanner/ui/projects/result_screen.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  late Database db;
  late ProjectStore store;
  late TypeStore types;

  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('draw');
    types = TypeStore(db);
    store = ProjectStore(db, types);
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await db.close();
  });

  Future<ParamsController> load(WidgetTester tester, String typeId) async {
    final id = await tester.runAsync(() => store.create('P', typeId));
    final c = ParamsController(store, id!);
    await tester.runAsync(c.load);
    addTearDown(() {
      c.dispose();
    });
    return c;
  }

  Future<void> pumpResult(WidgetTester tester, ParamsController c) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ResultView(controller: c))));
    await tester.pumpAndSettle();
  }

  testWidgets('Tabs, Auswahl über Stückliste, Beschriftung', (tester) async {
    final c = await load(tester, 'sideboard');
    await pumpResult(tester, c);
    expect(find.text('Zeichnung'), findsOneWidget);
    expect(find.text('Bauteile'), findsOneWidget);
    expect(find.text('Abstand'), findsOneWidget);
    expect(find.textContaining('Seitenwand ·'), findsNothing);

    await tester.tap(find.text('Bauteile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seitenwand'));
    await tester.pumpAndSettle();
    expect(find.text('Abstand'), findsOneWidget); // Zeichnung aktiv
    expect(find.text('1 Seitenwand · 2× 800 × 400 × 18 mm'), findsOneWidget);
  });

  DrawingGeometry geometry(WidgetTester tester) => (tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<DrawingPainter>()
          .single)
      .geometry;

  /// Mitte der Vorderfläche der ersten Tür, in globalen Koordinaten.
  Offset doorPoint(WidgetTester tester) {
    final geo = geometry(tester);
    final d = geo.ordered.firstWhere((b) => b.name == 'Tür');
    final local = geo.fit.apply(isoProject(
        d.x + d.dx / 2, d.y + d.dy * 0.25, (d.z + d.dz).toDouble()));
    final painter = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DrawingPainter);
    return tester.getTopLeft(painter) + local;
  }

  testWidgets('Antippen der Zeichnung wählt Teil, Tippen ins Leere hebt auf',
      (tester) async {
    final c = await load(tester, 'sideboard');
    await pumpResult(tester, c);
    await tester.tapAt(doorPoint(tester));
    await tester.pump();
    expect(find.text('5 Tür · 2× 796 × 796 × 18 mm'), findsOneWidget);
    final painter = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DrawingPainter);
    await tester.tapAt(tester.getTopLeft(painter) + const Offset(3, 3));
    await tester.pump();
    expect(find.textContaining('mm'), findsNothing);
  });

  testWidgets('Teile ausblenden: Chip aus → nicht gezeichnet, Lage bleibt',
      (tester) async {
    final c = await load(tester, 'sideboard');
    await pumpResult(tester, c);
    final chip = find.widgetWithText(FilterChip, '5 Tür');
    expect(chip, findsOneWidget);
    expect(find.widgetWithText(FilterChip, '1 Seitenwand'), findsOneWidget);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    final p = doorPoint(tester);
    final before = geometry(tester);
    final local = p - tester.getTopLeft(find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DrawingPainter));
    expect(before.hit(local), 5);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(chip).selected, isFalse);
    final after = geometry(tester);
    expect(after.ordered.where((b) => b.partNumber == 5), isEmpty);
    expect(after.hit(local), isNot(5));
    expect(after.fit.scale, before.fit.scale);
    expect(after.fit.origin, before.fit.origin);
    await tester.tapAt(p);
    await tester.pump();
    expect(find.textContaining('5 Tür ·'), findsNothing);

    // Auswahl über die Stückliste blendet wieder ein.
    await tester.tap(find.text('Bauteile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tür'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    expect(geometry(tester).ordered.where((b) => b.partNumber == 5), hasLength(2));
    expect(find.text('5 Tür · 2× 796 × 796 × 18 mm'), findsOneWidget);
  });

  testWidgets('Auswahl verfällt, wenn die Nummer ein anderes Teil meint',
      (tester) async {
    final c = await load(tester, 'sideboard');
    await pumpResult(tester, c);
    await tester.tap(find.text('Bauteile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rückwand'));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 Rückwand ·'), findsOneWidget);
    c.onText('n', '0'); // Fachboden entfällt, 4 wäre jetzt die Tür
    await tester.pumpAndSettle();
    expect(find.textContaining(' · '), findsNothing);
    c.onText('n', '1');
    await tester.pumpAndSettle();
    expect(find.textContaining(' · '), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('Keine Bauteile', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DrawingView(
          assembly: const AssemblyResult([], [], []),
          selected: null,
          onSelect: (_) {},
        ),
      ),
    ));
    expect(find.text('Keine Bauteile.'), findsOneWidget);
    expect(find.textContaining('Positionen'), findsNothing);
  });

  testWidgets('Zu viele Teile: Hinweis statt Zeichnung', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DrawingView(
          assembly: const AssemblyResult(
              [], [], [Assembly.tooManyBoxesWarning]),
          selected: null,
          onSelect: (_) {},
        ),
      ),
    ));
    expect(find.text('Zu viele Teile für die Zeichnung (über 500).'),
        findsOneWidget);
  });

  test('Hit-Test trifft den vordersten Quader', () {
    final back = PartBox(1, 'hinten', 0, 0, 0, 0, 100, 100, 10);
    final front = PartBox(2, 'vorne', 0, 0, 0, 200, 100, 100, 10);
    final geo = DrawingGeometry.build([back, front], const Size(400, 400));
    // Mitte der Vorderfläche des vorderen Quaders.
    final p = geo.fit.apply(isoProject(50, 50, 210));
    expect(geo.hit(p), 2);
    expect(geo.hit(const Offset(1, 1)), isNull);
  });

  testWidgets('Layout aktualisiert sich bei neuer Eingabe', (tester) async {
    final c = await load(tester, 'sideboard');
    c.onText('B', '1200');
    final box = c.assembly.boxes.firstWhere((b) => b.partNumber == 2);
    expect(box.dx, 1164);
  });

  testWidgets('Definition ohne pos: Hinweistext', (tester) async {
    var json = BuiltinTypes.get('sideboard')!
        .sourceJson
        .replaceFirst('"id": "sideboard"', '"id": "ohne-pos"');
    json = json.replaceAll(RegExp(r'"pos": \{[^}]*\},\s*'), '');
    final report = Validator.validate(json);
    expect(report.canSave, isTrue, reason: report.errors.join('\n'));
    await tester.runAsync(() => types.save(report));
    final c = await load(tester, 'ohne-pos');
    expect(c.assembly.boxes, isEmpty);
    await pumpResult(tester, c);
    expect(find.text('Für diesen Projekttyp sind keine Positionen hinterlegt.'),
        findsOneWidget);
  });

  testWidgets('Nicht platzierte Teile werden genannt', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DrawingView(
          assembly: AssemblyResult(
              [PartBox(1, 'A', 0, 0, 0, 0, 100, 100, 100)], ['B', 'C'], []),
          selected: null,
          onSelect: (_) {},
        ),
      ),
    ));
    expect(find.text('Nicht in der Zeichnung: B, C'), findsOneWidget);
  });

  testWidgets('Sehr breites Sideboard: kein Overflow', (tester) async {
    final c = await load(tester, 'sideboard');
    c.onText('B', '3000');
    c.onText('H', '200');
    await pumpResult(tester, c);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
  });
}
