import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:woodplanner/data/project_store.dart';
import 'package:woodplanner/data/type_store.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

String _custom(String id, {int version = 1, String key = 'B'}) {
  var s = BuiltinTypes.get('sideboard')!.sourceJson;
  s = s.replaceFirst('"id": "sideboard"', '"id": "$id"');
  s = s.replaceFirst('"version": 1', '"version": $version');
  if (key != 'B') s = s.replaceAll(RegExp(r'\bB\b'), key);
  return s;
}

ValidationReport _report(String json) {
  final r = Validator.validate(json, reservedIds: BuiltinTypes.ids);
  expect(r.canSave, isTrue, reason: r.toAiFeedback());
  return r;
}

void main() {
  late Database db;
  late TypeStore types;
  late ProjectStore projects;
  var tick = 0;
  int clock() => ++tick;

  setUp(() async {
    tick = 0;
    db = await newDatabaseFactoryMemory().openDatabase('t');
    types = TypeStore(db, clock: clock);
    projects = ProjectStore(db, types, clock: clock);
  });
  tearDown(() => db.close());

  test('create then load returns defaults', () async {
    final id = await projects.create('A', 'sideboard');
    final r = (await projects.load(id))!;
    expect(r.$1.id, 'sideboard');
    expect(r.$2, defaults(BuiltinTypes.get('sideboard')!));
  });

  test('update/load round trip', () async {
    final id = await projects.create('A', 'sideboard');
    final def = BuiltinTypes.get('sideboard')!;
    final input = defaults(def).copyWith(
        values: {...defaults(def).values, 'B': const NumValue(1800)});
    await projects.update(id, input);
    expect((await projects.load(id))!.$2, input);
  });

  test('renamed parameter in new custom version is reconciled', () async {
    await types.save(_report(_custom('mein-schrank')));
    final id = await projects.create('C', 'mein-schrank');
    final def = (await projects.load(id))!.$1;
    await projects.update(
        id,
        defaults(def).copyWith(
            values: {...defaults(def).values, 'B': const NumValue(1800)}));
    await types.save(_report(_custom('mein-schrank', version: 2, key: 'BR')));
    final r = (await projects.load(id))!;
    expect(r.$1.version, 2);
    expect(r.$2.values.containsKey('B'), isFalse);
    expect(r.$2.values['BR'], defaults(r.$1).values['BR']);
  });

  test('corrupt inputJson yields defaults', () async {
    final id = await projects.create('A', 'sideboard');
    await projectsStore.record(id).update(db, {'inputJson': '{kaputt'});
    expect((await projects.load(id))!.$2,
        defaults(BuiltinTypes.get('sideboard')!));
  });

  test('deleting custom type removes projects', () async {
    await types.save(_report(_custom('mein-schrank')));
    final id = await projects.create('C', 'mein-schrank');
    expect(await types.projectCount('mein-schrank'), 1);
    await types.delete('mein-schrank');
    expect(await projects.load(id), isNull);
    expect(await types.projectCount('mein-schrank'), 0);
    expect(await types.get('mein-schrank'), isNull);
  });

  test('watchTypes lists 3 builtin plus custom', () async {
    await types.save(_report(_custom('mein-schrank')));
    final list = await types.watchTypes().first;
    expect(list.length, 4);
    expect(list.take(3).map((e) => e.def.id).toList(), BuiltinTypes.all.map((d) => d.id).toList());
    expect(list.take(3).every((e) => e.builtin), isTrue);
    expect(list[3].def.id, 'mein-schrank');
    expect(list[3].builtin, isFalse);
  });

  test('save with builtin id throws ArgumentError', () async {
    final r = Validator.validate(BuiltinTypes.get('sideboard')!.sourceJson);
    expect(() => types.save(r), throwsArgumentError);
    expect(() => types.delete('sideboard'), throwsArgumentError);
  });

  test('watchProjects sorted by updatedAt desc; rename and delete', () async {
    final a = await projects.create('A', 'sideboard');
    final b = await projects.create('B', 'sideboard');
    await projects.rename(a, 'A2');
    final list = await projects.watchProjects().first;
    expect(list.map((p) => p.id).toList(), [a, b]);
    expect(list.first.name, 'A2');
    await projects.delete(a);
    expect((await projects.watchProjects().first).map((p) => p.id), [b]);
  });
}
