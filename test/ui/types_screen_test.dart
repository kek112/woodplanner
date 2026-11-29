import 'package:material_ui/material_ui.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/app.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';
import 'package:woodplanner/ui/types/types_screen.dart';

void main() {
  testWidgets('Typen-Screen listet eingebaute Typen mit Chip', (tester) async {
    final db = await tester.runAsync(
        () => newDatabaseFactoryMemory().openDatabase('types'));
    final types = TypeStore(db!);
    final projects = ProjectStore(db, types);
    await tester.pumpWidget(AppServices(
        projects: projects,
        types: types,
        child: const WoodplannerApp(home: TypesScreen())));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('Sideboard'), findsOneWidget);
    expect(find.text('Nachtschrank'), findsOneWidget);
    expect(find.text('Werkbank'), findsOneWidget);
    expect(find.text('Eingebaut'), findsNWidgets(3));
    expect(find.text('Prompt kopieren'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => db.close());
  });
}
