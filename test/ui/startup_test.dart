import 'package:material_ui/material_ui.dart' show Text, Theme;
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast.dart';
import 'package:woodplanner/app.dart';

void main() {
  testWidgets('Datenbank lässt sich nicht öffnen: deutscher Fehlerbildschirm',
      (tester) async {
    final root = await tester.runAsync(() => buildRootWidget(
        () => Future<Database>.error(StateError('IndexedDB blockiert'))));
    await tester.pumpWidget(root!);
    expect(
        find.text('Die lokale Datenbank konnte nicht geöffnet werden. '
            'Im Browser: privaten Modus verlassen oder Website-Daten erlauben.'),
        findsOneWidget);
    expect(find.byType(Text), findsWidgets);
  });

  testWidgets('Theme nutzt die mitgelieferte Schrift', (tester) async {
    await tester.pumpWidget(const WoodplannerApp(home: Text('x')));
    final theme = Theme.of(tester.element(find.text('x')));
    expect(theme.textTheme.bodyLarge!.fontFamily, appFontFamily);
    expect(theme.textTheme.titleMedium!.fontFamily, appFontFamily);
  });
}
