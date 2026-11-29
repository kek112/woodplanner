import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/ui/projects/params_controller.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  late Database db;
  late ProjectStore store;
  late int id;
  late ParamsController c;

  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('t');
    store = ProjectStore(db, TypeStore(db));
    id = await store.create('S', 'sideboard');
    c = ParamsController(store, id);
    await c.load();
  });
  tearDown(() async {
    c.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await db.close();
  });

  test('ungültige Eingabe behält letzten Wert', () {
    c.onText('B', 'abc');
    expect(c.fieldErrors['B'], 'Bitte ganze Millimeter eingeben');
    expect(c.input.values['B'], const NumValue(1600));
  });

  test('gültige Eingabe rechnet neu', () {
    c.onText('B', '1200');
    expect(c.fieldErrors['B'], isNull);
    final p = c.result.parts.firstWhere((p) => p.name == 'Boden/Deckel');
    expect(p.lengthMm, 1164);
  });

  test('Verbindungsart Dübel', () {
    c.onJoinType('duebel');
    expect(c.result.consumables.any((l) => l.name == 'Holzdübel 8 × 40'), isTrue);
  });

  test('Speichern ist entprellt', () async {
    c.onText('B', '1200');
    c.onText('B', '1300');
    expect(((await store.load(id)) as ProjectLoaded).input.values['B'], const NumValue(1600));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(((await store.load(id)) as ProjectLoaded).input.values['B'], const NumValue(1300));
  });

  test('Wert außerhalb des Bereichs warnt, blockiert nicht', () async {
    c.onText('B', '99999');
    expect(c.fieldErrors['B'], isNull);
    expect(c.input.values['B'], const NumValue(99999));
    expect(c.result.warnings, contains('Breite liegt außerhalb 200–3000 mm'));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(((await store.load(id)) as ProjectLoaded).input.values['B'], const NumValue(99999));
  });

  test('Dispose sofort nach Änderung speichert den Wert', () async {
    c.onText('B', '1300');
    c.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(((await store.load(id)) as ProjectLoaded).input.values['B'], const NumValue(1300));
    c = ParamsController(store, id);
    await c.load();
  });
}
