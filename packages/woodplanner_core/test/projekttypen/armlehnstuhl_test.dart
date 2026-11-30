import 'dart:io';

import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

const _path = '../../docs/projekttypen/armlehnstuhl.json';

void main() {
  final report = Validator.validate(File(_path).readAsStringSync());
  final def = report.def!;

  CalcResult run({String? join, Map<String, ParamValue> v = const {}}) {
    final d = defaults(def);
    return Calculator.calculate(
        def, d.copyWith(joinType: join ?? d.joinType, values: {...d.values, ...v}));
  }

  String dims(CalcResult r, String name) {
    final p = r.parts.firstWhere((p) => p.name == name);
    return '${p.count}× ${p.lengthMm}×${p.widthMm}×${p.thicknessMm}';
  }

  int? cons(CalcResult r, String name) {
    for (final c in r.consumables) {
      if (c.name == name) return c.count;
    }
    return null;
  }

  test('Validator: keine Fehler, Warnungen oder Beispielabweichungen', () {
    expect(report.errors, isEmpty);
    expect(report.warnings, isEmpty);
    expect(report.exampleDiffs, isEmpty);
    expect(report.exampleMissing, isFalse);
  });

  test('Standardmaße', () {
    final r = run();
    expect(dims(r, 'Vorderbein'), '2× 610×40×27');
    expect(dims(r, 'Hinterbein'), '2× 770×40×27');
    expect(dims(r, 'Armlehne'), '2× 488×40×27');
    expect(dims(r, 'Sitz'), '1× 506×527×19');
    expect(dims(r, 'Lehnenschicht'), '3× 580×200×4');
    expect(r.warnings, isEmpty);
    expect(cons(r, 'Schraube 4 × 35'), 6);
    expect(cons(r, 'Schraube 5 × 90'), 4);
    expect(cons(r, 'Schraube 4 × 30'), 8);
  });

  test('alle Verbindungsarten rechnen', () {
    for (final j in def.joinTypes) {
      final r = run(join: j);
      expect(r.parts, isNotEmpty, reason: j);
      expect(r.warnings, isEmpty, reason: j);
    }
  });

  test('fünf Lehnenschichten verkürzen die Armlehne', () {
    final r = run(v: {'n': const NumValue(5)});
    expect(dims(r, 'Lehnenschicht'), '5× 580×200×4');
    expect(dims(r, 'Armlehne'), '2× 480×40×27');
  });

  test('dünnes Gestellholz warnt', () {
    final r = run(v: {'s': const MatValue('multiplex-18', null, MaterialKind.platte)});
    expect(r.warnings.any((w) => w.contains('unter 25 mm')), isTrue);
  });
}
