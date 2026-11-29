import 'package:material_ui/material_ui.dart' show Size, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/app.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';
import 'package:woodplanner/ui/types/import_screen.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

class _FailingTypeStore extends TypeStore {
  _FailingTypeStore(super.db);
  @override
  Future<void> save(ValidationReport report) async =>
      throw StateError('Platte voll');
}

void main() {
  testWidgets('Fehler beim Speichern eines Typs: SnackBar statt Absturz',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await tester.runAsync(
        () => newDatabaseFactoryMemory().openDatabase('fail'));
    final types = _FailingTypeStore(db!);
    final projects = ProjectStore(db, types);
    final json = BuiltinTypes.get('sideboard')!
        .sourceJson
        .replaceFirst('"id": "sideboard"', '"id": "mein-schrank"');
    await tester.pumpWidget(AppServices(
        projects: projects,
        types: types,
        child: WoodplannerApp(home: ImportScreen(initialText: json))));
    await tester.tap(find.text('Prüfen'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Vorschau (Standardwerte)'), findsOneWidget);
    await tester.ensureVisible(find.text('Speichern'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Speichern fehlgeschlagen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => db.close());
  });
}
