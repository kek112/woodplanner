enum MaterialKind {
  platte('platte'),
  rueckwand('rueckwand'),
  kantholz('kantholz');

  final String jsonName;
  const MaterialKind(this.jsonName);

  static MaterialKind? fromJson(String name) {
    for (final k in values) {
      if (k.jsonName == name) return k;
    }
    return null;
  }
}

enum Stock {
  platte('platte'),
  kantholz('kantholz');

  final String jsonName;
  const Stock(this.jsonName);

  static Stock? fromJson(String name) {
    for (final k in values) {
      if (k.jsonName == name) return k;
    }
    return null;
  }
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final class Material {
  final String id;
  final String name;
  final MaterialKind kind;
  final int thicknessMm;
  const Material(this.id, this.name, this.kind, this.thicknessMm);

  @override
  bool operator ==(Object other) =>
      other is Material &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.thicknessMm == thicknessMm;
  @override
  int get hashCode => Object.hash(id, name, kind, thicknessMm);
  @override
  String toString() => 'Material(id=$id, name=$name, kind=$kind, thicknessMm=$thicknessMm)';
}

final class Tool {
  final String id;
  final String name;
  final String? note;
  const Tool(this.id, this.name, [this.note]);

  @override
  bool operator ==(Object other) =>
      other is Tool && other.id == id && other.name == name && other.note == note;
  @override
  int get hashCode => Object.hash(id, name, note);
  @override
  String toString() => 'Tool(id=$id, name=$name, note=$note)';
}

final class SizeRow {
  final int minMm;
  final int maxMm;
  final String consumable;
  const SizeRow(this.minMm, this.maxMm, this.consumable);

  @override
  bool operator ==(Object other) =>
      other is SizeRow &&
      other.minMm == minMm &&
      other.maxMm == maxMm &&
      other.consumable == consumable;
  @override
  int get hashCode => Object.hash(minMm, maxMm, consumable);
  @override
  String toString() => 'SizeRow(minMm=$minMm, maxMm=$maxMm, consumable=$consumable)';
}

final class JoinSpec {
  final String joinType;
  final Stock stock;
  final List<SizeRow> sizes;
  final int? spacing;
  final int min;
  final int? perJoint;
  final List<String> toolIds;
  final List<String> extras;
  const JoinSpec(this.joinType, this.stock, this.sizes, this.spacing, this.min,
      this.perJoint, this.toolIds, this.extras);

  @override
  bool operator ==(Object other) =>
      other is JoinSpec &&
      other.joinType == joinType &&
      other.stock == stock &&
      _listEq(other.sizes, sizes) &&
      other.spacing == spacing &&
      other.min == min &&
      other.perJoint == perJoint &&
      _listEq(other.toolIds, toolIds) &&
      _listEq(other.extras, extras);
  @override
  int get hashCode => Object.hash(joinType, stock, Object.hashAll(sizes), spacing, min,
      perJoint, Object.hashAll(toolIds), Object.hashAll(extras));
  @override
  String toString() =>
      'JoinSpec(joinType=$joinType, stock=$stock, sizes=$sizes, spacing=$spacing, min=$min, perJoint=$perJoint, toolIds=$toolIds, extras=$extras)';
}

abstract final class Catalog {
  static List<Material> _plates(String id, String name, List<int> thicknesses) => [
        for (final t in thicknesses) Material('$id-$t', '$name $t mm', MaterialKind.platte, t)
      ];

  static final List<Material> materials = List.unmodifiable([
    ..._plates('multiplex', 'Multiplex', [12, 15, 18, 21]),
    ..._plates('leimholz', 'Leimholz', [18, 19, 27]),
    ..._plates('mdf', 'MDF', [16, 19]),
    ..._plates('span', 'Spanplatte', [16, 19]),
    const Material('hdf-3', 'HDF 3 mm', MaterialKind.rueckwand, 3),
    const Material('sperrholz-4', 'Sperrholz 4 mm', MaterialKind.rueckwand, 4),
    for (final t in [45, 60, 70, 80])
      Material('kantholz-$t', 'Kantholz $t×$t', MaterialKind.kantholz, t),
  ]);

  static final List<Tool> tools = List.unmodifiable([
    const Tool('massband', 'Maßband/Zollstock'),
    const Tool('winkel', 'Anschlagwinkel'),
    const Tool('bleistift', 'Bleistift'),
    const Tool('saege', 'Handkreissäge mit Führungsschiene', 'oder Zuschnitt im Baumarkt'),
    const Tool('schleifer', 'Schleifpapier/Schleifer'),
    const Tool('akkuschrauber', 'Akkuschrauber'),
    for (final d in [3, 4, 5, 6, 8, 10]) Tool('bohrer-$d', 'Holzbohrer $d mm'),
    const Tool('senker', 'Senker'),
    const Tool('taschenlochlehre', 'Taschenlochbohrlehre mit Stufenbohrer'),
    const Tool('duebellehre', 'Dübellehre/Bohrschablone'),
    const Tool('tiefenstopp', 'Tiefenstopp'),
    const Tool('zwingen', 'Zwingen'),
    const Tool('gummihammer', 'Gummihammer'),
    const Tool('forstner-35', 'Forstnerbohrer 35 mm'),
    const Tool('lochreihenschablone', 'Lochreihenschablone oder Abstandsklotz'),
  ]);

  static const Map<String, String> joinTypes = {
    'schrauben': 'Verschrauben',
    'taschenloch': 'Taschenlöcher',
    'duebel': 'Holzdübel mit Bohrschablone',
  };

  static const List<String> baseToolIds = ['massband', 'winkel', 'bleistift', 'saege', 'schleifer'];

  static const List<String> _leim = ['Holzleim (1 Flasche)'];

  static const List<JoinSpec> joinSpecs = [
    JoinSpec(
      'schrauben',
      Stock.platte,
      [
        SizeRow(12, 15, 'Spanplattenschraube 3,5 × 30'),
        SizeRow(16, 19, 'Spanplattenschraube 4 × 40'),
        SizeRow(20, 24, 'Spanplattenschraube 4 × 50'),
        SizeRow(25, 30, 'Spanplattenschraube 5 × 60'),
      ],
      150, 2, null, ['akkuschrauber', 'bohrer-3', 'senker'], [],
    ),
    JoinSpec(
      'taschenloch',
      Stock.platte,
      [
        SizeRow(12, 15, 'Taschenlochschraube 25 mm'),
        SizeRow(16, 24, 'Taschenlochschraube 32 mm'),
        SizeRow(25, 30, 'Taschenlochschraube 38 mm'),
      ],
      150, 2, null, ['taschenlochlehre', 'akkuschrauber', 'zwingen'], _leim,
    ),
    JoinSpec(
      'duebel',
      Stock.platte,
      [
        SizeRow(12, 15, 'Holzdübel 6 × 30'),
        SizeRow(16, 24, 'Holzdübel 8 × 40'),
        SizeRow(25, 30, 'Holzdübel 10 × 50'),
      ],
      150, 2, null,
      ['duebellehre', 'bohrer-duebel', 'tiefenstopp', 'akkuschrauber', 'zwingen', 'gummihammer'],
      _leim,
    ),
    JoinSpec(
      'schrauben',
      Stock.kantholz,
      [
        SizeRow(20, 39, 'Konstruktionsschraube 6 × 80'),
        SizeRow(40, 59, 'Konstruktionsschraube 6 × 100'),
        SizeRow(60, 79, 'Konstruktionsschraube 6 × 120'),
        SizeRow(80, 99, 'Konstruktionsschraube 6 × 140'),
        SizeRow(100, 120, 'Konstruktionsschraube 6 × 160'),
      ],
      null, 2, 2, ['akkuschrauber', 'bohrer-4'], [],
    ),
    JoinSpec(
      'duebel',
      Stock.kantholz,
      [
        SizeRow(20, 59, 'Holzdübel 8 × 40'),
        SizeRow(60, 120, 'Holzdübel 10 × 60'),
      ],
      null, 2, 2,
      ['duebellehre', 'bohrer-duebel', 'tiefenstopp', 'zwingen', 'gummihammer'],
      _leim,
    ),
  ];

  static Material? material(String id) {
    for (final m in materials) {
      if (m.id == id) return m;
    }
    return null;
  }

  static Tool? tool(String id) {
    for (final t in tools) {
      if (t.id == id) return t;
    }
    return null;
  }

  static JoinSpec? joinSpec(String joinType, Stock stock) {
    for (final s in joinSpecs) {
      if (s.joinType == joinType && s.stock == stock) return s;
    }
    return null;
  }
}
