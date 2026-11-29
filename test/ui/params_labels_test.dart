import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';
import 'package:woodplanner/ui/projects/params_controller.dart';
import 'package:woodplanner/ui/projects/params_screen.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

void main() {
  testWidgets('Choice mit labels zeigt links/rechts', (tester) async {
    final db = await tester
        .runAsync(() => newDatabaseFactoryMemory().openDatabase('lbl'));
    final types = TypeStore(db!);
    final store = ProjectStore(db, types);
    final id = await tester.runAsync(() => store.create('P', 'sideboard'));
    await tester.pumpWidget(AppServices(
        projects: store,
        types: types,
        child: MaterialApp(
            home: ParamsScreen(projectId: id!, projectName: 'P'))));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('Türanschlag (bei 1 Tür)'), findsOneWidget);
    expect(find.text('links'), findsOneWidget);
    expect(find.text('rechts'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => db.close());
  });

  test('onText T=300: Löcher der linken Seitenwand bei 50/150/250 von hinten',
      () async {
    final db = await newDatabaseFactoryMemory().openDatabase('lbl2');
    final store = ProjectStore(db, TypeStore(db));
    final id = await store.create('P', 'sideboard');
    final c = ParamsController(store, id);
    await c.load();
    c.onText('T', '300');
    final hs = c.assembly.holes
        .where((h) =>
            h.partNumber == 1 &&
            h.instance == 0 &&
            h.face == Face.links &&
            h.edgeB == Face.hinten)
        .map((h) => h.distB)
        .toSet()
        .toList()
      ..sort();
    expect(hs, [50, 150, 250]);
    c.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await db.close();
  });
}
