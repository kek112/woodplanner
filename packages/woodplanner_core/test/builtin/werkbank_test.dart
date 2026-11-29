import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

CalcResult run({String? join, Map<String, ParamValue> v = const {}}) {
  final def = BuiltinTypes.get('werkbank')!;
  final d = defaults(def);
  return Calculator.calculate(
      def, d.copyWith(joinType: join ?? d.joinType, values: {...d.values, ...v}));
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
  test('defaults', () {
    final r = run();
    expect(r.dims('Bein'), '4× 873×70×70');
    expect(r.part('Bein').material, 'Kantholz 70×70');
    expect(r.dims('Längszarge oben'), '2× 1560×70×70');
    expect(r.dims('Querzarge oben'), '2× 460×70×70');
    expect(r.dims('Längszarge unten'), '2× 1560×70×70');
    expect(r.dims('Querzarge unten'), '2× 460×70×70');
    expect(r.dims('Arbeitsplatte'), '1× 1800×700×27');
    expect(r.dims('Ablageplatte'), '1× 1700×600×18');
    expect(r.cons('Konstruktionsschraube 6 × 120'), 32);
    expect(r.cons('Schraube 4 × 40'), 16);
    expect(r.cons('Stahlwinkel mit Langloch'), 8);
    expect(r.cons('Schraube 4 × 20'), 32);
    expect(r.warnings, <String>[]);
    expect(r.notes, [
      'Untere Zarge auf der eingestellten Höhe montieren',
      'Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann',
    ]);
  });

  test('ohneAblage', () {
    final r = run(v: {'ablage': const NumValue(0)});
    expect(
        r.parts.any((p) =>
            {'Längszarge unten', 'Querzarge unten', 'Ablageplatte'}.contains(p.name)),
        isFalse);
    expect(r.cons('Konstruktionsschraube 6 × 120'), 16);
    expect(r.cons('Schraube 4 × 40'), isNull);
    expect(r.notes, ['Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann']);
  });

  test('mitDuebeln', () {
    final r = run(join: 'duebel');
    expect(r.cons('Holzdübel 10 × 60'), 32);
    expect(r.tools.any((t) => t.name == 'Holzbohrer 10 mm'), isTrue);
  });

  test('duennesKantholz', () {
    final r = run(v: {'q': const MatValue('kantholz-45', null, MaterialKind.kantholz)});
    expect(r.cons('Konstruktionsschraube 6 × 100'), 32);
  });

  test('zuKleinWarnt', () {
    final r = run(v: {'B': const NumValue(400), 'ue': const NumValue(200)});
    expect(r.warnings.contains('Gestell zu klein für Kantholz und Überstand'), isTrue);
  });

  test('definitionIstValide', () {
    final rep = Validator.validate(BuiltinTypes.get('werkbank')!.sourceJson);
    expect(rep.errors, isEmpty);
    expect(rep.exampleDiffs, isEmpty);
    expect(rep.exampleMissing, isFalse);
  });
}
