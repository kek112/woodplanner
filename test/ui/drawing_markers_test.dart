import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/ui/projects/drawing/drawing_painter.dart';
import 'package:woodplanner/ui/projects/drawing/iso_projection.dart';
import 'package:woodplanner/ui/projects/params_controller.dart';
import 'package:woodplanner/ui/projects/result_screen.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  late Database db;
  late ProjectStore store;

  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('mk');
    store = ProjectStore(db, TypeStore(db));
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await db.close();
  });

  Future<ParamsController> pump(WidgetTester tester) async {
    final id = await tester.runAsync(() => store.create('P', 'sideboard'));
    final c = ParamsController(store, id!);
    await tester.runAsync(c.load);
    addTearDown(c.dispose);
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ResultView(controller: c))));
    await tester.pumpAndSettle();
    return c;
  }

  DrawingGeometry geometry(WidgetTester tester) => (tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<DrawingPainter>()
          .single)
      .geometry;

  testWidgets('Marker für Sideboard-Defaults; Abstand 0: eine je Schraube',
      (tester) async {
    final c = await pump(tester);
    expect(geometry(tester).markers, isNotEmpty);
    final screws = c.assembly.fasteners
        .where((f) => f.kind == FastenerKind.schraube)
        .length;
    expect(screws, greaterThan(0));
    // Alle Fastener sind einem Teil zugeordnet.
    expect(geometry(tester).markers.length, c.assembly.fasteners.length);

    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    final g = geometry(tester);
    expect(
        g.markers.where((m) => m.kind == FastenerKind.schraube).length, screws);
  });

  testWidgets('Chip Verbindungen aus: keine Marker', (tester) async {
    await pump(tester);
    final chip = find.widgetWithText(FilterChip, 'Verbindungen');
    expect(chip, findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(geometry(tester).markers, isEmpty);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(geometry(tester).markers, isNotEmpty);
  });

  testWidgets('Ausgeblendetes Teil: seine Marker entfallen', (tester) async {
    await pump(tester);
    final before = geometry(tester).markers;
    expect(before.any((m) => m.partNumber == 1), isTrue);
    await tester.tap(find.widgetWithText(FilterChip, '1 Seitenwand'));
    await tester.pumpAndSettle();
    final after = geometry(tester).markers;
    expect(after.any((m) => m.partNumber == 1), isFalse);
    expect(after.length, lessThan(before.length));
  });

  test('fastenerOwner: Fläche, Topfband an Tür, Platte am Montageteil', () {
    const side = PartBox(1, 'Seite', 0, 0, 0, 0, 18, 800, 400);
    const door = PartBox(2, 'Tür', 0, 18, 0, 400, 300, 700, 18);
    final boxes = [side, door];
    expect(
        fastenerOwner(boxes, const Fastener(FastenerKind.schraube, 0, 50, 100, 'j')),
        side);
    expect(
        fastenerOwner(boxes,
            const Fastener(FastenerKind.topfband, 40.5, 100, 400, 'Tür')),
        door);
    expect(
        fastenerOwner(boxes,
            const Fastener(FastenerKind.montageplatte, 18, 100, 363, 'Tür')),
        side);
    expect(
        fastenerOwner(boxes, const Fastener(FastenerKind.schraube, 500, 5, 5, 'j')),
        isNull);
  });
}
