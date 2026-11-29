import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/app.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/services.dart';

void main() {
  testWidgets('zeigt die Startseite Projekte', (tester) async {
    final db = await tester
        .runAsync(() => newDatabaseFactoryMemory().openDatabase('w'));
    final types = TypeStore(db!);
    await tester.pumpWidget(AppServices(
        projects: ProjectStore(db, types),
        types: types,
        child: const WoodplannerApp()));
    expect(find.text('Projekte'), findsOneWidget);
  });
}
