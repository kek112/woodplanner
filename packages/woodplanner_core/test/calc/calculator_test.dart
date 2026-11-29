import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'test_defs.dart';

const _b =
    '{"key":"B","label":"Breite","type":"length","default":1600,"min":200,"max":3000}';
const _s =
    '{"key":"s","label":"Material","type":"material","kind":"platte","default":"multiplex-18"}';
const _x = '{"key":"x","label":"X","type":"int","default":2,"min":0,"max":9}';
const _q =
    '{"key":"q","label":"Kantholz","type":"material","kind":"kantholz","default":"kantholz-70"}';
const _brett =
    '{"name":"Brett","count":"2","length":"B","width":"300","thickness":"s","material":"s"}';

String plattenJoint({String count = '4', String length = '400'}) =>
    '{"name":"J","count":"$count","length":"$length","join":"chosen","stock":"platte","thickness":"s"}';

ProjectTypeDef plattenDef({String? joints, String parts = _brett, String extra = ''}) =>
    testDef(
        params: '$_b,$_s,$_x',
        parts: parts,
        joints: joints ?? plattenJoint(),
        consumables: extra);

CalcResult calc(ProjectTypeDef def,
    [String join = 'schrauben', Map<String, ParamValue> v = const {}]) {
  final d = defaults(def);
  return Calculator.calculate(
      def, d.copyWith(joinType: join, values: {...d.values, ...v}));
}

void main() {
  test('schraubenOnPlatte', () {
    final r = calc(plattenDef());
    expect(r.consumables,
        [const ConsumableLine('Spanplattenschraube 4 × 40', 12, 'Stk')]);
    final names = r.tools.map((t) => t.name).toList();
    expect(names.take(5), [
      'Maßband/Zollstock',
      'Anschlagwinkel',
      'Bleistift',
      'Handkreissäge mit Führungsschiene',
      'Schleifpapier/Schleifer'
    ]);
    expect(names, containsAll(['Akkuschrauber', 'Holzbohrer 3 mm', 'Senker']));
    expect(r.tools[3].note, 'oder Zuschnitt im Baumarkt');
    expect(r.tools.every((t) => t.inCatalog), isTrue);
    expect(r.warnings, <String>[]);
  });

  test('duebelOnPlatte', () {
    final r = calc(plattenDef(), 'duebel');
    expect(r.consumables, [
      const ConsumableLine('Holzdübel 8 × 40', 12, 'Stk'),
      const ConsumableLine('Holzleim (1 Flasche)', 1, 'Stk'),
    ]);
    final names = r.tools.map((t) => t.name).toList();
    expect(names, contains('Holzbohrer 8 mm'));
    expect(names, isNot(contains('Holzbohrer 6 mm')));
    expect(names.length, names.toSet().length);
  });

  test('extrasAppearOnlyOnce', () {
    final r = calc(plattenDef(joints: '${plattenJoint()},${plattenJoint()}'), 'duebel');
    expect(r.consumables.where((c) => c.name == 'Holzleim (1 Flasche)').length, 1);
    expect(r.consumables.firstWhere((c) => c.name == 'Holzdübel 8 × 40').count, 24);
  });

  test('fixedSpacing', () {
    const j =
        '{"name":"R","count":"1","length":"4800","join":{"consumable":"Schraube 3 × 16","spacing":150}}';
    final r = calc(plattenDef(joints: j));
    expect(r.consumables, [const ConsumableLine('Schraube 3 × 16', 33, 'Stk')]);
  });

  test('fixedPerJointWinsOverSpacing', () {
    const j =
        '{"name":"R","count":"3","length":"4800","join":{"consumable":"Nagel","spacing":150,"perJoint":2}}';
    expect(calc(plattenDef(joints: j)).consumables,
        [const ConsumableLine('Nagel', 6, 'Stk')]);
  });

  ProjectTypeDef kantholzDef(String joinTypes, String count) => testDef(
        params: _q,
        joinTypes: joinTypes,
        parts: '{"name":"Bein","count":"4","length":"800","material":"q"}',
        joints:
            '{"name":"Z","count":"$count","length":"70","join":"chosen","stock":"kantholz","thickness":"q"}',
      );

  test('kantholzSchrauben', () {
    final r = calc(kantholzDef('["schrauben","duebel"]', '16'));
    expect(r.consumables,
        [const ConsumableLine('Konstruktionsschraube 6 × 120', 32, 'Stk')]);
    expect(r.tools.map((t) => t.name), contains('Holzbohrer 4 mm'));
    expect(r.parts.single,
        const PartLine('Bein', 4, 800, 70, 70, 'Kantholz 70×70', null));
  });

  test('kantholzDuebelDrillFromSize', () {
    final r = calc(kantholzDef('["schrauben","duebel"]', '16'), 'duebel');
    expect(r.tools.map((t) => t.name), contains('Holzbohrer 10 mm'));
    expect(r.consumables.firstWhere((c) => c.name == 'Holzdübel 10 × 60').count, 32);
  });

  test('thicknessWithoutStandardSize', () {
    final r = calc(plattenDef(), 'schrauben',
        {'s': const MatValue(null, 35, MaterialKind.platte)});
    expect(r.consumables, [
      const ConsumableLine('Spanplattenschraube passend zu 35 mm wählen', 12, 'Stk')
    ]);
    expect(r.warnings.any((w) => w.contains('35 mm')), isTrue);
    expect(r.warnings.single,
        'Für 35 mm gibt es keine Standardgröße (Spanplattenschraube)');
  });

  test('joinNotAvailableForStock', () {
    final r = calc(kantholzDef('["taschenloch"]', '4'), 'taschenloch');
    expect(r.warnings,
        ['Verbindungsart taschenloch ist für kantholz nicht verfügbar']);
    expect(r.consumables, isEmpty);
  });

  test('rangeWarningAndPartsStillComputed', () {
    final r = calc(plattenDef(), 'schrauben', {'B': const NumValue(50)});
    expect(r.warnings, ['Breite liegt außerhalb 200–3000 mm']);
    expect(r.parts.length, 1);
    expect(r.parts[0].lengthMm, 50);
  });

  test('intRangeWarningHasNoUnit', () {
    final r = calc(plattenDef(), 'schrauben', {'x': const NumValue(20)});
    expect(r.warnings, ['X liegt außerhalb 0–9']);
  });

  final xZero = _x.replaceAll('"default":2', '"default":0');

  test('divisionByZeroDoesNotThrow', () {
    final d = testDef(
      params: '$_b,$xZero',
      parts: '{"name":"Teil","count":"1","length":"B / x","width":"10","thickness":"18"}',
    );
    final r = calc(d);
    expect(r.parts, isEmpty);
    expect(r.warnings.single, startsWith('Formel in parts[0].length'));
  });

  test('failedDerivedMakesDependentsFailSeparately', () {
    final d = testDef(
      params: '$_b,$xZero',
      derived: '{"a":"B / x"}',
      parts: '{"name":"Teil","count":"1","length":"a","width":"10","thickness":"18"}',
    );
    final r = calc(d);
    expect(r.parts, isEmpty);
    expect(r.warnings.length, 2);
    expect(r.warnings[0], startsWith('Formel in derived.a'));
    expect(r.warnings[1], startsWith('Formel in parts[0].length'));
  });

  test('customThickness', () {
    final r = calc(plattenDef(), 'schrauben',
        {'s': const MatValue(null, 17, MaterialKind.platte)});
    expect(r.parts.single,
        const PartLine('Brett', 2, 1600, 300, 17, 'Platte 17 mm (eigene Stärke)', null));
  });

  test('catalogMaterialLabel', () {
    expect(calc(plattenDef()).parts.single.material, 'Multiplex 18 mm');
  });

  test('consumablesWithSameNameAreSummed', () {
    const c =
        '{"name":"Schraube","count":"3","unit":"Stk"},{"name":"Schraube","count":"4.9","unit":"Stk"},{"name":"Leim","count":"0","unit":"Stk"}';
    final r = calc(plattenDef(joints: '', extra: c));
    expect(r.consumables, [const ConsumableLine('Schraube', 7, 'Stk')]);
  });

  test('whenFalseDropsEntryAndZeroCountDropsPart', () {
    const parts = '''{"name":"A","count":"1","length":"10","width":"10","thickness":"5","when":"x > 5"},
            {"name":"B","count":"0","length":"10","width":"10","thickness":"5"},
            {"name":"C","count":"1","length":"10","width":"10","thickness":"5","when":"x == 2","note":"Hinweis"}''';
    final r = calc(plattenDef(joints: '', parts: parts));
    expect(r.parts.map((p) => p.name), ['C']);
    expect(r.parts[0].note, 'Hinweis');
    expect(r.parts[0].material, '');
  });

  test('nonPositiveDimensionKeepsPartWithWarning', () {
    const parts =
        '{"name":"Boden","count":"1","length":"B - 2000","width":"10","thickness":"5"}';
    final r = calc(plattenDef(joints: '', parts: parts));
    expect(r.parts.length, 1);
    expect(r.warnings.single, 'Boden: Maß ≤ 0 mm');
  });

  test('derivedUsedInOrderAndJoinFlags', () {
    final d = testDef(
      params: '$_b,$_s',
      derived: '{"c":"b2 + 1","b2":"B - 2*s"}',
      parts:
          '{"name":"Boden","count":"1","length":"c","width":"10","thickness":"s","material":"s"}',
      warnings:
          '{"when":"join_duebel and s < 20","text":"Dübel dünn"},{"when":"join_schrauben","text":"Schrauben"}',
      notes: '{"text":"Gesamttiefe"},{"text":"nie","when":"0"}',
    );
    final r = calc(d, 'duebel');
    expect(r.parts.single.lengthMm, 1565);
    expect(r.warnings, ['Dübel dünn']);
    expect(r.notes, ['Gesamttiefe']);
  });

  test('toolOrderAndDedupe', () {
    final d = testDef(
      params: '$_b,$_s',
      parts: _brett,
      joints: plattenJoint(),
      tools:
          '{"id":"bohrer-5"},{"id":"akkuschrauber"},{"name":"Japansäge"},{"name":"Japansäge"},{"id":"zwingen","when":"B > 5000"},{"id":"massband"}',
    );
    final r = calc(d);
    expect(r.tools.map((t) => t.name), [
      'Maßband/Zollstock',
      'Anschlagwinkel',
      'Bleistift',
      'Handkreissäge mit Führungsschiene',
      'Schleifpapier/Schleifer',
      'Holzbohrer 5 mm',
      'Akkuschrauber',
      'Japansäge',
      'Holzbohrer 3 mm',
      'Senker',
    ]);
    expect(r.tools[7], const ToolLine('Japansäge', null, false));
  });

  test('incompleteInputUsesDefaults', () {
    final r = Calculator.calculate(plattenDef(), const ProjectInput({}, 'unbekannt'));
    expect(r.parts.single.lengthMm, 1600);
    expect(r.consumables.single.count, 12);
  });

  test('wrongTypedValueUsesDefault', () {
    final r = Calculator.calculate(
        plattenDef(),
        const ProjectInput(
            {'B': MatValue('hdf-3', null, MaterialKind.rueckwand)}, 'schrauben'));
    expect(r.parts.single.lengthMm, 1600);
  });
}
