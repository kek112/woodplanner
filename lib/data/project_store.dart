import 'package:sembast/sembast.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'type_store.dart';

final projectsStore = intMapStoreFactory.store('projects');

class StoredProject {
  final int id;
  final String name;
  final String typeId;
  final String inputJson;
  final int createdAt;
  final int updatedAt;
  const StoredProject(
      this.id, this.name, this.typeId, this.inputJson, this.createdAt, this.updatedAt);
}

class ProjectStore {
  final Database _db;
  final TypeStore _types;
  final int Function() _clock;

  ProjectStore(this._db, this._types, {int Function()? clock})
      : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  Stream<List<StoredProject>> watchProjects() => projectsStore
      .query(finder: Finder(sortOrders: [SortOrder('updatedAt', false)]))
      .onSnapshots(_db)
      .map((snaps) => [
            for (final s in snaps)
              StoredProject(
                s.key,
                s.value['name'] as String,
                s.value['typeId'] as String,
                s.value['inputJson'] as String,
                s.value['createdAt'] as int,
                s.value['updatedAt'] as int,
              ),
          ]);

  Future<int> create(String name, String typeId) async {
    final entry = await _types.get(typeId);
    if (entry == null) throw ArgumentError('Unbekannter Typ: $typeId');
    final now = _clock();
    return projectsStore.add(_db, {
      'name': name,
      'typeId': typeId,
      'inputJson': ParamValuesCodec.encode(defaults(entry.def)),
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Future<(ProjectTypeDef, ProjectInput)?> load(int id) async {
    final v = await projectsStore.record(id).get(_db);
    if (v == null) return null;
    final entry = await _types.get(v['typeId'] as String);
    if (entry == null) return null;
    ProjectInput stored;
    try {
      stored = ParamValuesCodec.decode(v['inputJson'] as String);
    } on FormatException {
      stored = defaults(entry.def);
    }
    return (entry.def, reconcile(entry.def, stored));
  }

  Future<void> update(int id, ProjectInput input) => projectsStore.record(id).update(_db, {
        'inputJson': ParamValuesCodec.encode(input),
        'updatedAt': _clock(),
      });

  Future<void> rename(int id, String name) =>
      projectsStore.record(id).update(_db, {'name': name, 'updatedAt': _clock()});

  Future<void> delete(int id) => projectsStore.record(id).delete(_db);
}
