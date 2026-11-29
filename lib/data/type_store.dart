import 'package:sembast/sembast.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'project_store.dart' show projectsStore;

final customTypesStore = stringMapStoreFactory.store('custom_types');

class TypeEntry {
  final ProjectTypeDef def;
  final bool builtin;
  const TypeEntry(this.def, this.builtin);
}

class TypeStore {
  final Database _db;
  final int Function() _clock;

  TypeStore(this._db, {int Function()? clock})
      : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  Stream<List<TypeEntry>> watchTypes() =>
      customTypesStore.query().onSnapshots(_db).map(_entries);

  List<TypeEntry> _entries(List<RecordSnapshot<String, Map<String, Object?>>> snaps) {
    final custom = <TypeEntry>[];
    for (final s in snaps) {
      final def = _parse(s.value);
      if (def != null) custom.add(TypeEntry(def, false));
    }
    custom.sort((a, b) => a.def.name.compareTo(b.def.name));
    return [
      for (final d in BuiltinTypes.all) TypeEntry(d, true),
      ...custom,
    ];
  }

  ProjectTypeDef? _parse(Map<String, Object?> value) {
    final json = value['json'];
    if (json is! String) return null;
    return switch (DefinitionParser.parse(json)) {
      ParseOk(def: final d) => d,
      ParseFailed() => null,
    };
  }

  Future<TypeEntry?> get(String id) async {
    final b = BuiltinTypes.get(id);
    if (b != null) return TypeEntry(b, true);
    final v = await customTypesStore.record(id).get(_db);
    if (v == null) return null;
    final def = _parse(v);
    return def == null ? null : TypeEntry(def, false);
  }

  Future<void> save(ValidationReport report) async {
    final def = report.def;
    if (!report.canSave || def == null) {
      throw ArgumentError('Definition ist ungültig und kann nicht gespeichert werden');
    }
    if (BuiltinTypes.ids.contains(def.id)) {
      throw ArgumentError("ID '${def.id}' gehört zu einem eingebauten Typ");
    }
    await customTypesStore.record(def.id).put(_db, {
      'json': def.sourceJson,
      'version': def.version,
      'importedAt': _clock(),
    });
  }

  Future<int> projectCount(String typeId) =>
      projectsStore.count(_db, filter: Filter.equals('typeId', typeId));

  Future<void> delete(String typeId) async {
    if (BuiltinTypes.ids.contains(typeId)) {
      throw ArgumentError('Eingebaute Typen können nicht gelöscht werden');
    }
    await _db.transaction((txn) async {
      await projectsStore.delete(txn, finder: Finder(filter: Filter.equals('typeId', typeId)));
      await customTypesStore.record(typeId).delete(txn);
    });
  }
}
