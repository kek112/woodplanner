import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart';

import 'data/project_store.dart';
import 'data/type_store.dart';
import 'services.dart';
import 'ui/projects/project_list_screen.dart';

const dbErrorText = 'Die lokale Datenbank konnte nicht geöffnet werden. '
    'Im Browser: privaten Modus verlassen oder Website-Daten erlauben.';

/// Öffnet die Datenbank und baut die App. Schlägt das Öffnen fehl, zeigt
/// die App einen Fehlerbildschirm statt einer leeren Seite.
Future<Widget> buildRootWidget(Future<Database> Function() openDb) async {
  final Database db;
  try {
    db = await openDb();
  } catch (e) {
    debugPrint('Datenbank konnte nicht geöffnet werden: $e');
    return const WoodplannerApp(home: _DbErrorScreen());
  }
  final types = TypeStore(db);
  final projects = ProjectStore(db, types);
  return AppServices(
      projects: projects, types: types, child: const WoodplannerApp());
}

class _DbErrorScreen extends StatelessWidget {
  const _DbErrorScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Woodplanner')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 16),
              Text(dbErrorText,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mitgelieferte Schrift (fonts/, OFL), damit Web offline ohne Google Fonts
/// auskommt.
const appFontFamily = 'Roboto';

const Color _seed = Color(0xFF8B5A2B);

ThemeData _buildTheme(Brightness brightness) {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 18),
    ),
  );
}

class WoodplannerApp extends StatelessWidget {
  final Widget home;
  const WoodplannerApp({super.key, this.home = const ProjectListScreen()});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Woodplanner',
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: home,
    );
  }
}
