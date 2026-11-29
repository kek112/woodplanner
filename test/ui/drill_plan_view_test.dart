import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:woodplanner/ui/projects/drilling/drill_plan_view.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  final def = BuiltinTypes.get('sideboard')!;
  final run = Calculator.calculateRun(def, defaults(def));
  final a = Assembly.layoutFromRun(def, run);

  Future<void> pump(WidgetTester t, AssemblyResult asm) async {
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DrillPlanView(result: run.result, assembly: asm))));
    await t.pumpAndSettle();
  }

  testWidgets('Bohrplan zeigt Lage und Durchmesser', (t) async {
    await pump(t, a);
    expect(find.text('9 mm von unten, 50 mm von hinten'), findsWidgets);
    expect(find.text('1 Seitenwand – 2× (spiegelbildlich)'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('Tür –'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Ø 35'), findsWidgets);
    expect(find.textContaining('22,5 mm von '), findsWidgets);
  });

  testWidgets('Ohne Lage und ohne Bohrungen', (t) async {
    await pump(
        t,
        const AssemblyResult([], [], [],
            unlocated: ['Boden/Deckel an Seitenwand']));
    expect(find.text('Keine Bohrungen.'), findsOneWidget);
    expect(find.text('Ohne Lage: Boden/Deckel an Seitenwand'), findsOneWidget);
  });
}
