import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner/ui/types/import_controller.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

String _custom(String id, {int version = 1}) {
  var s = BuiltinTypes.get('sideboard')!.sourceJson;
  s = s.replaceFirst('"id": "sideboard"', '"id": "$id"');
  s = s.replaceFirst('"version": 1', '"version": $version');
  return s;
}

void main() {
  late Database db;
  late TypeStore store;
  late ImportController c;

  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('imp');
    store = TypeStore(db);
    c = ImportController(store);
  });
  tearDown(() => db.close());

  test('Prosa + Codeblock einer gültigen Definition ist speicherbar', () async {
    c.setText('Hier ist deine Definition:\n```json\n${_custom('mein-schrank')}\n```\nViel Spaß!');
    await c.validate();
    expect(c.report!.canSave, isTrue);
    expect(c.preview, isNotNull);
    expect(c.replaceInfo, isNull);
  });

  test('ID eines eingebauten Typs wird abgelehnt', () async {
    c.setText(_custom('sideboard'));
    await c.validate();
    expect(c.report!.canSave, isFalse);
    expect(c.report!.errors.map((e) => e.message).join(' '),
        contains('eingebauten Typ'));
    expect(c.preview, isNull);
  });

  test('Falsches Beispiel braucht Bestätigung, dann Speichern', () async {
    final wrong = _custom('mein-schrank').replaceFirst('"count": 2', '"count": 7');
    c.setText(wrong);
    await c.validate();
    expect(c.report!.canSave, isTrue);
    expect(c.report!.needsConfirmation, isTrue);
    expect(await c.confirmAndSave(), isTrue);
    expect(c.saved, isTrue);
    expect(await store.get('mein-schrank'), isNotNull);
  });

  test('Vorhandener eigener Typ: replaceInfo', () async {
    c.setText(_custom('mein-schrank'));
    await c.validate();
    await c.confirmAndSave();
    final c2 = ImportController(store);
    c2.setText(_custom('mein-schrank', version: 2));
    await c2.validate();
    expect(c2.replaceInfo, 'Ersetzt Version 1 durch Version 2');
  });

  test('aiFeedback beginnt mit Standardsatz', () async {
    c.setText('kein json hier');
    await c.validate();
    expect(c.aiFeedback(), startsWith('Die App hat beim Prüfen'));
    expect(await c.confirmAndSave(), isFalse);
  });

  test('Gleiche oder ältere Version: replaceInfo warnt', () async {
    c.setText(_custom('mein-schrank', version: 3));
    await c.validate();
    await c.confirmAndSave();
    final c2 = ImportController(store);
    c2.setText(_custom('mein-schrank', version: 2));
    await c2.validate();
    expect(c2.replaceInfo, 'Ersetzt Version 3 durch Version 2 (nicht neuer!)');
    c2.setText(_custom('mein-schrank', version: 3));
    await c2.validate();
    expect(c2.replaceInfo, 'Ersetzt Version 3 durch Version 3 (nicht neuer!)');
  });

  test('validate verwirft Ergebnis, wenn der Text inzwischen geändert wurde',
      () async {
    c.setText(_custom('mein-schrank'));
    final pending = c.validate();
    c.setText('neuer Text');
    await pending;
    expect(c.text, 'neuer Text');
    expect(c.report, isNull);
    expect(c.preview, isNull);
  });
}
