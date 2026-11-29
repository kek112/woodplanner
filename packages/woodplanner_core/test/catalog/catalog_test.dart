import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  test('materialLookup', () {
    final m = Catalog.material('multiplex-18')!;
    expect(m.thicknessMm, 18);
    expect(m.name, 'Multiplex 18 mm');
    expect(Catalog.material('kantholz-70')!.name, 'Kantholz 70×70');
    expect(Catalog.material('nope'), isNull);
  });

  test('kantholzSchraubenFor70', () {
    final spec = Catalog.joinSpec('schrauben', Stock.kantholz)!;
    expect(spec.sizes.firstWhere((s) => 70 >= s.minMm && 70 <= s.maxMm).consumable,
        'Konstruktionsschraube 6 × 120');
    expect(spec.perJoint, 2);
  });

  test('noTaschenlochForKantholz', () {
    expect(Catalog.joinSpec('taschenloch', Stock.kantholz), isNull);
  });

  test('allToolIdsExist', () {
    final ids = Catalog.tools.map((t) => t.id).toSet();
    for (final id in Catalog.joinSpecs.expand((s) => s.toolIds).where((i) => i != 'bohrer-duebel')) {
      expect(ids.contains(id), isTrue, reason: id);
    }
    for (final id in Catalog.baseToolIds) {
      expect(ids.contains(id), isTrue, reason: id);
    }
  });

  test('idsUnique', () {
    expect(Catalog.materials.map((m) => m.id).toSet().length, Catalog.materials.length);
    expect(Catalog.tools.map((t) => t.id).toSet().length, Catalog.tools.length);
    final keys = Catalog.joinSpecs.map((s) => '${s.joinType}|${s.stock.jsonName}').toList();
    expect(keys.toSet().length, keys.length);
  });

  test('enumJsonNames', () {
    expect(MaterialKind.fromJson('rueckwand'), MaterialKind.rueckwand);
    expect(MaterialKind.fromJson('x'), isNull);
    expect(Stock.fromJson('kantholz'), Stock.kantholz);
    expect(Stock.fromJson('x'), isNull);
  });
}
