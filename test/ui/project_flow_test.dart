import 'package:material_ui/material_ui.dart' show Icons, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/app.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';

void main() {
  testWidgets('Neues Projekt: Typ, Name, Maße, Ergebnis', (tester) async {
    final db = await tester.runAsync(
        () => newDatabaseFactoryMemory().openDatabase('flow'));
    final types = TypeStore(db!);
    final projects = ProjectStore(db, types);
    await tester.pumpWidget(AppServices(
        projects: projects, types: types, child: const WoodplannerApp()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('Projekte'), findsOneWidget);

    await tester.tap(find.text('Neues Projekt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sideboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('Breite'), findsWidgets);

    await tester.tap(find.text('Ergebnis'));
    await tester.pumpAndSettle();
    expect(find.text('Zeichnung'), findsOneWidget);
    await tester.tap(find.text('Bauteile'));
    await tester.pumpAndSettle();
    expect(find.text('Seitenwand'), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => db.close());
  });
}
