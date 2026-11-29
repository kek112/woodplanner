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

/// Ergebnis von [ProjectStore.load].
sealed class ProjectLoad {
  const ProjectLoad();
}

/// Projekt und Typ sind vorhanden.
class ProjectLoaded extends ProjectLoad {
  final ProjectTypeDef def;
  final ProjectInput input;
  const ProjectLoaded(this.def, this.input);
}

/// Das Projekt existiert nicht (mehr).
class ProjectMissing extends ProjectLoad {
  const ProjectMissing();
}

/// Das Projekt existiert, sein Typ fehlt oder ist beschädigt.
class ProjectTypeMissing extends ProjectLoad {
  final String typeId;
  const ProjectTypeMissing(this.typeId);
}

StoredProject? _toProject(int key, Map<String, Object?> v) {
  final name = v['name'], typeId = v['typeId'], inputJson = v['inputJson'];
  final createdAt = v['createdAt'], updatedAt = v['updatedAt'];
  if (name is! String ||
      typeId is! String ||
      inputJson is! String ||
      createdAt is! int ||
      updatedAt is! int) {
    return null;
  }
  return StoredProject(key, name, typeId, inputJson, createdAt, updatedAt);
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
            for (final s in snaps) ?_toProject(s.key, s.value),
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

  Future<ProjectLoad> load(int id) async {
    final v = await projectsStore.record(id).get(_db);
    if (v == null) return const ProjectMissing();
    final typeId = v['typeId'];
    if (typeId is! String) return const ProjectTypeMissing('');
    final entry = await _types.get(typeId);
    if (entry == null) return ProjectTypeMissing(typeId);
    ProjectInput stored;
    final json = v['inputJson'];
    try {
      stored = json is String ? ParamValuesCodec.decode(json) : defaults(entry.def);
    } on FormatException {
      stored = defaults(entry.def);
    }
    return ProjectLoaded(entry.def, reconcile(entry.def, stored));
  }

  Future<void> update(int id, ProjectInput input) => projectsStore.record(id).update(_db, {
        'inputJson': ParamValuesCodec.encode(input),
        'updatedAt': _clock(),
      });

  Future<void> rename(int id, String name) =>
      projectsStore.record(id).update(_db, {'name': name, 'updatedAt': _clock()});

  Future<void> delete(int id) => projectsStore.record(id).delete(_db);
}
