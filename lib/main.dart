import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/db_factory.dart';
import 'data/project_store.dart';
import 'data/type_store.dart';
import 'services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await openAppDatabase();
  final types = TypeStore(db);
  final projects = ProjectStore(db, types);
  runApp(AppServices(
      projects: projects, types: types, child: const WoodplannerApp()));
}
