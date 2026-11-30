import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';
import 'package:woodplanner_core/src/builtin/nachtschrank_json.dart';
import 'package:woodplanner_core/src/builtin/sideboard_json.dart';
import 'package:woodplanner_core/src/builtin/werkbank_json.dart';

CalcResult calc(String id, {String? join, Map<String, int> v = const {}}) {
  final def = BuiltinTypes.get(id)!;
  final d = defaults(def);
  return Calculator.calculate(
    def,
    d.copyWith(joinType: join ?? d.joinType, values: {
      ...d.values,
      for (final e in v.entries) e.key: NumValue(e.value),
    }),
  );
}

extension on CalcResult {
  PartLine part(String name) => parts.firstWhere((p) => p.name == name);
  String dims(String name) {
    final p = part(name);
    return '${p.count}× ${p.lengthMm}×${p.widthMm}×${p.thicknessMm}';
  }

  int? cons(String name) {
    for (final c in consumables) {
      if (c.name == name) return c.count;
    }
    return null;
  }
}

void main() {
  test('sideboardDefaults', () {
    final r = calc('sideboard');
    expect(r.parts.map((p) => p.name).toList(),
        ['Seitenwand', 'Boden/Deckel', 'Fachboden', 'Rückwand', 'Tür']);
    expect(r.dims('Seitenwand'), '2× 800×400×18');
    expect(r.dims('Boden/Deckel'), '2× 1564×400×18');
    expect(r.dims('Fachboden'), '1× 1562×380×18');
    expect(r.dims('Rückwand'), '1× 800×1600×3');
    expect(r.part('Rückwand').material, 'HDF 3 mm');
    expect(r.dims('Tür'), '2× 796×796×18');
    expect(r.cons('Spanplattenschraube 4 × 40'), 12);
    expect(r.cons('Schraube 3 × 16'), 34);
    expect(r.cons('Bodenträger'), 4);
    expect(r.cons('Topfband mit Montageplatte'), 4);
    expect(r.cons('Schraube 3,5 × 16'), 16);
    expect(r.cons('Griff'), 2);
    final tools = r.tools.map((t) => t.name).toList();
    expect(tools, contains('Forstnerbohrer 35 mm'));
    expect(tools, contains('Holzbohrer 5 mm'));
    expect(r.warnings, <String>[]);
    expect(r.notes, ['Gesamttiefe = T + Rückwandstärke (Rückwand aufgesetzt)']);
  });

  test('sideboardMitSockel', () {
    final r = calc('sideboard', v: {'sockel': 100});
    expect(r.part('Seitenwand').lengthMm, 700);
    expect(r.dims('Rückwand'), '1× 700×1600×3');
    expect(r.dims('Tür'), '2× 696×796×18');
    expect(r.dims('Sockelblende vorn/hinten'), '2× 1600×100×18');
    expect(r.dims('Sockelblende seitlich'), '2× 364×100×18');
    expect(r.cons('Spanplattenschraube 4 × 40'), 20);
    expect(r.cons('Schraube 4 × 30'), 12);
    expect(r.cons('Schraube 3 × 16'), 32);
  });

  test('nachtschrankDefaults', () {
    final r = calc('nachtschrank');
    expect(r.dims('Seitenwand'), '2× 550×400×18');
    expect(r.dims('Boden/Deckel'), '2× 414×400×18');
    expect(r.dims('Fachboden'), '1× 412×380×18');
    expect(r.dims('Rückwand'), '1× 550×450×3');
    expect(r.dims('Tür'), '1× 546×446×18');
    expect(r.cons('Topfband mit Montageplatte'), 2);
  });

  test('nachtschrankMitDuebeln', () {
    final r = calc('nachtschrank', join: 'duebel');
    expect(r.cons('Holzdübel 8 × 40'), 12);
    expect(r.cons('Holzleim (1 Flasche)'), 1);
  });

  test('ohneTuerenKeineTuerteile', () {
    final r = calc('sideboard', v: {'tueren': 0});
    expect(r.parts.any((p) => p.name == 'Tür'), isFalse);
    expect(r.tools.any((t) => t.name == 'Forstnerbohrer 35 mm'), isFalse);
  });

  test('definitionenSindValide', () {
    for (final id in ['sideboard', 'nachtschrank']) {
      final rep = Validator.validate(BuiltinTypes.get(id)!.sourceJson);
      expect(rep.errors, isEmpty, reason: id);
      expect(rep.exampleDiffs, isEmpty, reason: id);
      expect(rep.exampleMissing, isFalse, reason: id);
    }
  });

  test('fachabstandWarnung', () {
    expect(calc('nachtschrank').warnings.contains('Fachabstand unter 100 mm'), isFalse);
    expect(calc('nachtschrank', v: {'n': 4}).warnings.contains('Fachabstand unter 100 mm'),
        isTrue);
  });

  test('topfbandStufen', () {
    expect(calc('sideboard', v: {'H': 1200}).cons('Topfband mit Montageplatte'), 6);
    expect(calc('sideboard', v: {'H': 1800}).cons('Topfband mit Montageplatte'), 8);
  });

  test('registry', () {
    expect(BuiltinTypes.ids, {'sideboard', 'nachtschrank', 'werkbank'});
    expect(BuiltinTypes.get('gibtsnicht'), isNull);
  });

  test('sourceJson entspricht den Raw-Strings', () {
    expect(BuiltinTypes.get('sideboard')!.sourceJson, sideboardJson);
    expect(BuiltinTypes.get('nachtschrank')!.sourceJson, nachtschrankJson);
    expect(BuiltinTypes.get('werkbank')!.sourceJson, werkbankJson);
  });
}
