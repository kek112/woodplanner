import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'test_defs.dart';

void main() {
  final def = testDef(
    params: '''
            {"key":"H","label":"Höhe","type":"length","default":800,"min":200,"max":2000},
            {"key":"b","label":"Bool","type":"bool","default":true},
            {"key":"c","label":"Wahl","type":"choice","default":1,"options":[0,1,2]},
            {"key":"s","label":"Material","type":"material","kind":"platte","default":"multiplex-18"}
        ''',
    joinTypes: '["schrauben","duebel"]',
    parts: '{"name":"A","count":"1","length":"H","width":"10","thickness":"s"}',
  );

  test('defaultsUseDefinitionDefaults', () {
    final d = defaults(def);
    expect(d.joinType, 'schrauben');
    expect(d.values['H'], const NumValue(800));
    expect(d.values['b'], const NumValue(1));
    expect(d.values['s'], const MatValue('multiplex-18', null, MaterialKind.platte));
  });

  test('roundTrip', () {
    const input = ProjectInput({
      'B': NumValue(1600),
      's': MatValue('multiplex-18', null, MaterialKind.platte),
      't': MatValue(null, 17, MaterialKind.platte),
      'r': MatValue('hdf-3', null, MaterialKind.rueckwand),
    }, 'schrauben');
    final json = ParamValuesCodec.encode(input);
    expect(ParamValuesCodec.decode(json), input);
  });

  test('encodeShape', () {
    const input = ProjectInput({
      'B': NumValue(1600),
      's': MatValue('multiplex-18', null, MaterialKind.platte),
      't': MatValue(null, 17, MaterialKind.platte),
    }, 'schrauben');
    expect(
      ParamValuesCodec.encode(input),
      '{"joinType":"schrauben","values":{"B":1600,"s":{"material":"multiplex-18"},"t":{"customMm":17,"kind":"platte"}}}',
    );
  });

  test('malformedJsonThrowsFormatException', () {
    expect(() => ParamValuesCodec.decode('{nope'), throwsFormatException);
    expect(() => ParamValuesCodec.decode('[1]'), throwsFormatException);
  });

  test('wrongValueTypesThrowFormatException', () {
    expect(() => ParamValuesCodec.decode('{"values":{"a":"x"}}'), throwsFormatException);
    expect(() => ParamValuesCodec.decode('{"values":{"a":1.5}}'), throwsFormatException);
    expect(() => ParamValuesCodec.decode('{"values":{"a":[1]}}'), throwsFormatException);
    expect(() => ParamValuesCodec.decode('{"values":[1]}'), throwsFormatException);
    expect(() => ParamValuesCodec.decode('{"joinType":{"a":1}}'), throwsFormatException);
  });

  test('reconcileDropsRenamedKeyAndDefaultsNewOne', () {
    const stored = ProjectInput({'Hoehe': NumValue(900)}, 'schrauben');
    final r = reconcile(def, stored);
    expect(r.values.keys.toSet(), {'H', 'b', 'c', 's'});
    expect(r.values['H'], const NumValue(800));
  });

  test('reconcileKeepsValidValues', () {
    final d = defaults(def);
    final stored = d.copyWith(values: {
      ...d.values,
      'H': const NumValue(900),
      'c': const NumValue(2),
    });
    final r = reconcile(def, stored);
    expect(r.values['H'], const NumValue(900));
    expect(r.values['c'], const NumValue(2));
  });

  test('reconcileUnknownMaterialAndWrongTypes', () {
    const stored = ProjectInput({
      's': MatValue('eiche-99', null, MaterialKind.platte),
      'H': MatValue('multiplex-18', null, MaterialKind.platte),
      'c': NumValue(7),
      'b': NumValue(5),
    }, 'schrauben');
    final r = reconcile(def, stored);
    expect(r.values['s'], const MatValue('multiplex-18', null, MaterialKind.platte));
    expect(r.values['H'], const NumValue(800));
    expect(r.values['c'], const NumValue(1));
    expect(r.values['b'], const NumValue(1));
  });

  test('reconcileKeepsCustomThickness', () {
    const stored =
        ProjectInput({'s': MatValue(null, 17, MaterialKind.platte)}, 'schrauben');
    expect(reconcile(def, stored).values['s'],
        const MatValue(null, 17, MaterialKind.platte));
  });

  test('reconcileUnavailableJoinType', () {
    final r = reconcile(def, const ProjectInput({}, 'taschenloch'));
    expect(r.joinType, 'schrauben');
  });
}
