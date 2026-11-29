import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/db_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await buildRootWidget(openAppDatabase));
}
