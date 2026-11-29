import 'package:material_ui/material_ui.dart';

import 'ui/projects/project_list_screen.dart';

const Color _seed = Color(0xFF8B5A2B);

ThemeData _buildTheme(Brightness brightness) {
  final base = ThemeData(
    useMaterial3: true,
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
