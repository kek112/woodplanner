import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';
import 'package:woodplanner_core/src/builtin/nachtschrank_json.dart';
import 'package:woodplanner_core/src/builtin/sideboard_json.dart';
import 'package:woodplanner_core/src/builtin/werkbank_json.dart';

AssemblyResult layout(String id, {Map<String, int> v = const {}}) {
  final def = BuiltinTypes.get(id)!;
  final d = defaults(def);
  return Assembly.layout(
    def,
    d.copyWith(values: {
      ...d.values,
      for (final e in v.entries) e.key: NumValue(e.value),
    }),
  );
}

List<String> overlaps(String id) => Validator.validate(json(id))
    .warnings
    .where((w) => w.contains('überlappen'))
    .toList();

String json(String id) => const {
      'sideboard': sideboardJson,
      'nachtschrank': nachtschrankJson,
      'werkbank': werkbankJson,
    }[id]!;

void main() {
  test('Sideboard', () {
    final r = layout('sideboard');
    expect(r.boxes.length, 8);
    expect(r.unplaced, isEmpty);
    expect(overlaps('sideboard'), isEmpty);
    final side = r.boxes.where((b) => b.name == 'Seitenwand').toList();
    expect(side[1].x, 1582);
    final bd = r.boxes.where((b) => b.name == 'Boden/Deckel').toList();
    expect(bd[1].y, 782);
    expect(r.boxes.firstWhere((b) => b.name == 'Fachboden').y, 391);
    final doors = r.boxes.where((b) => b.name == 'Tür').toList();
    expect(doors.map((b) => b.z), [400, 400]);
    expect(doors.map((b) => b.x), [2, 801]);
  });

  test('Sideboard mit Sockel', () {
    final r = layout('sideboard', v: {'sockel': 100});
    expect(r.unplaced, isEmpty);
    expect(r.boxes.where((b) => b.name.startsWith('Sockelblende')).length, 4);
    expect(overlappingPairs(r.boxes), isEmpty);
  });

  test('Nachtschrank mit Sockel', () {
    final r = layout('nachtschrank', v: {'sockel': 100});
    expect(r.unplaced, isEmpty);
    expect(r.boxes.any((b) => b.y >= 100), isTrue);
    expect(overlappingPairs(r.boxes), isEmpty);
  });

  test('Nachtschrank', () {
    final r = layout('nachtschrank');
    expect(r.unplaced, isEmpty);
    expect(overlaps('nachtschrank'), isEmpty);
  });

  test('Werkbank', () {
    final r = layout('werkbank');
    expect(r.unplaced, isEmpty);
    final legs = r.boxes.where((b) => b.name == 'Bein').toList();
    expect(legs.map((b) => b.x).toSet(), {50, 1680});
    expect(legs.map((b) => b.z).toSet(), {50, 580});
    final ov = overlaps('werkbank');
    expect(ov, isNotEmpty);
    for (final w in ov) {
      expect(w, contains('Ablageplatte'));
      expect(w, contains('Bein'));
    }
  });

  for (final id in ['sideboard', 'nachtschrank', 'werkbank']) {
    test('Validator $id', () {
      final rep = Validator.validate(json(id));
      expect(rep.errors, isEmpty);
      expect(rep.exampleDiffs, isEmpty);
    });
  }
}
