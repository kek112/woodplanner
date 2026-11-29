import 'package:material_ui/material_ui.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/app.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';

void main() {
  testWidgets('Projekt mit fehlendem Typ: „Typ fehlt“, Hinweis, löschbar',
      (tester) async {
    final db = await tester.runAsync(
        () => newDatabaseFactoryMemory().openDatabase('missing-type'));
    final types = TypeStore(db!);
    final projects = ProjectStore(db, types);
    await tester.runAsync(() => projectsStore.add(db, {
          'name': 'Altes Regal',
          'typeId': 'gibt-es-nicht',
          'inputJson': '{}',
          'createdAt': 0,
          'updatedAt': 0,
        }));
    await tester.pumpWidget(AppServices(
        projects: projects, types: types, child: const WoodplannerApp()));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Altes Regal'), findsOneWidget);
    expect(find.textContaining('Typ fehlt'), findsOneWidget);
    expect(find.textContaining('gibt-es-nicht'), findsNothing);

    await tester.tap(find.text('Altes Regal'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(
        find.text('Der Projekttyp dieses Projekts fehlt oder ist beschädigt.'),
        findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Show menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Altes Regal'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => db.close());
  });
}
